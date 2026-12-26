#!/bin/bash
# Medusa installer for swizzin
# Author: liara
# The steps Medusa, SickChill and SickGear share are in sources/functions/sickbeard

#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard

sickbeard_no_rival medusa
apt_install git openssl libssl-dev python3 python3-venv
sickbeard_install medusa Medusa https://github.com/pymedusa/Medusa.git SickBeard.py
