#!/bin/bash
# Deluge builds from before 2020 left /install/.libtorrent.lock, which box test then reads as an installed app
rm -f /install/.libtorrent.lock
