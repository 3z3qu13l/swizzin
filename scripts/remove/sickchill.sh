#!/bin/bash
# SickChill removal; SICKCHILL_PURGE=yes deletes its settings, shows and history without a question

#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard

sickbeard_remove sickchill SickChill
