#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

echo_log_only "Checking that ffmpeg runs"
ffmpeg -version >> "$log" 2>&1 || {
    echo_warn "ffmpeg -version failed"
    BAD=true
}

evaluate_bad "ffmpeg"
