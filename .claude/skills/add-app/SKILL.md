---
name: add-app
description: Add a new application to swizzin (install, remove, upgrade, nginx scripts) and to the swizdash dashboard catalog, tested on the test VM, through PRs on the fork. Use when the user asks to add, integrate or package an app in swizzin, or to evaluate one for inclusion.
---

# Add an application to swizzin

An app lands in two repositories, in this order: this one (`3z3qu13l/swizzin`, the scripts) and `3z3qu13l/swizzin-dashboard` (checked out at `../swizzin-dashboard`, its catalog). Fork only: never push to or open a PR on upstream repositories, and pass `--repo 3z3qu13l/<repo>` to every `gh` command.

## 1. Choose how it runs

Read the app's own docs for a non-Docker install. The user rejects Docker: servers have 4 GB of RAM. Decide, and tell the user:

- **Source**: a published release (`github_latest_version` gives the latest one; it does not pin a major version), never a moving branch. Check the real asset names for amd64, arm64 and armhf.
- **Sub-path**: can it run behind nginx under `/<app>/`? If not, it runs on its own port (catalog `link`), with its own login.
- **First-run wizard**: a wizard open to whoever reaches the page first is a hole on a public server. Create the admin at install time as the master user with the master password (`_get_user_password`), and keep it in sync in the `chpasswd` loop of `scripts/box`.
- **Memory**: the user cares. Measure idle PSS: the sum of `Pss` in `/proc/<pid>/smaps_rollup` over the app's processes.

## 2. Write the swizzin scripts

Follow `CONTRIBUTING.md`, section "Adding an application". It lists the scripts, the shared helpers, the env-var rule for questions, the `sources/lang_en` line and the rules for removing an app. Do not restate it; read it.

The template for a single-binary app is FileBrowser Quantum:

- `scripts/{install,nginx,remove,upgrade,tests}/filebrowserquantum.sh`;
- `sources/functions/filebrowserquantum`;
- its branch in the `chpasswd` loop of `scripts/box`.

A Node.js service: `sources/functions/npm` (`npm_install`), and how `sources/functions/swizdash` runs `/usr/bin/node`. npm 12 blocks install scripts by default, so check native modules.

Defaults:

- binary in `/opt/<app>`;
- config and data in `/home/<master>/.config/<app>`, mode 700;
- a unit running as the master, with systemd hardening;
- port from `port 10001 32001`;
- `127.0.0.1` behind nginx, `0.0.0.0` without it;
- `auth_basic off` only when the app has its own login.

Branch `feat/<app>` from master. Commits are conventional (`feat(<app>): …`), signed with `git commit -S`, and never carry a `Co-Authored-By` line. Run `shellcheck` and `shfmt -d -i 4 -ci -sr`.

## 3. Test on a server, never on production

The hosts, their master users and their end dates are in `.claude/skills/add-app/servers.local.md`, kept out of git because this repository is public. Without that file, ask the user.

**Debian 13 test VM** (`ssh -o BatchMode=yes root@<vm>`):

- PATH: `export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/local/bin/swizzin`.
- Wrap every apt and box command in `flock /root/agent-vm.lock …`.
- `/etc/swizzin` there is a git clone of master, and `box update` resets it with `git reset --hard`. So does `box upgrade <app>`: it self-updates first. Before testing, `touch /etc/swizzin/.dev.lock` to stop that, copy the branch's files in with a tar over ssh, and delete the lock at the end. Never run `box update` during a test.
- Afterwards, restore with `git -C /etc/swizzin checkout -- <files>` and delete the new files.

The VM comes first: every app gets its full test run there. A sandbox server, when the local file lists one and its end date has not passed, is secondary: a second test in parallel, or a performance check on real hardware, never instead of the VM.

When two agents share the VM, each one reverts only its own files in `/etc/swizzin` (no `git clean -fd` on the whole tree), and holds the flock around a `chpasswd` and its restore as one block.

Run, in order:

1. `box install <app>`;
2. check the service, the UI through nginx, the login and the app's main feature;
3. `box upgrade <app>`;
4. `box chpasswd <master> <temp>`, then restore the original;
5. `box test <app>`;
6. `box remove <app>`, and check that nothing is left: unit, `/opt`, config dir, nginx conf, lock, apt source.

**Never print or choose real passwords.** They are in `/root/.master.info` (`user:pass`): read them into shell variables only. A temporary chpasswd password is random, never printed, and the original is restored after the test.

## 4. Review and open the swizzin PR

- Run the `swizzin-critic` agent on the branch first, and fix what it finds.
- Push to the fork and open the PR with `gh pr create --repo 3z3qu13l/swizzin`.
- Title and body are in English, in commit format. No "Generated with Claude Code" line.
- Merge only when the user says so.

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
- Then the PR, with `gh pr create --repo 3z3qu13l/swizzin-dashboard`. Review it with `code-critic`, since `swizzin-critic` covers this repo only.

## 6. Release, then pin it in swizzin (only on the user's go-ahead)

1. In the dashboard, write the release commit `chore: release X.Y.Z`. It bumps `version` in `package.json`, `web/package.json` and `web/package-lock.json`, and the `CHANGELOG.md` heading.
2. Push the tag `vX.Y.Z`. The `release.yml` workflow publishes `swizdash.tar.gz` and its `.sha256`.
3. In swizzin, write the commit `chore(swizdash): X.Y.Z`. It sets `swizdash_version` and `swizdash_sha256` in `sources/functions/swizdash`, using the published `.sha256` file.
4. Servers get it with `box update`, then `box upgrade swizdash`.

## 7. Report to the user

Report in French. The user is a QA who does not read code:

- what changed, why, and the risk;
- each technical term explained in one sentence;
- the exact commands to run, or « Rien à redémarrer »;
- a status: FINI, FINI AVEC RÉSERVES, BLOQUÉ or MANQUE CONTEXTE.
