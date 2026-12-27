# Rules for swizzin scripts

swizzin runs as root on servers shared by several users. These rules come from bugs found in this repository; each one applies to every app, not only to the one being changed. When a change fixes one occurrence, it fixes or lists every other occurrence in the catalog.

## Five causes to look for in every PR

The full audit of December 2026 (97 findings) came down to these five. Before opening a PR that touches a script, ask each question of the change; the rules below give the tool to use.

1. **127.0.0.1 is everyone.** From the first second of an install, a reinstall or a restart, can another account of the server reach the app on its local port, before its login is set or without its limit on tries? Closing the port to the network is not enough: `firststart_offline <unit> <port>`, `local_guard_update`.
2. **A success is checked, never assumed.** Does a message of success ("installed", "upgraded", "is now on") come after a check that the app answers, or that the file was written? `app_must_start`, `wait_http`, `release_swap`, `restart_checked`; a failure exits non-zero and leaves no lock.
3. **It can stop at any line.** After a lost SSH session, a Ctrl-C, a full disk or a time limit at each step, does the same command run again end in the same state: same port, app started, nothing refused, nothing left behind (repository, folder, account)?
4. **A protection reaches every app.** List the apps with the same gap from the code (`grep` in `scripts/install`, `scripts/nginx` and `sources/functions`, the packages' own units and the servers already installed included), not from memory. The PR says which ones it covers and which it leaves out, and why; a hole left open goes to the maintainer only. `.github/scripts/check_apps.py` goes through every app for the protections it knows: a new kind of gap gets its check there, in the same PR, and an exception its reason on a marker line.
5. **Data said to be kept is kept.** Do `box remove` (answer no) then `box install` give back the settings, the accounts, the keys that decrypt them and the port? Is the kept copy deleted only once the install succeeded?

## Privileges

- Root never runs `chown -R` or `chmod -R` on a tree an account can write: a planted link sends it to a system file. Use `root_own_tree`, or `find … -execdir chown -h … {} +`: with `-exec`, a process with a folder open in the tree swaps a parent folder for a link between the listing and the `chown`. `chmod` also follows a link put in place of the file itself: only `root_own_tree` does it on such a tree. Moving the tree out of reach or closing its top folder does not stop a process already inside. Root writes in a home only as its owner (`_as_user`, `_rewrite_file`, `_write_user_file`).
- A secret never goes on a command line, which every account reads in the process list: that includes showing it (`whiptail --msgbox "$pw"`). Use stdin, an environment variable, `curl -K -`, or a root-only temp file.
- A command that runs the code of others (npm, pip, uv, gem) goes through `_as_builder`, never `runuser` alone: `setup.sh --env` leaves tokens and passwords in the environment, which every package could read.
- An app that listens on every address itself, with a password that also opens SSH, has a fail2ban jail (`f2b_app_jail_write`, and `check_f2b_jails` in its box test), or stays on 127.0.0.1 unless the admin asks when it does not log the wrong ones (Transmission).
- nginx never passes the site password on to an app: a location behind `auth_basic` clears the header (`proxy_set_header Authorization "";`, `fastcgi_param HTTP_AUTHORIZATION "";`). An app that needs the user gets the name (`$remote_user`: `REMOTE_USER`, a header of its own), not the password. Only an app whose own basic login checks that same password keeps it, with a comment saying so.
- Clearing Authorization covers every location under a protected prefix, including the `auth_basic off` ones (API, feeds), and a protected prefix never answers 401 on its bare path (`nginx_bare_redirect`): the browser then sends the password to the whole site. That covers the bare path only: a crafted path next to a slash-less prefix (`/sonarrX` under `location /sonarr`) still answers 401.
- An nginx regex location that limits or protects one path of an app matches the start of the path (no `$` at its end), any case, after every prefix the app takes: a form nginx does not match (`/login/`, `/emby/Users/…`, `/login.json`) falls into the general location, and the app may still answer it. Read the app's routes, its older ones included, for every other way to write that path.
- nginx's logs never keep a key or a password that clients put in an address. A server block swizzin writes gets `$(nginx_access_log)` (`nginx_ssl_server_head` has it), a location with an `access_log` of its own uses the `swizzin_access` format, and a location without the site password gets `$(nginx_error_quiet)` when its app takes a key there. Never that one where nginx asks for the site password: fail2ban reads the wrong ones in `error.log`, so a nested location that asks for it sets `error_log /var/log/nginx/error.log;` again.
- A password shared with other people (viewers, a household, a public service) is never the master's, which is also SSH and sudo: generate a random one, keep it in a root-only file, and print its path, not its value.
- Every service unit swizzin writes gets the sandbox of `unit_sandbox` in its `[Service]` block: `$(unit_sandbox <path>...)` with the paths of its own data (`ProtectSystem=strict`), `$(unit_sandbox full)` for an app that writes media, downloads or a library where the user keeps them (`ProtectSystem=full`). One that cannot have it says why on a `# no-sandbox: <reason>` line: `check_units.py` refuses a unit with neither. It gives the app a `/tmp` of its own: check that nothing else reads what it leaves there. `NoNewPrivileges` only where nothing needs setuid: Shell In A Box's login, rclone's `fusermount3`. It also ignores setgid bits and file capabilities: check the setuid and setgid bits of every binary a unit runs.
- A service that runs as a user never sees their `~/.ssh` and `~/.gnupg`: `$(unit_hide_keys <user>)` in its `[Service]` block (`ProtectHome=read-only` still lets it read them). A service that needs them, or has an account of its own, says why on a `# keys-visible: <reason>` line. `check_units.py` refuses a unit with neither, in pre-commit and the CI. Not for a unit that mounts something for others (rclone): its mount would stay its own.
- A protection added to one app is added to every app with the same gap in the same change, or the apps left out are listed for the maintainer, never in a public issue while the hole is open.
- A unit's `SystemCallFilter` covers every command its root helper runs through sudo, which inherits it: `@system-service` leaves out `@privileged` (`quotactl`, which `quota` calls) and `@pkey` (Node's `pkey_*` on a CPU with memory protection keys). It always comes with `SystemCallErrorNumber=EPERM`: without it a call outside the list kills the process, and before systemd 255 (Debian 12) so does any call newer than systemd. A `ReadWritePaths` folder must exist at each start, or the unit does not start: when it may be emptied (`/var/log` under log2ram), prefix it with `-` and create it in an `ExecStartPre=+` (systemd sets up the namespace of that command too).
- A per-user service on 127.0.0.1 (a web interface, a daemon), or a page whose first visitor becomes its admin, gets the owner-only firewall rule (`local_guard_update`): 127.0.0.1 is every local account, which could try the owner's password there, claim the page, or take the port while the app restarts.
- An app that starts with no login, even for a second, is closed to the other local accounts too (`firststart_offline <unit> <port>`, `firststart_guard`): "only this server reaches it" lets every account of the server in. An account already there on a first install is someone else's, and fails it.
- Every local TCP port nginx hands requests to gets the answer-only rule: only the app's service account (and root) answers there, so nobody takes the port during a restart to receive logins. `local_guard_update` finds it from the nginx confs, nothing to add; a new app needs a unit `app_units` names (its conf's name) for a stopped app to keep its rule.
- An app whose own login has no limit gets one on every way in: in nginx (`nginx_login_zone`), and on its local port, closed to the other users' accounts (`login` in `_local_guard_nginx_apps`). A service that connects for a user where they say (an RSS feed, a link's preview, nginx on a port from their file) is a way in too.
- A limit on tries counts an IPv6 visitor by their /64 (`$swizzin_visitor`, `nginx_login_limit`), never by `$binary_remote_addr`: one connection holds 2^64 addresses, a new one for each try. An app that counts by address itself has the same gap, and so has a fail2ban jail: write it with `f2b_jails_write`, which adds the jail that counts the /64. fail2ban skips a jail with a wrong option and starts without it: `check_f2b_jails` in its `box test`. The location matches the address nginx cleaned up while the app gets the raw one: try `//x/<login>` and `\` too. nginx refuses to reload a `limit_req_zone` whose key changed while its size did not, and `nginx -t` does not see it: change the size too.
- A uid firewall rule never relies on `meta skuid !=` alone: a packet without a socket (a SYN-ACK sent with a syncookie) matches no uid test and would pass. Accept the allowed uids, then drop. A port read from a user's file is guarded for that user only when it is theirs by a source they cannot edit (their nginx upstream, the register of `port`, their running app): else they would make any port theirs, or take another user's protection away by claiming the same port.
- `setup.sh` and `box` run under `umask 022`, whatever the admin's: what a script creates is readable by every account. A file that holds a secret gets its own mode (`umask 077` in a subshell, `install -m 600`), never the admin's umask.
- A web app that acts for several users runs once per user, as that user (ruTorrent: `rutorrent_php`), never under one account with access to all of them. Root opens its socket (a `.socket` unit) in a folder of its own, for nginx's account, never its group. A name built from a user's (`<user>-share`) can be another user's: add a character no name has (`<user>.share`).
- A PHP app never runs in the common pool, whose account is nginx's: `php_app_pool <app> <name>` gives it an account and a pool. nginx reads only what it serves of its files.
- An app account has its own group, never `nogroup` (other services share it). Create the group when an older account lacks it, before writing a unit that names it.
- sudo rules run as `(root)` only, for fixed commands, with a wildcard only on the argument that varies, and go through `_write_user_sudoers` (a draft checked by visudo).
- What `box update` runs as a user goes through `runuser` or `setpriv` (`_as_user`, `_test_as`), which `_limit_user_commands` ends after 60 seconds: a user can stop their own processes, or put a FIFO in place of a file. A step that rightly takes longer sets `user_limit`. A `timeout` run as the user does not count, they can stop it too, and a process that outlives the one root ends still holds the output root reads.
- Root reads a file an account can replace as that account, through `_as_user <user> cat` (`grep`, `sed`, `awk`, `jq`, `head`: 5 seconds at most), or `_read_owned <file>` for one of an app's folder: never with its own `cat` or `< file`, which follows a planted link and waits on a FIFO for good, box's lock held. A read that failed or took too long is not an empty file: before a file is written anew, or an app opened, on what it lacks, tell the two apart (exit code, `_user_file_lacks <user> <grep argument>...`).
- A path swizzin builds from a user's name (in /etc, /run, /var) carries a swizzin- prefix, or the name is refused when that path already exists.
- Keys of an associative array written in the code are quoted (`["debian-bookworm-amd64"]=`): shfmt rewrites an unquoted `[a-b]` as the subtraction `[a - b]`, and every lookup then silently finds nothing.
- Text that comes from a user or a file is printed with `%s`, never as a printf format or through `echo -e`: escape sequences would reach root's terminal.

## Shared state and races

- Files every user depends on (`/etc/htpasswd`, sudoers, nginx confs) change only under box's lock.
- An nginx conf names a socket only once what listens on it is there: `nginx -t` does not check it.
- An app behind nginx goes to 127.0.0.1 before its nginx conf is written, and its install stops when the nginx script fails (`bash /etc/swizzin/scripts/nginx/<app>.sh || exit 1`): a conf nginx refuses, the admin's own location of that name for one, never leaves the app open to the network behind a success message.
- Never delete a config nginx serves and then write it again: rewrite it in place, and reload nginx once at the end of a batch (`SWIZZIN_NGINX_BATCH`).
- In a batch that rewrites every app's conf, a step whose `nginx -t` is refused by another file warns and goes on (`nginx_app_conf`, `nginx_edit_confs` for an edit); only the batch's final check fails.
- The default site serves `/srv` as plain files: data kept under `/srv` also gets a deny in the default server, so a missing app conf never exposes it.
- An nginx conf is checked by `nginx -t` before nginx reads it, and the former one put back when it is refused (`nginx_app_conf`, `nginx_edit_confs`): one bad file would keep every site down at the next restart.
- A package whose install starts its service on its defaults (default password, every address) has its units masked during apt (`apt_install_masked`), and unmasked on every path, a failed apt included.

## Installs and upgrades

- A script that rewrites the unit of a running service keeps the old one and puts it back when the service no longer answers, its socket included when it has one (a service that keeps failing leaves it failed).
- An upgrade goes through `release_swap`: it backs up what the new release may migrate and everything it runs from (code, venv, `node_modules`), and puts the old release back when the new one does not answer. A failed upgrade never leaves the service stopped.
- A migration drop-in never overrides a setting the admin made: check the unit and every drop-in of it (and of its instances) first.
- An upgrade says it succeeded only once the app stays up or answers (`release_swap`, `restart_checked`, `wait_http`).
- A step that stops an app, or several instances, ignores INT, HUP and TERM until they run again. A check added after an upgrade compares with the state before it: what was already stopped or broken is not its failure.
- A third-party repository goes through `apt_repo_add`: a source apt cannot read makes every box command that uses apt fail.
- A download is checked with what there is to check it: the release's sums file (`release_sum_ok`), else the digest GitHub gives for it (`release_digest_ok`); a version pinned in the code carries its sha256, or its commit for a build, and a tag that moved off the pinned commit is refused. The source of the latest tag or branch has nothing to check it with (SABnzbd, Mylar, ruTorrent...): it runs as the app's account, never as root.
- An install that finds the config `box remove` kept uses it again (`_keep_user_conf`), and a copy it was given back (`*.kept`) is deleted only once the install succeeded.
- An install can run again after a failure at any step. State that says "done" (swizdb keys, locks) is written only once the step succeeded; the packages an install adds are recorded before it (`apt_record_added`), as a second try would find them installed.
- An install that keeps an app's settings checks that its login is still on before it opens the app, as `box remove nginx` does: the admin may have turned it off behind a protection that is gone.
- A temporary folder or copy in a user's home has a name of swizzin's own (`.<app>.swizzin-old`), never `<app>.old`: theirs may have it, and would be deleted.
- swizzin edits only the keys it owns in an app's config file. It never rebuilds the file from a fixed list: the admin's other settings would vanish.
- Before purging packages an install recorded as added, check `apt_dependants`: when other packages need them, keep them and print the manual command.
- A removal that keeps an app's data keeps its system account too (Ombi, Emby, Plex, swizdash): the next system account created would get the freed uid, and own the data. An install that finds kept data owned by another account makes it root's (`root_own_tree`) before giving it to its own.
- A backup copy whose restore failed is never deleted by the exit cleanup: take it out of it (`tmp_cleanup_keep`) and print its path.
- A health check reads the scheme, host and port the app listens on from its config (`local_url`), unless swizzin fixes them (its nginx conf proxies to that port): an admin's own setting would fail the check of an app that works.
- No `-march=native`: a build crashes once the server or its VM moves to another CPU. Use `-march=x86-64-v2` on amd64, nothing elsewhere.

## Turning on a protection

Before turning on a check (CSRF, login limit, HSTS, a bind address, a stricter permission), list every client that is not a browser: API clients (the *arr apps, autobrr), phone apps, swizdash, `box test`, other apps' scripts. Check each one still works, and fix the path they use rather than leaving them broken. Say in the CHANGELOG what cannot be undone (HSTS stays in browsers for its whole max-age).

A runtime switch that needs a server-side part (an nginx location, a unit, a key) is turned on for existing servers only once that part is in place and reloaded: switched on first, it locks the clients out.

An nginx cache sends the app the very address it keeps the copy under (a `rewrite` that always matches): with the one the visitor wrote, a crafted address (`//<path>`) stores another page there for everyone.

Never `return` in an nginx location meant to be protected: `return` runs before `auth_basic`, which then never asks.

## Dead code and duplication

- A branch reachable only by a build, package or state that no supported server can produce is dead: delete it together with its environment variable, its docs and its test-matrix cells.
- Before removing a package as unused, grep for the commands it provides, not only its name.
- The same block in two apps becomes a helper in `sources/functions`, with a header line. A factorization covers every copy in the same change; a copy that stays has its reason in the PR.
- One path form per script family: nginx scripts are called as `/etc/swizzin/scripts/nginx/<app>.sh`.

## Tests

- A `box test` that finds nothing to check fails or warns; it never passes.
- A test of a protection tries to get in, from an account with no rights or another user's (`_nobody_get`, `check_login_asked`, `check_local_guard`): reading that the setting is there proves nothing. Where it cannot be tried from this server (The Lounge asks its login over a WebSocket, Emby refuses other machines), the test reads it and says why.
- A test sends what real clients send: an API client sends no `Origin`, a browser always does.
- A test never runs `pgrep -f` on a pattern its own command line contains: it always finds itself.
