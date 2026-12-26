#!/bin/bash
# SickChill installer for swizzin
# Author: liara
# The steps Medusa, SickChill and SickGear share are in sources/functions/sickbeard

#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard

sickbeard_no_rival sickchill
apt_install git python3-dev python3-venv
sickbeard_install sickchill SickChill https://github.com/SickChill/SickChill.git SickChill.py
