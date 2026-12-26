#!/bin/bash
# Sick Gear Installer for swizzin
# Author: liara
# The steps Medusa, SickChill and SickGear share are in sources/functions/sickbeard

#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard

sickbeard_no_rival sickgear
#minver 3.7.2
apt_install git openssl libssl-dev python3 python3-dev python3-venv
sickbeard_install sickgear SickGear https://github.com/SickGear/SickGear.git sickgear.py
