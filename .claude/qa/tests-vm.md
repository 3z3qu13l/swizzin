# VM test grid — swizzin fork

What "fresh install that succeeds" tests do not see. Drawn from the checklists of the `review` agent (`.claude/agent-memory/review/`); the source of each line is in brackets.

**Do not run everything every time.** Pick the families according to what the change touches:

| The change touches… | Families to run |
|---|---|
| an app `install` / `upgrade` script | 1, 2, 3, 6 |
| an `update` script (migration, repair) | 1, 3, 6 |
| permissions, ACLs, sudoers, user folders | 1, 4, 6 |
| passwords, accounts | 3, 4 |
| an app's login (added or changed) | 4, 6 |
| nginx, listen address, proxy | 5, 6, 7 |
| a login, an owner, `box adduser`, `deluser` or `chpasswd` | 4, 7 |
| apt sources, keys, OS versions | 2, 3, 6 |

## 1. Starting state of the server

Set the test server up with the default umask (022), unless the umask is what you test: a setup run under `umask 077` created `/etc/nginx` and `/etc/htpasswd.d` readable by root only, and nginx answered 500 (tracked in #230).

- [ ] **Old server updated** (installed with an earlier version of the fork, then `box update`), not only a fresh install. Typical leftovers: old systemd files with `%I`, `adoptopenjdk` Java, uninstalled packages in "rc" state. [systemd_template, first_run_wizard, new_jvm_app, deb_to_tarball]
- [ ] **At least two users**, one of them not the master. Check that the other user was not restarted or reconfigured for no reason. [update_repair_blocks]
- [ ] **`box update` run twice in a row**: the second pass changes nothing and shows no warning. [vendored_plugin_migration, acl_migration]
- [ ] **Interrupted migration** (Ctrl+C halfway, then rerun): the server picks up from an intermediate state without breaking. [bash_installer, ownership_migration]

## 2. OS versions and architectures

- [ ] **The oldest supported** (Ubuntu 24.04 noble, Debian 12 bookworm): older git, PHP and Qt6 (Qt 6.4 on bookworm and noble, so qBittorrent 5.x installs qt6-swizzin), apt sources in `/etc/apt/sources.list` on bookworm. [bash_installer, nginx_disable_symlinks, php_pool_split]
- [ ] **Debian 13 trixie**: `/tmp` in RAM (large files), SHA1 apt keys refused, `/etc/sysctl.conf` ignored at boot → **reboot the VM** and check again. [app_swap_install, os_support, sysctl_revert]
- [ ] **Ubuntu 26.04 resolute**: `test` and `sudo` rewritten in Rust (wrong permission checks, chatty `visudo -q`). [rust_coreutils, sudoers_acl]
- [ ] **ARM (arm64)**: package missing for the architecture, slow app start. [new_jvm_app, app_swap_install]

## 3. Failures to provoke

- [ ] **Failed download** during an upgrade (cut the network or block `github.com`): the old version must stay in place and work. [bash_installer, app_swap_install]
- [ ] **Broken apt source** (invalid key, dead repository): `box update` must not stop at the first script. [deb_to_tarball, apt_source_disable, bash_installer]
- [ ] **Full disk** during a config rewrite: the config must not end up empty. [config_rewrite]
- [ ] **`acl` package missing or disk without ACLs**: the user must not lose access (no nginx 500 error). [sudoers_acl, shared_profile_perm_walks]
- [ ] **No terminal**: `ssh server 'box …'`, cron job, unattended install (`setup.sh --env`, see `unattended.example.env`): the error message must stay readable. [password_plumbing]
- [ ] **`lsof` missing** on a fresh server + `apt` running (apt-daily): waiting for the lock still works. [apt_lock_wait]
- [ ] **The script fails**: `echo $?` after `box install|update` must be non-zero. [apt_lock_wait, first_run_wizard]

## 4. Booby-trapped data

- [ ] **Passwords** with a space, `'`, `"`, `\`, an accent, and starting with `-`: login OK in each app touched. [password_plumbing, new_jvm_app, bash_installer]
- [ ] **User names** with a `-`, and ending with `u`. [systemd_template, php_pool_split]
- [ ] **Symbolic links planted by a non-master user** where root writes or runs `chown` (e.g. `~/.config/<app>/settings.json -> /etc/shadow`): after the script, `/etc/shadow` still belongs to root. [root_ops_in_user_homes, apparmor_override, shared_profile_perm_walks]
- [ ] **FIFO planted** instead of a file root reads (`mkfifo`): the script does not hang. [root_ops_in_user_homes, root_helper_polling]
- [ ] **Odd value** in an app's config (port `8080; return 200`): it does not end up in the nginx conf. [loopback_bind_migration, root_ops_in_user_homes]
- [ ] **Value that bash evaluates**: `rm -f /tmp/pwn`, then `x[$(touch /tmp/pwn)]` in a numeric field a root script reads (a port in `settings.json`, an env file), also `1;}`, `0`, `70000`: no `/tmp/pwn` owned by root (`stat -c %U /tmp/pwn`), a warning, `nginx -t` still passes. [root_ops_in_user_homes]
- [ ] **Per-user setup that fails** (planted `~/.config` link, then `box adduser` or the user-mode install): the instance is neither enabled nor started, nothing listens on the app's default port. [root_ops_in_user_homes]

## 5. Network

- [ ] **Port other than 443** or NAT forwarding: login to the web interface OK. [reverse_proxy_host]
- [ ] **Docker container** (*arr) reaching an app on the host: still reachable if it moves to `127.0.0.1`. [config_rewrite]
- [ ] **Listen address chosen by hand** (LAN/VPN IP, `::`): kept after an update. [config_rewrite, loopback_bind_migration]

## 6. Full lifecycle

- [ ] **Install → upgrade → remove → reinstall.** After the removal, nothing is left:
  - [ ] no renamed apt source (`*.list.disabled` or similar) [apt_source_disable]
  - [ ] no orphan systemd unit or nginx conf [bash_installer]
  - [ ] `apt autoremove` did not remove a library used by another app [deb_to_tarball, new_jvm_app]
  - [ ] no ACL entry for the UID of a deleted user [named_acl_grant, php_pool_split]
- [ ] **`box remove nginx` afterwards**: apps moved to `127.0.0.1` become reachable again. [config_rewrite, loopback_bind_migration, web_terminal_restart]
- [ ] **`box install nginx` again**: nothing a removed app left in `/srv` is served without the site password (`curl -sk -o /dev/null -w '%{http_code}' https://127.0.0.1/<app>/`), and apps on their own HTTPS port keep it. [config_rewrite, served_root_leftovers]
- [ ] **App given a login**: as another local account, `curl` the app's local port without credentials → 401 for every user's instance (an app with a login form: on its API path, `/` redirects to the login page); `systemctl stop` of its unit leaves nothing in `systemctl --failed`; `box test` passes. [app_login_rollout, loopback_trust_multiuser, first_run_wizard]
- [ ] **Change started from the web terminal** (port 4200): the session is not cut off halfway. [web_terminal_restart]

