#!/bin/bash
# sources/functions/users, _as_builder: npm, pip and gem do not get the variables box has

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh

export LE_CF_API=cf-key PLEX_CLAIM=claim-x pass=master-pw https_proxy=http://proxy:3128 LANG=C.UTF-8
mkdir -p /srv/build
out=$(_as_builder user1 /srv/build env HOME=/srv/build npm_config_cache=/srv/c sh -c 'id -un; pwd; env')
check "as the user, in the folder" "user1 /srv/build" "$(head -n 2 <<<"$out" | paste -sd ' ')"
check "no secret of the --env file" "" "$(grep -E 'cf-key|claim-x|master-pw' <<<"$out")"
check "what the build is given" "HOME=/srv/build npm_config_cache=/srv/c" "$(grep -E '^(HOME|npm_config_cache)=' <<<"$out" | sort | paste -sd ' ')"
check "the proxy and the language stay" "LANG=C.UTF-8 https_proxy=http://proxy:3128" "$(grep -E '^(LANG|https_proxy)=' <<<"$out" | LC_ALL=C sort | paste -sd ' ')"
check "box keeps its own" "cf-key" "$(printenv LE_CF_API)"
check_rc "the exit code of the command" 3 _as_builder user1 / sh -c 'exit 3'
check_rc "a folder that is not there" 1 _as_builder user1 /nowhere true
check "stdin reaches it" hello "$(_as_builder user1 / cat <<<hello)"
(
    _limit_user_commands
    [[ $(_as_builder user1 / id -un) == user1 ]]
)
check "with the time limit of box update too" 0 "$?"

exit "$fails"
