---
name: add-app
description: Add a new application to swizzin (install, remove, upgrade, nginx scripts) and to the swizdash dashboard catalog, tested on the test VM, through PRs on the fork. Use when the user asks to add, integrate or package an app in swizzin, or to evaluate one for inclusion.
---

# Add an application to swizzin

An app lands in two repositories, in this order: this one (`3z3qu13l/swizzin`, the scripts) and `3z3qu13l/swizzin-dashboard` (checked out at `../swizzin-dashboard`, its catalog). Fork only: never push to or open a PR on upstream repositories, and pass `--repo 3z3qu13l/<repo>` to every `gh` command.

## 1. Choose how it runs

Read the app's own docs for a non-Docker install. The user rejects Docker: servers have 4 GB of RAM. Decide, and tell the user:

- **Source**: a published release (`github_latest_version` gives the latest one; it does not pin a major version), never a moving branch. Check the real asset names for amd64 and arm64 (armhf is not supported).
- **Sub-path**: can it run behind nginx under `/<app>/`? If not, it runs on its own port (catalog `link`), with its own login.
- **First-run wizard**: a wizard open to whoever reaches the page first is a hole on a public server. Create the admin at install time as the master user with the master password (`_get_user_password`), and keep it in sync with its `<app>_chpasswd` function (`sources/functions`).
- **Memory**: the user cares. Measure idle PSS: the sum of `Pss` in `/proc/<pid>/smaps_rollup` over the app's processes.

## 2. Write the swizzin scripts

Follow `CONTRIBUTING.md`, section "Adding an application". It lists the scripts, the shared helpers, the env-var rule for questions (each variable also goes in `unattended.example.env`, commented out, with what an empty value does), the `sources/lang_en` line and the rules for removing an app. Do not restate it; read it.

An app without a page on swizzin.ltd gets its project URL in `app_docs` (`sources/functions/utils`), which `box install` prints.

Give the app every `box` command it can support:

- **install** and **remove** always;
- **upgrade** (`scripts/upgrade/<app>.sh`), unless apt updates it, or the app has an updater the admin runs from its own UI: say which one in the PR;
- **test** (`scripts/tests/<app>.sh`): required: without it `box test <app>` fails, saying the app has no test. Check it passes with the app running and fails with it stopped; for a command-line tool without a service, check the binary runs;
- **chpasswd** (a function `<app>_chpasswd` in `sources/functions/<app>`, which `box chpasswd` finds by its name) when the app has its own login;
- **adduser** and **deluser** (their loops in `scripts/box`) when each user gets their own instance.

Say in the PR why any of them is missing.

The template for a single-binary app is FileBrowser Quantum:

- `scripts/{install,nginx,remove,upgrade,tests}/filebrowserquantum.sh`;
- `sources/functions/filebrowserquantum`, its `filebrowserquantum_chpasswd` included.

A Node.js service: `sources/functions/npm` (`npm_install`), and how `sources/functions/swizdash` runs `/usr/bin/node`. npm 12 blocks install scripts by default, so check native modules.

Defaults:

- binary in `/opt/<app>`;
- config and data in `/home/<master>/.config/<app>`, mode 700;
- a unit running as the master, with systemd hardening;
- port from `port 10001 32001`;
- `127.0.0.1` behind nginx, `0.0.0.0` without it;
- `auth_basic off` only when the app has its own login; behind `auth_basic`, `proxy_set_header Authorization "";` (`.claude/rules/scripts.md`, Privileges).

Bash or Python: bash runs the commands (apt, systemctl, runuser, curl, nginx confs). Move a step to Python as soon as the shell would parse a structured format or do the work of a library, where `grep`, `sed`, `awk` and `cut` break silently (CONTRIBUTING, "Python helpers"):

