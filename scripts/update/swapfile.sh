#!/bin/bash
# The temporary build swap file was created readable by every account and never turned off: memory swapped into it
# stays readable, so it becomes root's only
[[ -f /.swapfile && ! -L /.swapfile ]] && chmod 600 /.swapfile
exit 0
