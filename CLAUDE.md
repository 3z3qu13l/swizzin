# swizzin (fork 3z3qu13l)

## Review

In this repository the review agent is the **`review`** subagent (`.claude/agents/review.md`). Use it when a review is requested and before any PR, in place of any other reviewer (the `code-review` skills, the `code-critic` agent).

## Pull requests

Before every `git push` (first push, fix commits, review fixes), run `python -m pre_commit run --all-files` after committing, and push only when it passes (plus `python -m unittest discover -s tests/python` when Python changed): it is the CI's own check, on every file (CONTRIBUTING, "Before pushing"). A brief given to an agent that writes code asks for the same command, not `bash -n` and `shfmt` alone.

That check fails on every shellcheck finding, info and style notes included (#342): fix the code, and add a `# shellcheck disable` only for a false positive, on the command, with the reason.

PR title **and description** in **English**, like commit messages. The title follows the commit format (`fix(app): …`, `feat: …`).

## Adding or removing an application

Any application added, removed or renamed (`scripts/install/<app>.sh`) also has an entry in the dashboard catalog: `catalog/apps.json` in the `3z3qu13l/swizzin-dashboard` repository. Without it, the app has no Install button in the dashboard.

- Propose it from the start, in the same plan as the swizzin PR, without waiting to be asked.
- Then: dashboard PR, release (see its CHANGELOG), then `swizdash_version` and `swizdash_sha256` in `sources/functions/swizdash`.

## Test matrix

`docs/test-matrix.md` has one row per application. Update it in the same PR as a change that:

- adds, removes or renames an app (a removed app moves to "Removed applications" while its remove script exists);
- adds or removes one of its scripts (`scripts/{install,upgrade,remove,nginx,tests}/<app>.sh`);
- adds or removes an `<app>_chpasswd` function (`sources/functions`), or changes the app list of `box adduser` and `box deluser` (`peruser_apps` in `scripts/box`);
- changes what `box remove nginx` does to an app (`scripts/remove/nginx.sh`), its web address, its architectures, its env vars or a fact in its Notes (unit name, "Needs nginx", dependencies);
- changes the apps `box upgrade --all` skips (`_upgrade_all` in `scripts/box`).

The matrix must match the scripts: a `—` cell that became wrong misleads the person testing.

## Script rules

`.claude/rules/scripts.md` holds the rules every script follows (privileges, races, upgrades, protections, dead code, duplication, tests). Read it before writing or reviewing a script, and add a rule there when a bug shows a new class of mistake.

## Clean code

The goal is code that stays clean, maintainable and documented. On every change:

- Remove the dead code the change leaves behind (functions, files, branches for unsupported OS, migrations no server can still need), and point out any other dead code found on the way.
- Before writing a block that already exists elsewhere, reuse or extract the shared helper (`sources/functions/<file>`) rather than copy it.
- Give each helper file a header line, and each shared function one line on its arguments and effect. Keep CONTRIBUTING ("Adding an application"), README and `box help` in line with the code.
