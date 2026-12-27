#!/bin/bash
# sources/functions/color_echo: what a message prints and logs, in bash alone

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh

log=/root/echo.log
# shown <text>, logged <text>: the message on screen, and in the log without its date
shown() { echo_info "$1" 2>&1; }
logged() {
    : >"$log"
    echo_info "$1" >/dev/null
    sed -E 's/^\[[A-Z][a-z]{2} [A-Z][a-z]{2} [0-9]{2} [0-9:]{8}\] //' "$log"
}
t=$'\t'
check "a message" "INFO${t}hello" "$(shown hello)"
check "its log" "INFO${t}hello" "$(logged hello)"
check "its lines are indented" "INFO${t}a"$'\n'"${t}b" "$(shown 'a\nb')"
check "not in the log" "INFO${t}a"$'\n'"b" "$(logged 'a\nb')"
check "accents and symbols stay" "INFO${t}é ✔ à" "$(shown 'é ✔ à')"
check "control characters do not" "INFO${t}a?[31mb?c?d" "$(shown $'a\e[31mb\rc\x7fd')"
check "nor those of UTF-8" "INFO${t}a?b" "$(shown $'a\xc2\x9bb')"
check "nor its other escapes" "INFO${t}a\\033[31mb" "$(shown 'a\033[31mb')"
check "a printf format is text" "INFO${t}100%s %d" "$(shown '100%s %d')"
long=$(printf 'word%.0s ' {1..40})
check "a long line is folded at 72" "72 yes" "$(shown "$long" | tr -d '\t' | sed 's/^INFO//' | awk '{ if (length($0) > m) m = length($0) } END { print (m <= 72 ? 72 : m), (NR > 1 ? "yes" : "no") }')"
check "and whole in the log" 1 "$(logged "$long" | wc -l)"
check "a message for the log only" "" "$(echo_log_only secret)"
check "is there" yes "$(grep -q "LOG${t}secret" "$log" && echo yes)"
check "without a log, on screen" "LOG${t}x" "$(log='' && echo_log_only x)"
fold() { echo folded; }
check "bell=false silences the bell" no "$(term_bell=$'\a' bell=false && echo_warn x 2>&1 | grep -q $'\a' && echo yes || echo no)"
check "which a warning rings" yes "$(term_bell=$'\a' && echo_warn x 2>&1 | grep -q $'\a' && echo yes || echo no)"
# shellcheck disable=SC2123 # on purpose: no program can be found
check "a short message starts no program" "INFO${t}hi" "$(PATH=/nowhere && echo_info hi 2>&1)"

exit "$fails"