- an app's hash or login written to its database or config: a command in `sources/python/swizlogin.py`, never a new `python3 -c '...'` string;
- a value read from XML: `xml_value <tag>|@<attribute> < file`; from JSON: `jq` (`github_release_asset` for a GitHub release), never `grep | cut`;
- anything else with a parser in the standard library (TOML, INI, SQLite) or more logic than a few lines: a function in a module of `sources/python`, with its tests in `tests/python`.

Run as root with `swizpy`; as the app's account with `code=$(swizpy_code swizlogin) || return 1` then `runuser -u "$user" -- python3 -I -c "$code" ...`, since it cannot read `/etc/swizzin`. Standard library only, Python 3.11 syntax, type hints. Check with `python3 -m unittest discover -s tests/python`; `python -m pre_commit run --all-files` runs ruff and mypy (strict) on them.

The nginx lifecycle, which the reviews keep finding missing:

- An nginx script that moves the app to `127.0.0.1` (or makes its cookie HTTPS only) needs the reverse in `function <app>_off_nginx()` of `sources/functions/<app>`, like Gotify's (an HTTPS-only cookie) and qBittorrent's (one per user): back on its own port, restarted only if it was running. One that only nginx reaches goes in `nginx_only` of `scripts/remove/nginx.sh`. Otherwise `box remove nginx` leaves it unreachable.
- An app on its own HTTPS port copies the main site's certificate when its server block is written. Start that block with `nginx_own_head` (`sources/functions/nginx`): when the certificate is applied to the main site, `scripts/install/letsencrypt.sh` re-runs the nginx script of every installed app that calls it. Without it, the app keeps the self-signed certificate after `box install letsencrypt`.
- `nginx_own_head` also picks that port, kept in swizdb `<app>/nginx-port` across `box remove nginx`; `remove_app` and `nginx_app_remove` forget it.
- Check the port read back from the app's config before writing the nginx conf: an empty one breaks nginx for every app.

Who can use the app, decided before writing the scripts: one instance per user, one instance with an account per user, or master only (the default: no owner chosen at install). Write it down, then make the nginx password file, the app's own login, its `<app>_chpasswd` function, the login `box test` uses (`check_nginx <path> "" <user>`) and `box adduser`/`deluser` all follow that one identity. Run family 7 of `.claude/qa/tests-vm.md` with a second user, and fill in the app's Users column in the wiki App catalog. A shared admin account is changed by `box chpasswd` only from its old password: any user may run `sudo box chpasswd <self>`.

Security rules for every app:

