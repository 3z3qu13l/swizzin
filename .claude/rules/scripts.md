# Rules for swizzin scripts

swizzin runs as root on servers shared by several users. These rules come from bugs found in this repository; each one applies to every app, not only to the one being changed. When a change fixes one occurrence, it fixes or lists every other occurrence in the catalog.

## Privileges

- Root never runs `chown -R` or `chmod -R` on a tree an account can write: a planted link sends it to a system file. Use `root_own_tree`, or `find … -exec chown -h`. Root writes in a home only as its owner (`_as_user`, `_rewrite_file`, `_write_user_file`).
- A secret never goes on a command line, which every account reads in the process list: that includes showing it (`whiptail --msgbox "$pw"`). Use stdin, an environment variable, `curl -K -`, or a root-only temp file.
- A password shared with other people (viewers, a household, a public service) is never the master's, which is also SSH and sudo: generate a random one, keep it in a root-only file, and print its path, not its value.
- Every service unit swizzin writes gets the sandbox block of Requestrr, Seerr and Uptime Kuma (`NoNewPrivileges`, `PrivateTmp`, `ProtectSystem=strict`, `ProtectHome`, `ReadWritePaths` on its own data). `NoNewPrivileges` only where nothing needs setuid: Shell In A Box's login, rclone's `fusermount3`.
- An app account has its own group, never `nogroup` (other services share it). Create the group when an older account lacks it, before writing a unit that names it.
- sudo rules run as `(root)` only, for fixed commands, with a wildcard only on the argument that varies, and go through `_write_user_sudoers` (a draft checked by visudo).
- Text that comes from a user or a file is printed with `%s`, never as a printf format or through `echo -e`: escape sequences would reach root's terminal.

## Shared state and races

- Files every user depends on (`/etc/htpasswd`, sudoers, nginx confs) change only under box's lock.
- Never delete a config nginx serves and then write it again: rewrite it in place, and reload nginx once at the end of a batch (`SWIZZIN_NGINX_BATCH`).
- The default site serves `/srv` as plain files: data kept under `/srv` also gets a deny in the default server, so a missing app conf never exposes it.
- A package whose install starts its service on its defaults (default password, every address) has its units masked before apt and unmasked once configured.

## Installs and upgrades

- An upgrade goes through `release_swap`: it backs up what the new release may migrate and everything it runs from (code, venv, `node_modules`), and puts the old release back when the new one does not answer. A failed upgrade never leaves the service stopped.
- An install can run again after a failure at any step. State that says "done" (swizdb keys, locks, records of what was added) is written only once the step succeeded.
- swizzin edits only the keys it owns in an app's config file. It never rebuilds the file from a fixed list: the admin's other settings would vanish.
- Before purging packages an install recorded as added, check `apt_dependants`: when other packages need them, keep them and print the manual command.
- No `-march=native`: a build crashes once the server or its VM moves to another CPU. Use `-march=x86-64-v2` on amd64, nothing elsewhere.

## Turning on a protection

Before turning on a check (CSRF, login limit, HSTS, a bind address, a stricter permission), list every client that is not a browser: API clients (the *arr apps, autobrr), phone apps, swizdash, `box test`, other apps' scripts. Check each one still works, and fix the path they use rather than leaving them broken. Say in the CHANGELOG what cannot be undone (HSTS stays in browsers for its whole max-age).

## Dead code and duplication

- A branch reachable only by a build, package or state that no supported server can produce is dead: delete it together with its environment variable, its docs and its test-matrix cells.
- Before removing a package as unused, grep for the commands it provides, not only its name.
- The same block in two apps becomes a helper in `sources/functions`, with a header line. A factorization covers every copy in the same change; a copy that stays has its reason in the PR.
- One path form per script family: nginx scripts are called as `/etc/swizzin/scripts/nginx/<app>.sh`.

## Tests

- A `box test` that finds nothing to check fails or warns; it never passes.
- A test sends what real clients send: an API client sends no `Origin`, a browser always does.
