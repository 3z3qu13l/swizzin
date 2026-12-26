#!/bin/bash
# Nginx conf for *Arr
# Flying sausages 2020
# Refactored by Bakerboy448 2021
# Refactored by Brett 2023
# Written by servarr_nginx (sources/functions/servarr), shared with the other *arr apps
# no-login-limit: the paths open without the site password, API and feeds, take the API key only: nginx clears any login
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

servarr_nginx sonarr
