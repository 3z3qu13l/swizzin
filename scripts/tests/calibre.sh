#!/usr/bin/env bash
# Calibre tests: no service or page, the command-line tools calibrecs and calibreweb use run

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

for bin in calibredb calibre-server ebook-convert; do
    echo_log_only "Checking $bin runs"
    "$bin" --version >> "$log" 2>&1 || {
        echo_warn "$bin does not run"
        BAD=true
    }
done

evaluate_bad "calibre"