- Refuse an empty password before creating the admin: `_get_user_password` prints nothing when the master's info file is missing.
- Root never writes in the master's home with `cat >`, `sed -i`, `mkdir`, `chmod` or `chown`, and never runs the app's CLI there: a planted link would point it at a system file. Do it as the master with `_as_user` (`sources/functions/users`): `_as_user "$user" mkdir -p "$dir"`, `_as_user "$user" tee "$file" > /dev/null` (without the redirect, tee prints what it writes, passwords included); edit a file with `_rewrite_file "$user" "$file" sed ...`.
- Downloads and builds run as root go in a `mktemp` file or folder (a fixed `/tmp` name can be created first by a local user), registered with `tmp_cleanup_add` (`sources/functions/tmp`) so that a failed run removes it too.
- Never put a password on a command line, which every local user can read. Pass it on stdin; if the app's CLI only takes arguments, write a hash to its database instead.
- A value read from a file a user can edit (port, host, path) is checked before root uses it: for a port, `_user_conf_port` (TOML configs) or `_valid_port` on the value you read. Never `source` (`.`) such a file, and never put its value in `[[ … -lt … ]]`, `(( ))`, `$(( ))` or an array index: bash evaluates those as code, so `x[$(cmd)]` runs `cmd` as root.
- Create a folder in a home as its user from the start (`_as_user "$user" mkdir -p`), never as root then `chown`: `_rewrite_file` writes a temporary file next to the original, which needs a folder the user can write.
- Output that can echo a secret (mysql echoes the failed statement, `curl -v`, an app's CLI) goes to `/dev/null` or through a filter, never into `$log`.
- A per-user setup (the install run by `box adduser` for one user) exits non-zero when any step fails, so `box adduser` does not start an instance left on its defaults.
- An upgrade that swaps code or migrates a database backs up the database first, keeps the old version until the new one answers, and puts both back if it does not.
- A release file is downloaded with `release_fetch` (`sources/functions/releases`), which checks it: against the sums file its release publishes, GitHub's own sha256 (`digest`), or a sha256 in the code for a pinned version. Say in the PR when the upstream publishes none.
- A wait for the app (its port, a file it writes) has a limit, `timeout <seconds> bash -c '…'` or a try count, then an error: an app that never starts must not hang `box install`.

Giving an app a login (also when a fix adds one to an existing app), check what else talks to it:

- Its own trust of local addresses: many apps let 127.0.0.1 in without a password, and on a seedbox 127.0.0.1 is every local account. Turn it off where the app has a setting (NZBGet `AuthorizedIP`, the *arr `AuthenticationRequired` set to `DisabledForLocalAddresses`: swizzin sets `Enabled`). Where it is hard-coded (Listenarr's debug routes), nginx sends `X-Forwarded-For` so its own requests are not local; name the access that remains in the PR.
- Everything that connects to it must now send the login: the unit's `ExecStop`/`ExecReload` when they call the app's own client (prefer a plain SIGTERM), `box test` (expect 401 without the login, `check_login_asked` in `sources/functions/tests`; an app with a login form answers 401 on its API path, while `/` redirects to the login page), nginx (passes it on, or asks once), other apps' download-client settings (say so in the CHANGELOG).
- `box chpasswd` keeps it in sync when it is the user's swizzin password; `box remove nginx` reopens the app on its port only with that login.

Check on the VM before writing the code that depends on it, not after: a config's real layout (indentation, quoting, which file the app actually reads), the HTTP codes the app gives with and without a login, the folder its CLI runs from. Docs and upstream source say what should happen; the VM says what does.

Branch `feat/<app>` from master. Commits are conventional (`feat(<app>): …`), signed with `git commit -S`, and never carry a `Co-Authored-By` line. Before every push, run `python -m pre_commit run --all-files` (CONTRIBUTING, "Before pushing"): it is the CI's own check, on every tracked file (commit first). `shfmt -d -i 4 -ci -sr` alone (on Windows, `pip install shfmt-py`; the binary lands in the Python user `Scripts` folder) is only a quick check while editing.

On Windows, git does not keep the executable bit: every new file committed from Windows is recorded as 644 (also after `git reset` and a new `add`), and the `check-permissions` CI wants 755 under `scripts/` and 644 under `sources/`. Before pushing, check `git ls-files -s scripts/*/<app>.sh` shows `100755`, else `git update-index --chmod=+x <files>`.

## 3. Test on a server, never on production

The hosts, their master users and their end dates are in `.claude/skills/add-app/servers.local.md`, kept out of git because this repository is public. Without that file, ask the user.

**Debian 13 test VM** (`ssh -o BatchMode=yes root@<vm>`):

- PATH: `export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/local/bin/swizzin`.
- Wrap every apt and box command in `flock /root/agent-vm.lock …`.
- `/etc/swizzin` there is a git clone of master, and `box update` resets it with `git reset --hard`. So does `box upgrade <app>`: it self-updates first. Before testing, `touch /etc/swizzin/.dev.lock` to stop that, copy the branch's files in with a tar over ssh, and delete the lock at the end. Never run `box update` during a test.
- Afterwards, restore with `git -C /etc/swizzin checkout -- <files>` and delete the new files, then delete your own leftovers in `/root`: the tar, scripts, outputs and extracted copies (never `agent-vm.lock` or `.master.info`).

The VM comes first: every app gets its full test run there. A sandbox server, when the local file lists one and its end date has not passed, is secondary: a second test in parallel, or a performance check on real hardware, never instead of the VM.

When two agents share the VM, each one reverts only its own files in `/etc/swizzin` (no `git clean -fd` on the whole tree), and holds the flock around a `chpasswd` and its restore as one block.

Run, in order:

1. `box install <app>`;
2. check the service, the UI through nginx, the login and the app's main feature;
3. `box upgrade <app>`;
4. `box chpasswd <master> <temp>`, then restore the original;
5. `box test <app>`, then again with its service stopped: it must fail (`echo $?` prints `1`);
6. when its matrix row has them: `box adduser` and `box deluser` with a second user, and `box remove nginx` then `box install nginx`;
7. `box remove <app>`, and check that nothing is left: unit, `/opt`, config dir, nginx conf, lock, apt source.

The pass criteria of each command are in `docs/test-matrix.md`, "What it works means".

**Never print or choose real passwords.** They are in `/root/.master.info` (`user:pass`): read them into shell variables only. A temporary chpasswd password is random, never printed, and the original is restored after the test.

## 4. Review and open the swizzin PR

- Add the app's row to `docs/test-matrix.md`, in the same PR (see "Test matrix" in `CLAUDE.md`).
- Run the `review` agent on the branch first, and fix what it finds.
- Push to the fork and open the PR with `gh pr create --repo 3z3qu13l/swizzin`.
- Title and body are in English, in commit format. No "Generated with Claude Code" line.
- Merge only when the user says so.
- Two apps developed in parallel touch the same lines (`peruser_apps` in `scripts/box`, `sources/lang_en`). Merge the first, rebase the second on master, resolve, run `python -m pre_commit run --all-files` (plus `python -m unittest discover -s tests/python` when Python changed), push with `--force-with-lease`, and wait for its CI before merging.

## 5. Add it to the dashboard catalog

Do this in `../swizzin-dashboard`, branch `feat/<app>`:

- Add an entry to `catalog/apps.json`. Every field is documented on `CatalogApp` in `server/src/apps.ts`; copy a similar entry, such as `filebrowserquantum` for a binary from a GitHub release.
  - `category` is one of the catalog's `categories`.
  - `web` is `/<app>/`, or `null` together with `link` for an app on its own port.
  - `version.cmd` with `re` reads the installed version.
  - `latest.github` points at the upstream repository.
  - Set `interactive` or `removeInteractive` when a script asks questions.
- Add a line to `CHANGELOG.md` under a new version.
- Run `npm ci --prefix web && npm run check && npm test`.
- Then the PR, with `gh pr create --repo 3z3qu13l/swizzin-dashboard`. Review it with `code-critic`, since `review` covers this repo only.

## 6. Release, then pin it in swizzin (only on the user's go-ahead)

1. List the dashboard's open dependency PRs (`gh pr list --repo 3z3qu13l/swizzin-dashboard`), show them to the user, and merge first the ones they approve. Then pull and run `npm ci --prefix web && npm run check && npm test && npm run build`.
2. In the dashboard, write the release commit `chore: release X.Y.Z`. It bumps `version` in `package.json`, `web/package.json` and `web/package-lock.json`, and the `CHANGELOG.md` heading.
3. Push the commit and the signed tag `vX.Y.Z` (`git tag -s`). GitHub reports that the push to `main` bypasses its rules: that is expected for a release commit. The `release.yml` workflow publishes `swizdash.tar.gz` and its `.sha256`.
4. In swizzin, write the commit `chore(swizdash): X.Y.Z`. It sets `swizdash_version` and `swizdash_sha256` in `sources/functions/swizdash`, using the published `.sha256` file, checked against the downloaded archive.
5. Servers get it with `box update`, then `box upgrade swizdash`.

## 7. Report to the user

Report in French. The user is a QA who does not read code:

- what changed, why, and the risk;
- each technical term explained in one sentence;
- the exact commands to run, or « Rien à redémarrer »;
- a status: FINI, FINI AVEC RÉSERVES, BLOQUÉ or MANQUE CONTEXTE.
