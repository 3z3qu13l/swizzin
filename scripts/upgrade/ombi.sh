#!/bin/bash

#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi

upgrade_release ombi Ombi Ombi-app/Ombi /opt/Ombi
