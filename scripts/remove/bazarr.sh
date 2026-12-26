#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

# its data is in its release folder: kept, it stays there alone
remove_app bazarr Bazarr "settings, database and history" /opt/bazarr/data - /opt/bazarr
python3_venv_remove bazarr