## 7. Who can reach what

Run with the master, `alice` and `bob` (`box adduser`), on each app the change touches. Use curl with `-w '%{http_code}'` only. Credentials go through `-K -` on stdin and are read from `/root/<user>.info` into variables, never printed. [multi-user access checklist of the review agent, #306, #308]

- [ ] **Site password**: `https://127.0.0.1/<app>/` with the master's, alice's and no login. The codes must match the app's model in the wiki App catalog (Users column): a master-only app refuses alice (401), a per-user app shows each user their own instance.
- [ ] **The app's own login**: the expected account gets in, every other one is refused.
- [ ] **Owner chosen at install** (`<APP>_OWNER=alice`, `mylar_owner`, `CALIBRE_LIBRARY_USER`): alice gets in through nginx and in the app, the master does not. `box test <app>` passes. An owner who is not a swizzin user is refused at install.
- [ ] **`box chpasswd`**:
  - [ ] the user's new password works everywhere that user logs in, and the old one is refused;
  - [ ] `box chpasswd <master>` leaves alice's apps alone, and the reverse;
  - [ ] as alice, `sudo box chpasswd alice <new>` changes no shared or admin account that is not hers (point the role key at alice first, e.g. `swizdb set calibre/library_user alice`).
- [ ] **Per-user instances**: as alice, the URL or port of bob's instance answers 401 or 403, never bob's data.
- [ ] **`box deluser alice`** while alice owns an app: refused.

## Checks at the end of each test

- [ ] `nginx -t` and `visudo -cq` (the global one, not file by file) [sudoers_acl]
- [ ] `getfacl <folder>` on the folders touched: permissions read back, not assumed [acl_migration]
- [ ] No password in `/root/logs/*.log` or in `ps aux` while it runs [log_scrub, bash_installer]
- [ ] `/var/log/auth.log` does not fill up at each automatic check [root_helper_polling]
- [ ] `systemctl --failed` empty
