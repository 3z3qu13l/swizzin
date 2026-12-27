# TL;DR:

1. Familiarize yourself with this guide and the code.
1. Make sure your PRs target the `master` branch.
1. PRs should meet specific criteria, including a completed checklist
    - If your PR doesn't meet the criteria, mark it as "Draft PR" and optionally prepend the title with `WIP:`.
1. Follow the 4-space indentation style in bash code, use `shellcheck` to catch errors, and add helpful comments for reusable code.
    - Use recommended VSCode extensions, and install required plugins/tools using `pre-commit install`.
    - Before every `git push`, run the CI's own check on every file: `pre-commit run --all-files` (see "Before pushing").
1. Place new software installations in `/opt`, configurations in `~/.config/`, and logs in `/root/logs`.
1. Ensure scripts are compatible with unattended installations through environment variables.
1. Use the provided `apt` handling functions and override default behaviors using available options.
1. Use the functions exported from `sources/functions/color_echo` for terminal prints and logging.
1. Use service files for application management 
1. Describe user management for your application when necessary.
1. For a new application, follow [Adding an application](#adding-an-application): its scripts, and its entry in the dashboard catalog.

----
# Contributing guidelines
Here are a couple things to take into account when contributing to swizzin.

This guide and the code are the documentation of this fork: upstream's docs do not cover it. You are expected to familiarise yourself with both.

In case anything is not clear, we're always happy to explain and teach why/how these things are done; feel free to ask in an issue of this fork.

## Merging against the `master` branch
This fork works on `master`: branch from it and target it with your PR. `box update` pulls `master`.

## Requirements for consideration
We expect the following criteria from a PR. You're more than welcome to ask us how to achieve any of these that you are not familiar with, and we'll be happy to help.
- A completed checklist
- No `shellcheck` finding at any level (error, warning, info or style), no `shfmt` diff: `pre-commit run --all-files` passes (see "Before pushing").
- A proof of the changes being tested

You are welcome to submit PRs that do not fit this spec, but they are required to be marked as Draft PRs and preferrably pre-pended with `WIP: ` at the beginning of the PR title. If that is the case, please mention what your outstanding TODOs for the PR are.

## Editor plugins and tooling
Please note that Extensions for VSCode should pop up as "recommended extensions", so just open it up and install them in one click!

### Required
Please make sure that you have the following plugins and tools installed and working correctly.

**NOTE**: You can install these with [`pre-commit install`](https://pre-commit.com/#install) and they will be applied before you make your commit

- `shellcheck` [VSCode Plugin](https://marketplace.visualstudio.com/items?itemName=timonwong.shellcheck) and [Binary](https://www.shellcheck.net/) (the version pinned in `.pre-commit-config.yaml`, 0.11 today)
  - If you are not using VS Code with the plugin above, please make sure to catch **anything** that `shellcheck` does not like.
  - Wherever you deem appropriate, add `#shellcheck disable=...` _inline_ to suppress the warnings.
- `shfmt` [VSCode Plugin](https://marketplace.visualstudio.com/items?itemName=mkhl.shfmt) and [Binary](https://github.com/mvdan/sh)
  - If you are not using VS Code with the plugin above, please make sure to apply formatting with the settings of [`.editorconfig`](.editorconfig), which shfmt reads (`shfmt -i 4 -ci -sr`)

### Suggested
These are just some super useful ones we really like that you should give a shot
- `shellman` [VSCode Plugin](https://marketplace.visualstudio.com/items?itemName=Remisa.shellman)
    - It's just a collection of super useful snippets
- `Bash IDE` [VSCode Plugin](https://marketplace.visualstudio.com/items?itemName=mads-hartmann.bash-ide-vscode)
    - Offers a lot of the Intellisense features that make VSCode worth using


## Directories and files
- Please use `/opt` to install any new software. **Avoid using home directories to install application binaries/source**
- When creating configuration for users, please add it to an appropriate folder under `~/.config/` when possible
- Please make sure to put any necessary code output into the default log files for swizzin, (`$log`, i.e. `/root/logs/swizzin.log`) *including* the `stderr`
- Make sure to create `.lock` files for your application under `/install/`
  - Record any application information that might need to be dynamically retrieved into the .lock file above.

## Bash code styleguide

### Formatting
We are a 4-space gang. Please make sure to run your code through `shfmt` with the right flags specified (see [Editor plugins and tooling](#editor-plugins-and-tooling)).

### Before pushing
Run `pre-commit run --all-files` before every `git push`, not only before opening the PR, and after every fix commit.

- It is the command the `lint` workflow runs, with the versions pinned in `.pre-commit-config.yaml`: shfmt, shellcheck following the files a script sources (`external-sources=true` in `.shellcheckrc`), ruff (lint and format), mypy (Python types, strict, `mypy.ini`), the shebang check and `check_units.py` (a systemd unit that runs as a user hides their SSH and GPG keys with `$(unit_hide_keys <user>)`, or says why not on a `# keys-visible: <reason>` line, and has a sandbox, `$(unit_sandbox <path>...)` or `$(unit_sandbox full)`, or a `# no-sandbox: <reason>` line). The workflow also runs `python3 -m unittest discover -s tests/python`: run it too when `sources/python` or `tests/python` changes. It also checks the syntax of the PHP files swizzin ships (`*.php`) with `php -l`: run `php -l <file>` on one you change, where PHP is installed, and `php tests/php/test_share_crypt.php`, which it also runs, when the share links' encryption changes.
- Commit first: it checks the files git tracks as they are on disk. An uncommitted change is not what the CI will see, and a new file not yet added is not checked at all.
- It checks every file, not only the ones your branch changed: a change in one file can break the check of another that sources it (a function defined twice, a helper sourced after its first use), and a change to `.shellcheckrc` reaches them all.
- The tests of the bash functions that carry the security (whose port gets a rule, what root writes in a user's home, the names, the ports, `release_swap`) run as root in a mount namespace of their own, on throwaway copies of `/etc` and `/home`: `sudo bash tests/bash/run.sh`, on a test server when you have no Linux. The workflow runs them too, on each supported release, in containers. Add a case there with a change to one of these functions.
- `bash -n` and `shfmt` alone do not replace it: they miss what shellcheck reports.
- It fails on every shellcheck finding, info and style notes included, and on the optional checks `.shellcheckrc` turns on (#342). Quote every expansion that holds one value, and put a list (packages, options) in an array rather than a string split on spaces. Fix the code; a `# shellcheck disable=SCxxxx` goes on the line, with the reason, only for a false positive or a pattern meant as it is (#342). For `$log` and the other variables box exports, put `# shellcheck disable=SC2154 # log is exported by globals.sh` on the first line that uses it.
- The hook versions are pinned by commit (`# frozen:` comments) and nothing updates them on its own: `pre-commit autoupdate --freeze` moves them, then update `pre-commit==` in `.github/workflows/lint.yml` to the same release of pre-commit. The workflows run on a fixed runner image (`runs-on: ubuntu-26.04`, not `ubuntu-latest`), so a new Ubuntu never changes the CI's tools under you: move it by hand, in every workflow, when GitHub retires it.
- `tests/python/test_sourced.py` fails when a script calls a helper of `sources/functions` without reading its file: bash only says so on the server, and goes on.
- On Windows, `pip install pre-commit` and run it as `python -m pre_commit ...`; the hooks install their own shellcheck and shfmt.

### Shellcheck
Please use `shellcheck` and its IDE plugins and resolve any warnings for the code you have contributed.

### Code re-use
Please familiarise yourself with the functions available under `sources/functions` as they handle a large amount of steps you might need to do manually.

A list of the files that are included on a `box` or a `setup.sh` by default are in `sources/globals.sh`

Whenever you are contributing code that might be generalized and useful for other applications, please add the functions to this location. When doing so, please give a quick comment into the file on what the purpose and possible return output is. e.g:
```bash
# Retrieves all users that are managed by swizzin
# Returns usernames separated by newline
```

#### Snippets
We have made a couple snippet definitions in the `.vscode` folder that should be getting loaded into your project whenever you open the workspace.

These should cover most of the functions included in `globals.sh`, but feel free to add yours if you have any suggestions

### Return codes
Please use `exit 1` or `return 1` when handling exiting due to some run-time errors

### Supported releases
swizzin supports the two latest LTS releases of Debian and of Ubuntu: today Debian 12 (bookworm) and 13 (trixie), Ubuntu 24.04 (noble) and 26.04 (resolute).

When a new LTS release ships, the oldest one of that distribution is dropped in the same change that adds the new one:
- its codename leaves the lists in `setup.sh` and `scripts/box`, after an `eol-<codename>` tag is pushed for the servers that still run it (`box update` sends them there);
- every branch, package name and pinned version that only served it is deleted, with the helpers and files only it used;
- README, this file, the images of the `bash` job in `.github/workflows/lint.yml` and the issue and pull request templates list the releases kept.

### Codename-based logic
When making logic based on distribution codenames, please structure it in such a way that introduces as little need for maintenance in the future as possible.

A practical example for this is handling packages that are no longer packaged for newer LTS releases. In such scenarios, please make it so that the "default" behaviour is for newer LTS releases, and the older LTS releases are treated as the outliers. e.g.:
```bash
if [[ $codename == "bookworm" ]]; then
  oldext=php-oldext
else
  oldext=
fi

# Apt install line which has $oldext in the package list (php-oldext: a package only bookworm still ships)

```
In this example, the default (`else`) behaviour triggers for current releases, and only the old one has the modified behaviour. When that old release is dropped, the whole `if` goes.

## Handling interactivity
Please make sure your scripts are compatible with the custom/unattended installation options through environment variables. This means that there should be a scenario in your script, where no interaction is necessary if necessary variables are available before the script started.

Please stick to the following:
- Pre-fix your variables with the name of the application to prevent collisions, e.g. `$APPLICATION_VARIABLE`
- Add it to `unattended.example.env` in the same PR, commented out, with what an empty value does: it is the list admins read to answer every question in advance.
- Ensure your script is checking the existance of the variable before triggering anything interactive, so that the scripts can skip over things if they are supplied through options.
  - e.g. `if [[ -z $APPLICATION_VARIABLE ]]; then read $APPLICATION_VARIABLE; fi`
  - e.g. `while [[ -z $APPLICATION_VARIABLE ]]; do [...] APPLICATION_VARIABLE=$verified-value [...] ; done`

## APT handling
We have developed our own internal set of functions for handling `apt` packages in a predictable and uniform way. In the event any of these functions encounter an error, they will (with default behaviour) ensure the rest of the script will not continue. Please use the following functions and see the available options. **Refrain from calling the raw apt equivalents of the functions below.** 

### Functions
* Exported and box-wide available functions. By default, the functions perform `apt-get update`s for you if the database is too old (more than 1h), runs sanity checks before installs, and checks apt's exit code so the script is killed in case something went wrong. These can all be overrode with the options below.
  * `apt_install [options] $1, $2, $3 ... [options]`
  * `apt_remove [options] $1, $2, $3 ... [options]`
  * `apt_autoremove`
  * `apt_upgrade [options]`
  * `apt_update [options]`
* Helpers, also exported. Please consult the `sources/functions/apt` file to see what they do and how they work.
  * `apt_repo_add <name> <app name> <key URL> <keyring> <source list> "<URL> <suite> <component>..." <package pattern>...`: an app's third-party repository, with its key and `apt_pin_origin`, then `apt_update`; all of it is taken back when apt cannot read it. Never write a file of `/etc/apt/sources.list.d` by hand
  * `apt_key_install <url> <keyring>`
  * `apt_pin_origin <name> <origin host> <package pattern>...`: right after an app's third-party apt source, limits that repository to the app's own packages (`/etc/apt/preferences.d/swizzin-<name>`, which its remove script deletes)
  * `apt_purge_keeping <folder>... -- <package>...`: purges packages whose scripts delete these folders, which stay
  * `apt_dependants <package>...`: the packages apt would remove along with these, one per line
  * `get_candidate_version`
  * `_get_last_apt_log`
  * `check_installed`
  * ... and a couple others

**FYI the default behaviour in most of the functions is to not issue `apt update` in case the last update was within an hour** with the exception of `apt_update`, which will always perform an update. It is therefore fine to issue an `apt_update` and an `apt_install`, as the update will only run once.

### Options
The following options can be used with any of the exported functions above to override their default behaviour.

* `--ignore-errors`
  * Allows script to continue in case an error was encountered, instead of killing the job script by default
* `--purge`
  * _Only for `apt_remove`_: performs the removal with the `--purge` flag sent to the `apt-get remove` command.
* `--recommends` / `--no-recommends`
  * _Only for `apt_install`_: performs the installation with the `--install-recommends` (or `--no-install-recommends`) flag sent to the `apt-get install` command.
* `--only-upgrade`
  * _Only for `apt_install`_: upgrades packages that are already installed, never installs a new one nor removes one to solve dependencies.

## Printing into the terminal
Please use the functions exported from `sources/functions/color_echo` that are available whenever something is ran from the context of either `box` or `setup.sh`. They print the control characters of a message as `?`, colours included: a file or user name in it cannot rewrite root's terminal.

### Output rules
The terminal shows a summary; `$log` keeps the detail. Apply these rules to the lines you add or change (no mass rewrite):
* One line per fact. A step that succeeds with nothing to say prints nothing, or is folded into a count (`Checked 12 users`).
* A failure says what failed and where to look: `Sonarr did not start, see $log`, never a bare `failed`.
* A command the admin should run goes on its own line, ready to copy, with nothing else on it.
* No blank lines, banners or separators between steps.
* Tool output (apt, curl, git, compilers) goes to `$log`, never to the terminal.

Example, a download that fails:
```text
Before:  Downloading Navidrome... failed
After:   The Navidrome download did not pass its checksum check, see /root/logs/swizzin.log
```

### Formatting prints
* Instead of making a sequence of the same exact echo calls to make new line separation, please use the `\n`, or make your quoted text span multiple lines (with no pre-pending white spaces) instead. The output will be nicely indented as a result.
* In general, there should be no un-styled prints thrown at the end-user.

### Logging
* The `echo_...` calls mentioned below will automatically make a copy of the messages.
* Please make sure that your `$log` variable is only used to refer to the path of the log (imported from either `setup.sh` or `box`)
* Any application return/verbose(-ish) print should go into the log file
  * Please make sure your `apt` calls are not `-q/--quiet` when forwarding to the log file, for example

### Available functions and uses
To see how a style looks, load the file in your own terminal and call the function with some text:
```bash
. /etc/swizzin/sources/functions/color_echo
echo_success "Installation complete"
echo_query "Can you tell me this please" "YES/no"
```
There is a wide choice of "styles" to choose from, please use them appropriately. Here is a small guide on their use
* Ensure you are correctly outputting to the log
* Make sure the `echo_...` calls are on the "inside of the function", not outside and around it.
* `echo_success` is meant to be the final echo printed in the event an installation was successful.
* `echo_error` is meant to be the final echo printed in the event something irrecoverable happens, or an abortion is encountered.
* `echo_warn` is meant to alert the user to some of the following examples:
  * Something irrecoverable is about to happen
  * A user-recoverable error has been encountered
* `echo_warn_open <app> <url>` warns that an app installed without nginx listens on every address, at `<url>` (`http://` for plain HTTP, `https://` for its own self-signed certificate), and that installing nginx moves it behind HTTPS. Print it in the install of a new app reached on its own port when nginx is not installed (older apps print only their address).
* `echo_info` is meant to highlight to user some important information such as the following examples:
  * ports that have been chosen
  * Important generated values that should be recorded
  * necessary follow up steps
  * pointers to documentation, etc
* `echo_query` is meant to highlight the fact user interaction is required
* `echo_progress_start` and `echo_progress_done` are meant to be used to "wrap" a chunk of code that can take a while to complete. If it takes more than 0.1s, you should probably wrap it in this. Examples could be:
  * Doing `apt` calls like `install`, `update`, `upgrade`, etc.
  * Generating ciphers/keys
  * Git pulls/clones
  * Downloads of larger files
  * Recursive `chown`s/`chmod`s on large directories
* `echo_log_only` is meant to store input directly into the logfile, and bypass the end user terminal entirely. Please log anything of note that could help troubleshoot anything when a user has problems, such as the following:
  * Any generated unique values that need to match some specification (e.g. ports)
  * Any variables that are getting assigned from either the user or from the return of a command/function



## Logging
As mentioned above, please ensure any relevant information/print that is generated during the script is corretly forwarded to the destination of the `$log` file.

If necessary, please append the `$log` forward with `2>&1` to redirect all `stderr` to `stdout`, and therefore into the log as well. If you expect these possibilities to happen, please make sure to catch this within your script and error out too, you know.

## Python applications
As a principle, please avoid installing Python2 applications. 

Python apps run in a venv of the system Python, made with `python3_venv` and run with `python3_venv_run` (`sources/functions/python`). `python3_app_packages <app>` installs their packages: give your app its branch. A release upgrade of Debian or Ubuntu changes the Python version, and those venvs no longer find their packages: add your app to `scripts/update/24-venv-python.sh`, which makes them again at the next `box update`, or have its upgrade check its venv (Decluttarr, Dispatcharr).

## Python helpers
Bash calls the programs; whatever has to parse a structured file or compute a hash goes to Python, in a module of `sources/python` rather than in a `python3 -c '...'` string or a `grep`/`sed` on XML or JSON:

- `swizlogin.py`: the password hashes and logins of the apps (Deluge, qBittorrent, the *arr apps, Sportarr, Tautulli, Listenarr, Requestrr, shinkro, calibre-web, the ConfigObj apps), each written as the app does. The password comes on stdin, never on a command line.
- `swizaccounts.py`: the account names of an app's SQLite database (autobrr, qui), for `box test`.
- `swizconf.py`: the settings swizzin imposes, put back into the config file an app kept from an earlier install (XML, or `key = value` lines, each in its `[section]`), through `_keep_user_conf`.
- `swizown.py`: a tree given to root without following its links, through `root_own_tree`.
- `swizxml.py`: values of an XML document (`config.xml`, Plex's `Preferences.xml`), through `_read_owned <file> | xml_value <tag>|@<attribute>...`: with several, one line each, for one start of Python. JSON stays with `jq`.

`sources/functions/swizpy` (sourced by `globals.sh`) runs them: `swizpy <module> [args]` as root, and as an app's account `code=$(swizpy_code swizlogin) || return 1` then `runuser -u <user> -- python3 -I -c "$code" ...`, since that account cannot read `/etc/swizzin`. Modules use the standard library only and run on Python 3.11 or newer (Debian 12's; an app's venv, made from the system Python, may run them), with type hints. Each module has tests in `tests/python` (`python3 -m unittest discover -s tests/python`, run by the CI), `ruff check` and `ruff format` run in pre-commit (`ruff.toml`), and so does mypy in strict mode (`mypy.ini`): every function, tests included, is fully annotated.

## Service files
Please include service files for application management. Use the `%i` feature for multi-user applications, avoid for single-instance applications.

## User management
Whenever possible, please describe how is user management done within your application, and how you have adjusted `box` to handle this.

## Documentation
Upstream's docs site does not cover this fork. Document a new application here: its row in `docs/test-matrix.md`, its variables in `unattended.example.env`, its project URL in `app_docs` (see [Adding an application](#adding-an-application)).

## Adding an application
An application is a set of scripts named after it (`<app>` below), which `box` finds by name.

| Script | When | What it does |
|---|---|---|
| `scripts/install/<app>.sh` | always | installs, then touches `/install/.<app>.lock` as its last step. Its unit has `Restart=on-failure` and `RestartSec=`, and `Wants=`/`After=network-online.target` when the app contacts a service as it starts |
| `scripts/remove/<app>.sh` | always | calls `remove_app` (below), which does the usual steps in the right order, then adds the app's own. Without it: asks about the data first, stops and disables the units, deletes them and runs `systemctl daemon-reload` (`remove_unit`), deletes `/opt/<app>` (`remove_release`), and its data (database, settings, config, the users' files) only when `ask_purge <app> <question>` (`sources/functions/ask`) returns 0: `<APP>_PURGE=yes`, or a yes to its question, which defaults to no and answers no without a terminal (the dashboard); kept, one `echo_info` line says what stays, where, and whether a new install uses it again; data a user can write to goes with `rm_as_user`, the nginx conf (`nginx_app_remove`), its `swizdb` keys, then the lock. A remove script that asks whether to go on and gets a no says what it kept and exits 10: `box remove` says the app was kept, goes on with the other apps, then exits 10. The install then runs over kept data: it uses it again, never stops on it |
| `scripts/nginx/<app>.sh` | the app has a web UI | writes `/etc/nginx/apps/<app>.conf` behind the master's basic auth (`/etc/htpasswd.d/htpasswd.<master>`, or `/etc/htpasswd` for the per-user apps), whose password nginx keeps from the app: `proxy_set_header Authorization "";` (`fastcgi_param HTTP_AUTHORIZATION "";` for PHP) after `auth_basic_user_file`, and in the `auth_basic off` locations under it, unless the app's own basic login checks that same password; a protected location without a trailing slash (`/<app>`) gets `$(nginx_bare_redirect <app>)` before it, so its bare path never answers 401. Exceptions, which nginx lets everyone reach: an app with a login of its own (calibreweb, emby, filebrowserquantum, gotify, jellyfin, jfago, navidrome, ombi, requestrr, tautulli, and on their own HTTPS port dispatcharr, superstation and uptimekuma; kavita, komga and seerr once their admin exists), Flood's page (its `/flood/api` keeps the password), the API and feed paths clients call with the app's key (the *arr apps, bazarr, listenarr, sportarr) and transfer.sh's downloads. The test of such an app calls `check_nginx` with `--open`, and checks the app's own login: a request without it refused (`check_login_asked`, or `check_login_form` for a login page answered with 200), or, for Requestrr and Listenarr, the login setting in their config read back; the script puts the app on 127.0.0.1 before it writes the conf: one nginx refuses then leaves the app closed, not open to the network without the site password; it fails when nginx refuses its conf, and the install stops there (`|| exit 1`); the caller reloads nginx: an install calls `nginx_app_setup <app> <Name>`, which runs the script and does it, and returns 1 without nginx. `box upgrade nginx` runs it again: it restarts the app only when it changed the app's config or unit (`nginx_sum`, `nginx_filter_changes`), and leaves a stopped app stopped |
| `scripts/upgrade/<app>.sh` | apt does not update it, and it has no updater the admin runs from its own UI | `box upgrade` runs it only for an installed app: no lock check. `upgrade_release <app> <Name> <owner/repo> <folder>` does the whole of it for an app installed from its latest GitHub release. Under `box upgrade --all` (`SWIZZIN_UPGRADE_ALL=true`), `ask` answers its default without asking, and a question without a default stops the script: give each `ask` the default that is safe without anyone reading it (`N`, or none, for anything destructive: no default makes `--all` count that app as failed), and add an app whose other questions (whiptail) cannot be skipped to the skip list of `_upgrade_all` in `scripts/box` |
| `scripts/tests/<app>.sh` | always | checks the real unit (enabled and active), port and page; passes with the app running and fails with it stopped (a command-line tool: checks the binary runs). Without it, `box test <app>` fails, saying the app has no test |
| `scripts/update/<app>.sh` | a migration for existing installs | runs on every `box update`: lock check, idempotent, never asks, one comment line on which installs it fixes |

- Code that install, update and upgrade share goes in `sources/functions/<app>`, with a header line and one line per function (arguments, effect): see `sources/functions/syncthing`.
- An app whose unit is not named `<app>` or `<app>@`, or that has more than one, gets its line in `app_units <app>` (`sources/functions/units`), which `box logs` and `box status` read; `app_unit_for <unit> <user>` names a template's instance for a user, and `catalog_rows <jq array>` reads fields of swizdash's catalog (log files, how to read versions).
- Use the shared helpers rather than your own: `_get_master_username`, `_get_user_list`, `_get_user_password`, `apt_install`/`apt_remove`, `apt_repo_add` and `apt_repo_remove <name> <keyring> <source list>` for a repository, `apt_record_added <key> <package>...` before an install and `apt_remove_added <key> <message>` for packages the server may have had before, `apt_install_icu` for the ICU library of the .NET apps, `github_latest_version`, `port <low> <high>` (a free port, recorded for the app in swizdb until `box remove` releases it: call it only for a port the app will use), `port_again <port> <low> <high> [<user>]` (the port a kept config names, or a new one when it is no longer free; `kept_port` for a `config.toml`), `swizdb`, `_os_codename`/`_os_distro`/`_os_arch`, `_os_arch_as <amd64 name> [<arm64 name>]` for the name a release gives the architecture, and the `echo_*` functions with `>> "$log" 2>&1`.
- Shared helpers, by file:
  - `sources/functions/utils` (sourced by the script), which also reads `ports`, `releases`, `firststart` and `tmp`:
    - `release_fetch <Name> <url> <file> <check>` for every download of a release: one set of time limits, the check, an error and exit; `github_latest_or_exit <Name> <owner/repo>` for its version, called `version=$(...) || exit 1`; `release_installed_version <folder>` for the installed one;
    - `github_release_asset <owner/repo> <regex>` for a release download URL;
    - `release_up_to_date <name> <owner/repo> <installed version>` at the top of an upgrade script, so the latest release already installed is not downloaded and restarted again (the install writes its version where the upgrade reads it);
    - `release_sum_ok <file> <asset_url> <sums_name>`, which `release_fetch` calls, to check a release download against the sums file its release publishes next to it;
    - `release_digest_ok <file> <asset_url>`, the same, to check a GitHub release download against the sha256 GitHub's API gives for it (its `digest`; fails for an asset uploaded before June 2025, which has none, and warns why it failed: GitHub's API out of reach or rate-limited, no sha256, or a different one);
    - `remove_app <app> <Name> <what its data is> <data folder> <owner> [<code folder>...]` for a remove script: the question first, then the unit, the data or the sentence that says it stays, the code, the nginx conf and the lock. Whatever can stop the script, such as `apt_remove`, goes before it or in a script that calls its steps itself: `remove_unit <unit>...`, `remove_release <folder>` (with its `.new` and `.old`), `nginx_app_remove <app> [<file>...]`;
    - `remove_instances <app> <what the data is> <what a new install does with it> <path in the home>...` for the first part of that of an app each user has an instance of;
    - `unit_dropin <unit> <name> <setting> <line>...` in an update script, to add lines to a unit written before them, never over the admin's own setting (`remove_unit` deletes it);
    - `server_ip` for the server's address;
    - `upgrade_peruser_app <app> <owner/repo>` and `remove_peruser_app <app> [<file>...]` (asks before deleting their `~/.config/<app>`) for the binary apps run as `<app>@<user>` (autobrr and qui for every user, netronome and shinkro for the master only);
    - `sources/functions/peruser`: `peruser_install <app> <user>...` and `peruser_adduser <app> <user>`, the whole install of an app run as `<app>@<user>` with its settings in `~/.config/<app>/config.toml` (autobrr, qui, Netronome, shinkro): its script only gives its config, its account command, its ports and its start command;
    - `install_release_bins <archive> <binary>...` to install only the binaries of a release archive as root's;
    - `release_bins_latest <app> <owner/repo> <amd64 name> <asset end> <sums name> <binary>...` to download, check and install those of the latest `linux_<arch>` release archive and record its tag for `upgrade_peruser_app`;
    - `root_own_tree <dir>` to give root a tree a user built (a venv, a build), without following its links;
    - `build_check_resources <name> <RAM MB> <disk MB>` to warn before a build on the server; `build_prepare <name> <disk MB>` for a C++ one, which also sets `$build_jobs` for its `-j` (never `$(nproc)`: one compiler per core can take all the memory) and where `build_mktemp` makes its folder;
    - `php_app_pool <app> <app name> [<processes>]` (`sources/functions/php`) for a PHP app: an account of its own, `swizzin-<app>`, and its pool at `/run/php-fpm-<app>.sock`, which its nginx conf names; `php_app_pool_remove <app>` in its remove script, and `check_php_account <app> <app name>` in its test;
    - `wait_http` to wait for an app to answer (below);
    - `units_running <unit>...` before an upgrade that cannot go through `release_swap` (a package, a build), then `restart_checked <app> <unit>...` with its output: restarts them and fails, naming them, when some do not stay up;
    - `sources/functions/python`: `python3_release_swap <name> <app> <version> <old version> <answers> <owner> <data dir> <file>...` does it for an app with a Python venv (Mylar, SABnzbd): the venv is copied, its packages installed, and it goes back with the release;
    - `release_swap [--tar] [--keep <folder>] [--venv <app>] <name> <unit> <dir> <version> <old version> <answers> <owner> <data dir> <file>...` to put a build made in `<dir>.new` in place, with a copy of the data files and the previous build put back when the app does not answer; with `--tar`, the whole data folder is archived instead, without the folders named after the first file (Superstation's recordings and caches); with `--keep`, a data folder inside `<dir>` moves to the new build and back (Kavita);
    - `release_backup <user> <dir> <suffix> <file>...` and `release_restore <user> <dir> <suffix> <file>...`, that copy of the data files and its restore, for an app whose own swap cannot use `release_swap`;
    - `rm_as_user <user> <path>...` to delete in a user's home as the user, with a warning for what is left;
    - `rm_owned_dir <dir>` to delete a folder under `/opt` that a user or an app account owns (its content as the owner, then the empty folder as root);
    - `git_update_kept <dir>` to update a git checkout a remove kept (`git pull --ff-only` as its owner, a warning when it fails);
    - `git_reset_to_release <dir> <owner/repo>` to put a new clone at the repo's latest GitHub release, still on its branch (for apps whose own updater follows the branch);
    - `tmp_cleanup_add <path>...` right after each `mktemp` (the file or folder is removed when the script ends, failed or not, by the EXIT trap it shares with `tmp_exec`; a script that sets its own EXIT trap calls `tmp_exit` in it).
  - `sources/functions/fail2ban`: `f2b_app_jail_write <app> <ports> <failregex> <line>...` and `f2b_app_jail_remove <app>` for an app that listens on every address itself with a password that also opens SSH.
  - `sources/functions/redis`: `redis_install` and `redis_remove`, the Redis packages of an app that runs its own in a unit named `<app>-redis`.
  - `sources/functions/npm`: `node_package_field <package.json> <key>` to read a field of a Node.js package without running it.
  - `sources/functions/units`: `unit_peruser_write <unit> <description> <ExecStart> [<[Service] line>...]` for the unit of an app each user runs, with its sandbox.
  - `sources/functions/fpm`: `install_fpm`, `build_deb <name> <version> <folder> <description> [<fpm option>...]` and `install_deb <name> <version> [hold]` (a build packaged in `/root/dist`, then installed), and `apply_root_patch <file> <label>` (applies the admin's own `/root/<file>` patch to a source tree before a build, when it exists).
  - `sources/functions/php`: `php_service_version`, `restart_php_fpm` and `php_fpm_settings <version>` (swizzin's php.ini values and `env[PATH]` in that PHP's FPM config, which the nginx install and update share).
  - `sources/functions/servarr`, for the *arr apps:
    - `servarr_install <app>`, `servarr_nginx <app>`, `servarr_remove <app>` and `servarr_test <app>`, the whole install, nginx, remove and test scripts of Sonarr, Radarr, Lidarr and Prowlarr (what differs between them is in `_servarr_app`);
    - `servarr_config_dir <app>`, the first step of an *arr install (creates the master's `~/.config/<App>` as the master, fails before anything is downloaded);
    - `servarr_api <app>` (local URL and API key, for apps that connect to them);
    - `servarr_config <app>` (its `config.xml`, read as the master);
    - `servarr_set_login <app> <user> <password> [own]` and `servarr_login_on <app> <user> <password>` (the app's own login);
    - `servarr_nginx_config <app>` (the `config.xml` settings behind nginx, rewritten only when one swizzin enforces is wrong).
  - `sources/functions/users`:
    - `_as_builder <user> <folder> <command...>` for a command that runs the code of others (npm, pip, uv, gem): without the variables of box, the secrets of `setup.sh --env` among them;
    - `_as_user <user> <command...>`, `_rewrite_file <owner> <file> <filter...>`, `_keep_user_conf <owner> <file> <key>...` (an app's fresh config on stdin: when `box remove` kept one, only these keys of it change) and `_write_user_file <owner> <file>` (content on stdin, replaced through a temporary file) for anything root reads or writes in a user's home;
    - `_user_conf_port <user> <file> <key>` to read a port from a user's config and `_valid_port <value>` to check one (1-65535);
    - `_bcrypt [<cost>]` for a bcrypt hash of the password on stdin;
    - `_install_sudoers <name> <content> [<fallback>]` for a sudoers drop-in checked by `visudo`;
    - `_download_listing_conf <name> <location> <folder>` for the nginx listing of a torrent client's downloads (add `<name>` to `_download_listings`, which `box fix-downloads` and the ACL cleanup read), and `_download_listing_drop <name> <default folder>` to take it away.
  - `sources/functions/nginx`:
    - `nginx_app_location <path> <upstream URL> [pass-login]` for a plain page behind the site password; `include /etc/nginx/snippets/proxy-app.conf;` in the location of an app with WebSockets, streams or uploads (it cannot set the snippet's directives again);
    - `nginx_own_head <app> <Name> <conf> <app port>...` for the start of the server block of an app on its own HTTPS port, and `check_nginx_port [--open] <Name> <app> <conf> [<path>]` (`sources/functions/tests`) for its test;
    - `nginx_main_host` for the main site's host name;
    - `nginx_ssl_listen <port> [<listen option>...]` for the listen lines of an app on its own HTTPS port, and `nginx_own_port <app> <port of its site file> <app port>...` to choose that port (kept across `box remove nginx` in swizdb `<app>/nginx-port`), and `nginx_conf_port <server block file>` to read the port back;
    - `nginx_sum <owner> <file>...` (a checksum taken before and after an edit) and `nginx_filter_changes <owner> <file> <filter...>` (whether a `_rewrite_file` filter would change the file, for an app that writes its config when it stops), so an nginx script restarts its app only for a change; `nginx_rewrite_restart <unit> <owner> <file> <warning> <filter...>` and, stopping the app around the edit, `nginx_rewrite_stopped` with the same arguments (the file is its config, or its unit), do the whole sequence, and `while_stopped <unit> <command...>` (`sources/functions/utils`) does it around another command; `box remove nginx` calls the app's `function <app>_off_nginx()`, in `sources/functions/<app>`, which puts it back on its own port once it has a login: `_reopen` rewrites its file and says where it is now, `_stays_closed` says why it stays on 127.0.0.1. An app only nginx reaches goes in `nginx_only` of `scripts/remove/nginx.sh`; a unit test checks that each app is in one of them;
    - `nginx_listens_public <port>` to restart the app anyway when it still listens on every address (a run stopped before the restart);
    - `nginx_app_conf <file> <app name>` (the conf on stdin) to write an app's `/etc/nginx/apps` conf or own site, checked by `nginx -t` and put back as it was when nginx refuses it (kept, with a warning, when another file is the one refused): every nginx script writes its conf with it, on every run;
    - `nginx_edit_confs <what> <file>... -- <command...>` for any other change to nginx's files (an edit in place, several files at once): same check, same way back;
    - `nginx_bare_redirect <path>` (an exact location sending `/<path>` to `/<path>/` before the site password is asked) and `nginx_bare_redirect_add <conf> <path>` (adds it to a conf written only once);
    - `nginx_drop_site_password <app>` to turn the site password off in `/etc/nginx/apps/<app>.conf` once the app has its own login (Kavita, Komga): it replaces the one-line `auth_basic "..."; auth_basic_user_file ...; proxy_set_header Authorization "";`, the app then getting its own `Authorization` header.
  - `sources/functions/flood`:
    - `flood_port <user>` and `flood_set_port <user> <port>` (the root-owned drop-in `flood@<user>.service.d/swizzin-port.conf` that gives the port);
    - `flood_register <user>` (the user's Flood account, made at install so no other local account makes it first, or, when it has accounts, logged in to with the user's swizzin login: refused otherwise) `flood_login <user> <password> [<curl option>...]` and `flood_accounts <user>` (the account names in its `users.db`, its index lines left out);
    - `flood_listen_no_nginx [<user>]` (Flood without nginx: opened only once every user has their Flood account);
    - `flood_auth_url <user>`.
  - `sources/functions/syncthing`: `syncthing_gui_address <user> <from> <to>`.
  - `sources/functions/localguard`: `local_guard_update [<app>...]`, the owner-only rules of the ports other local accounts could reach (below), and `local_guard_user_ports <user>`, the ports they cover for a user's instances (`box deluser` frees them).
  - `sources/functions/tests`:
    - `check_service <unit>` for the unit (for a template, its instance) to be enabled, so it starts again after a reboot, and active;
    - `require_nginx <name>` for an app only nginx serves: `check_nginx` skips without nginx, this fails;
    - `local_base_url <port> <base>` for the local URL of an app with the base path read from its config;
    - `user_local_url <user> <port> <conf> <key>` for that URL with the base path read from a user's config;
    - `check_user_url <user> <port> <conf> <key>` to query a user's app at that URL;
    - `check_login_form <name> <url> <marker> [<curl option>...]` for an app that answers 200 with its login form at every URL (Webmin): the page asked without a login holds that piece of the form;
    - `check_local_guard <name> <port>` for an app under `local_guard_update`: its port is in the loaded rules and another local account cannot connect;
    - `check_login_guard <name> <port>...` for an app of the `login` line of `_local_guard_nginx_apps`: the same, once nginx is there;
    - `check_login_asked <name> <url> [<code> [<curl option>...]]` for a test that the app asks for its login (401, the code it gives, the redirect to its login page, or `login`: any of 401, 403 or a redirect to a login page; options such as `-k` or `-X PUT`), and `check_sickbeard_login <app>` for Medusa, SickChill and SickGear;
    - for per-user apps, `set_up_for <app> <user> <file>` (skips only a user the app was never set up for, by a file its install writes), then `check_service <unit>` on the user's instance;
    - `check_own_login <name> <login> <target> <user>` for an app that logs in through its own API (`login_json <url> <who>` as `<login>` for a JSON `{username, password}` login, or a function of the test built on `login_body <who> <jq filter>`);
    - `check_accounts <name> <account>...` (account names on stdin, never a secret: the instance holds its user's account only; `db_accounts <autobrr|qui> <user> <database>` reads them from an app's SQLite database).
- An app on its own HTTPS port gets it, and the start of its server block, from `nginx_own_head` in its nginx script (`nginx_own_port` for the port, then `nginx_ssl_server_head <port>`: listen lines, the main site's certificate, SSL settings; it fails when the main site has no certificate), and writes the block with `nginx_app_conf <file> <app name>` (`sources/functions/nginx`), which checks it with `nginx -t`. `nginx_app_remove` leaves the port, for a new install over kept data; `remove_app` forgets it when the data goes. `box install letsencrypt` runs again every nginx script that calls `nginx_own_head` or `nginx_ssl_server_head`, so the app gets the new certificate.
- A location that proxies to an app includes `snippets/proxy.conf` or `snippets/proxy-app.conf`, or sets `proxy_set_header X-Forwarded-For $remote_addr;`, never `$proxy_add_x_forwarded_for`: that one keeps the address list the client sent, and an app reading its first address would trust an address the client chose.
- Every question needs an environment variable that answers it, prefixed with the app's name (`<APP>_PURGE`, ports). Add it to `unattended.example.env` in the same PR, commented out, with what an empty value does.
- Scripts run as root on servers shared by several accounts. Treat everything in a user's home as written by that user:
  - write, edit, create or delete there as the user (`_as_user`, `_rewrite_file`), folders included;
  - check a value read from it before use (for a port, `_user_conf_port` in a TOML config or `_valid_port` on the value); never `source` it, and never use it in `[[ … -lt … ]]`, `(( ))`, `$(( ))` or an array index, which bash evaluates as code;
  - root's downloads and builds go in `mktemp` paths registered with `tmp_cleanup_add`, never a fixed name in `/tmp`.
- A downloaded release file is checked before use, by the last argument of `release_fetch`: the name of the sums file its release publishes, else `digest` for a GitHub release, a sha256 in the code for a pinned version, `source` for GitHub's archive of a tag, which has none.
- An app that writes its own defaults on its first start (every address, no login) and gets its login and address from the install afterwards: call `firststart_offline <unit> [<port>...]` (`sources/functions/firststart`) before that start, before `apt_install` when its package starts it, and `firststart_online <unit>` once the login and address are set. Only this server reaches the app in between (a systemd drop-in, `IPAddressDeny`), and with its ports, given for every app that has no login yet, only root, nginx and the master among its accounts (`firststart_guard`, an nftables table of the unit, for an app that listens on 127.0.0.1 only: call `firststart_drop <unit>` and `systemctl daemon-reload` once its login is set): another account would read its API key or become its admin first. An app that makes its first visitor its admin, and already has one while its data was not kept by `box remove`, fails its install. Before the master's password goes to a local port, `unit_has_port <unit> <port>` checks that the app is what listens there. If the install ends first, the EXIT trap of `tmp_exit` stops the app and leaves the drop-in, which the next run writes again. An nginx location without the site password is written only after the login is set: nginx reaches the app from 127.0.0.1. When the login cannot be set, `install_no_login <unit> <name>` ends the install before `firststart_online` and the lock, the unit stopped and disabled, behind nginx too: other local accounts reach the app's port directly. `remove_unit` deletes a drop-in left behind; a remove script that does not use it calls `firststart_drop <unit>`.
- A per-user web interface or daemon on 127.0.0.1 (each user's torrent clients, Flood, qui, autobrr), or a page that makes its first visitor its admin (Seerr, jfa-go), is reached only by its owner, nginx (`www-data`) and root: `local_guard_update [<app>...]` (`sources/functions/localguard`) writes an nftables rule per port, in swizzin's own table `inet swizzin_local`, from the ports in the apps' configs: a connection's SYN from another uid is refused, a SYN-ACK from another uid than the owner's dropped. A port a user's file names is skipped, with a warning, below 1024, when a swizzin app or another account's listener has it, or when the users' nginx upstreams (root's) give it to another user; claimed by two users with no upstream, the one whose app listens on it keeps it. An app counts while its lock exists, its units run, or its install passes its name. Add the app's port reader to `_local_guard_entries`, call `local_guard_update <app>` in the install once the configs hold the ports and before the first start (`box adduser`'s per-user run too, the app being locked then), and `check_local_guard` in its test. `box remove`, `box deluser` (which also frees the ports with `local_guard_user_ports`), a failed install and every `box update` write the rules again; none of them can be stopped by apt, which installs `nftables` in a subshell. An app another account's app must reach on 127.0.0.1 gets that account in its entry, with the reason.
- An app that takes the master's password and does not limit the tries itself is also kept from the other users' accounts on its local port, where nginx's limit does not apply: add the name of its nginx conf to the `login` line of `_local_guard_nginx_apps`, and `check_login_guard <name> <port>` to its test. The master and the system's accounts (a media server's webhook) still connect, but those that fetch any address a user types (`rutorrent`, `lounge`: `fetchers` in `local_guard_update`).
- The nginx upstream of a user's instance is written with `nginx_user_upstream <user> <app> <port>` (`sources/functions/nginx`), never by hand: the port comes from a file the user writes, and nginx connects to the ports kept from their account. It refuses one that something else has.
- Every local TCP port an nginx conf hands requests to (`proxy_pass`, an upstream's `server`, in `/etc/nginx/apps`, `sites-enabled` and `conf.d`; the users' upstreams have their own rule) gets an answer-only rule from `local_guard_update`: only the app's account, and root, answers a connection there; who connects is not restricted. The account is the listener's when it runs in a system service (not another user's `<app>@<user>` instance), else the `User=` shared by the units `app_units <conf name>` gives (a template's: the master's instance); a unit without `User=` is root's; a port with neither, or below 1024, gets no rule. Name the conf after the app (or add the app to `app_units`) so a stopped app keeps its rule.
- A wait for the app has a limit, then an error: `wait_http [--status <code>] <url> <seconds> [<curl option>...]` (`sources/functions/utils`) for an HTTP answer (add `-f` to refuse an HTTP error), `timeout <seconds> bash -c '…'` or a try count for a file or a socket it creates.
- An install checks that the app works before it writes the lock, and ends with an error and exit 1 otherwise, in a state where it can run again: `app_must_start <name> <unit> <command...>`, whose command is `wait_http`, the app's own `_<app>_answers`, or `unit_stays_up <unit>` for an app without a web page; `peruser_answers <app> <user>...` (`user_app_answers <app> <user>` for the one user of `box adduser`) for the `~/.config/<app>/config.toml` apps, which `peruser_down` ends: the master's instance, or every one, not working fails the install, another user's is named in a warning.
- An app whose own login is the only one behind nginx, and that does not limit the tries itself (read its code), gets a limit: in its nginx conf, after `nginx_login_zone`, `$(nginx_login_limit login)` on a location that only takes logins, or `$(nginx_login_limit basic)` on the whole app when its clients send the password once, then a token. When they send it with every request (OPDS, phone apps), a limit would slow them down: add its path to the map of `nginx_login_zone` that logs the refused ones, which fail2ban counts. An app that limits the tries itself by address gets it too: nginx counts an IPv6 visitor by their /64, then by their /48, where the app takes each address for another visitor.
- A network call has a limit too: curl `--connect-timeout 10 --max-time 30` for a request, `--connect-timeout 10 --speed-limit 1024 --speed-time 60` for a download (it gives up once no data has come for a minute, never on a slow but working download), wget `--timeout=30 --tries=3`. A git clone or fetch needs nothing: `globals.sh` exports `GIT_HTTP_LOW_SPEED_LIMIT=1024`, `GIT_HTTP_LOW_SPEED_TIME=60` and `GIT_TERMINAL_PROMPT=0` (no login prompt) for every git call of box, which `runuser -u` keeps but `sudo`, `su -` and systemd units do not: there, pass `-c http.lowSpeedLimit=1024 -c http.lowSpeedTime=60`. A `git ls-remote`, a request, runs under `timeout 60`. pip (15-second socket timeout), npm (5 minutes per request), Yarn, pnpm and uv have limits of their own by default: no option needed.
- A per-user setup exits non-zero when it fails, so `box adduser` does not start that instance. Output that can echo a password (mysql, an app's CLI) does not go to the log.
- An app given a login: turn off its own "trust local addresses" setting (127.0.0.1 is every local account), and update what connects to it (its unit's stop command, its test, other apps' settings).
- `box test` checks that access is refused, not only granted: `check_nginx <path>` also runs `check_nginx_auth <path>` (no login: nginx's 401; an app on its own HTTPS port calls it with its URL), `check_login_asked <name> <url> [<code>]` checks the app's own login on its port (no login, asked as `nobody` as another local account would, as `www-data` on a port of `local_guard_update`, which refuses `nobody`: 401, or the code the app gives; on a URL where such a request is not counted as a refused login), a per-user app's test checks that its user's own login works (`check_own_login`, through `login_json` or a login function of the test), that a request without it is refused (`check_login_asked`) and that its instance holds its user's account only (`check_accounts`), never by sending another user's password to it, `check_login_limit [-d <data>|-H <header>] <name> <path>...` checks that nginx limits the tries on each form of the login path of an app under `nginx_login_zone`, `check_refused_banned <name> <path> <curl option>...` that fail2ban counts the refused passwords of an app whose clients send theirs with every request, and `check_own_port <unit>` that the app answers on its own port, with or without nginx.
- An app with its own login gets a function `<app>_chpasswd <user> <password> [<old password>]` in a file of `sources/functions`, written `function <app>_chpasswd()`: `box chpasswd` finds it by its name and calls it for the installed app, for the master, or for the user when the app is in `peruser_apps`. It warns itself when the password could not be changed; `while_stopped <unit> <command...>` (`sources/functions/utils`) stops the app around the change, and `chpasswd_by_hand <name>` is for an app whose accounts swizzin does not change. A unit test compares these functions with the chpasswd column of `docs/test-matrix.md`.
- Per-user apps join `peruser_apps` at the top of `scripts/box`, which `box adduser` and `box deluser` go through. `box adduser` starts the units `app_units` gives (`sources/functions/units`); `box deluser` has a branch for an app whose unit is not `<app>@<user>`. A `box adduser` that failed calls the app's per-user setup again: it must be able to run twice.
- A file the app writes outside its own folders and units (sudoers, sysctl, apt preferences, cron) goes in its remove script. One swizzin writes for itself, not for an app (setup, `box adduser`, an update script), is also taken away by `scripts/uninstall` (`box uninstall`).
- Add the app's row to `docs/test-matrix.md`, and update it whenever its scripts or user commands change.
- An app without a page on swizzin.ltd gets its project URL in `app_docs` (`sources/functions/utils`), which `box install` prints.
- Add a description to `sources/lang_en` (`box list`), and an entry to `catalog/apps.json` in [swizzin-dashboard](https://github.com/3z3qu13l/swizzin-dashboard), then a dashboard release and its version in `sources/functions/swizdash`.
- Removing an app: delete its install and upgrade scripts. Keep `remove/<app>.sh` for servers that still have it, its `nginx/` and `tests/` scripts while an update script or `box install/upgrade/remove nginx` still needs them, a warning-only `update/<app>.sh` if useful, and print a hint in `box` if something replaces it.
- Every server running this fork was set up from 2026-12-01 on: a state that no install, upgrade, update or remove script has produced since then needs no update step, warning or remove script. A state a current install, or an upgrade between supported releases (Debian 12→13, Ubuntu 24.04→26.04), can still produce stays handled, and so does a check that can fail at any time (an install that could not finish a step and asks to rerun `box update`).
- Two years, for states produced since: an update script, or a block of one, is deleted once the state it handles could not exist on any server updated in the last two years: no install has produced that state for two years, and its fix ran on every `box update` since. A warning that replaced such a fix goes with it. The remove script and the warning of an app removed more than two years ago are deleted too: `box remove <app>` then tells the admin to remove it by hand. A security warning and its remove script stay while the app can still run.

## Adding a qBittorrent version
The qBittorrent version menu is a fixed list on purpose: each minor version gets its own tested Qt and libtorrent minimums in `qbittorrent_version_info`. To add one (5.4 below), in `sources/functions/qbittorrent`:

- `whiptail_qbittorrent`: a `latestv54` line, its menu entry after `Repo` (raise the menu's list height with it) and its `case` branch.
- `qbittorrent_sha256`: the release built for it with the sha256 of its source archive (see "Updating pinned build sources"); `latest` is the newest there.
- `qbittorrent_version_info`: a `case` branch with the version's `stdcver` and `qt_minimum_version`, read from the release's own build requirements; check that the pinned libtorrent releases (`libtorrent_tag`, `RC_1_2` and `RC_2_0`) meet its minimum libtorrent version, or move them.
- What the new version changes for swizzin: a setting moved or renamed in `qBittorrent.conf` (as 5.3 moved the WebUI keys: `qbittorrent_webui_setting`, `qbittorrent_webui_before_53`, called by the upgrade on a downgrade), the login answers `scripts/tests/qbittorrent.sh` reads, and the authentication `scripts/nginx/qbittorrent.sh` relies on.

Dropping the oldest version removes its menu entry, its `case` branch and the code only it used. Update the README ("Versions"), the changelog, and the qbittorrent row of `docs/test-matrix.md` when its notes change.

Build and test on a VM, on each supported OS (Debian 12 and Ubuntu 24.04 also cover the `qt6-swizzin` path when their own Qt is older than the minimum), with both libtorrent branches (`LIBTORRENT_VERSION=RC_1_2` and `RC_2_0`) and two users:

- `QBITTORRENT_VERSION=<5.4.x> box install qbittorrent` on a fresh server, then `box test qbittorrent`;
- `box upgrade qbittorrent` from the previous minor version to the new one, and back: each user's port and password survive, `box test qbittorrent` passes;
- each user logs in to their own web UI through nginx, and `box chpasswd <user>` changes their qBittorrent password.

## Updating fpm
fpm, which packages what the rTorrent, libtorrent, Deluge and qBittorrent builds compile, is pinned on purpose: root runs it at every build, so a new release of fpm or of a gem it needs never reaches a server before it was tested. `install_fpm` installs exactly the gems listed in `sources/functions/fpm`, with `--ignore-dependencies`. To move to a new fpm release (X.Y.Z below):

- On a test VM, list the exact gems it needs, in a scratch folder: `gem install --install-dir /tmp/fpmtest --no-document fpm -v X.Y.Z && ls /tmp/fpmtest/gems` (each line is `<gem>-<version>`), then delete `/tmp/fpmtest`.
- In `sources/functions/fpm`: `fpm_version=X.Y.Z`, and `fpm_gems` with each of those gems as `<gem>:<version>` (fpm itself stays `"fpm:${fpm_version}"`).
- Update the changelog.

Always change `fpm_version` with the list: a server reinstalls fpm at its next build only when `/opt/fpm/.swizzin-version` differs from `fpm_version`, so a list changed alone never reaches the servers that already have fpm.

Test on a VM: a build that runs fpm (`RTORRENT_VERSION=<version> box install rtorrent`, compiled), then `cat /opt/fpm/.swizzin-version` shows X.Y.Z, `/opt/fpm` is root's, and a second build does not install fpm again.

## Updating pinned build sources
Root builds rTorrent, qBittorrent, libtorrent-rasterbar and Deluge from source, and installs the original swizzin project's qt6-swizzin and zlib-ng packages, so each is pinned with the sha256 of what is downloaded, or the commit of a git tag. A new release reaches a server only once it is added here.

The weekly `pins-check` workflow (`.github/scripts/pins_check.py`) compares these pins, acme.sh, fpm, Boost, Listenarr, ltConfig, swizdash and the fancyindex theme with their newest upstream release (each series offered, and a newer series), and checks that the libtorrent-rasterbar and Deluge tags still point at their pinned commit. It keeps one open issue, "Pinned versions behind upstream", with a comment each time its list changes, and closes it once every pin is current. A pin held back on purpose goes into `HELD` in the script, with the reason and what lifts it, and into the issue that tracks the held pins (#422): it is then printed to the job's log only, and no longer keeps the issue open (an issue closed by hand comes back the next Monday). The job fails, and leaves the issue alone, when a lookup finds no version: fix the script then. Run it by hand from the Actions tab (Run workflow); GitHub turns a scheduled workflow off after 60 days without activity in the repository, and the same tab turns it back on. A new pin goes into the script too.

- rTorrent and its libtorrent (`sources/functions/rtorrent`): a version is offered once it has a line in `rtorrent_sha256` and `libtorrent_rakshasa_sha256`: `curl -fsSL https://github.com/rakshasa/rtorrent/archive/refs/tags/vX.Y.Z.tar.gz | sha256sum`, and the same for `rakshasa/libtorrent`.
- qBittorrent (`sources/functions/qbittorrent`): `qbittorrent_sha256` holds the releases built, one per series the menu offers; the newest is `latest`. `curl -fsSL https://github.com/qbittorrent/qBittorrent/archive/release-X.Y.Z.tar.gz | sha256sum`. A new series also needs its case in `qbittorrent_version_info`.
- libtorrent-rasterbar (`sources/functions/libtorrent`): `libtorrent_tag` and `libtorrent_commit` per branch; the commit is `git ls-remote https://github.com/arvidn/libtorrent.git refs/tags/vX.Y.Z`.
- Deluge (`sources/functions/deluge`): `deluge_tag` and `deluge_commit`; for this annotated tag the commit is the `^{}` line of `git ls-remote https://github.com/deluge-torrent/deluge.git 'refs/tags/deluge-X.Y.Z*'`.
- qt6-swizzin and zlib-ng (`sources/functions/qbittorrent`): `qt_swizzin_version` or `zlib_ng_version`, and the sha256 of each package (`<distribution>-<codename>-<arch>`, amd64 and arm64) of that release.
- Quote the keys of these tables (`["0.16.28"]=`, `["debian-bookworm-amd64"]=`): shfmt rewrites an unquoted `[a-b]` as `[a - b]`, and the lookup then finds nothing.
- Update the changelog. Test on a VM: a build of the new version (`RTORRENT_VERSION=`, `QBITTORRENT_VERSION=`, `DELUGE_VERSION=2.2.x`) on Debian 13 and Ubuntu 26.04, then its `box test`; a qt6-swizzin or zlib-ng change needs a qBittorrent build on Debian 12 or Ubuntu 24.04, the only systems that install them.

## Updating acme.sh
acme.sh, which `box install letsencrypt` installs in `/root/.acme.sh` and root runs at every renewal, is pinned for the same reason. To move to a new release (X.Y.Z below, a tag of `acmesh-official/acme.sh`):

- Take the sha256 of its archive: `curl -fsSL https://github.com/acmesh-official/acme.sh/archive/refs/tags/X.Y.Z.tar.gz | sha256sum`.
- In `sources/functions/letsencrypt`: `le_acme_version=X.Y.Z` and `le_acme_sha256=<that sum>`.
- Update the changelog.

`box update` (`scripts/update/letsencrypt.sh`) and `box install letsencrypt` bring an older acme.sh to the pinned version (`le_acme_update`); a newer one is the admin's and stays. Test on a VM: `box install letsencrypt` on a server without `/root/.acme.sh` (a fake domain stops after the acme.sh step), then `/root/.acme.sh/acme.sh --version` shows X.Y.Z, `/root/.acme.sh/dnsapi/dns_cf.sh` exists and `crontab -l` has its `acme.sh --cron` line; `sed -i 's/^VER=.*/VER=3.0.0/' /root/.acme.sh/acme.sh`, then `box install letsencrypt` again updates it; with a real domain, `box test letsencrypt` passes.
