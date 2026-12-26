#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard

sickbeard_test sickchill SickChill
check_nginx "sickchill" || BAD=true

evaluate_bad "sickchill"
