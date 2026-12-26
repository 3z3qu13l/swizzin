#!/bin/bash
# FileBrowser Quantum upgrader

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/filebrowserquantum
. /etc/swizzin/sources/functions/filebrowserquantum

upgrade_release filebrowserquantum "FileBrowser Quantum" gtsteffaniak/filebrowser "$fbq_dir"
