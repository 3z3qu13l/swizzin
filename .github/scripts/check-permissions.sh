#!/bin/bash
# The modes git records for swizzin's files: executables 755, sourced files 644, folders 755
exit_code=0

check_permission() {
    expected=$1
    file=$2

    permissions=$(stat -L -c "%a" "$file")
    if [ "$permissions" != "$expected" ]; then
        echo "'$file' has incorrect permissions '$permissions', should be '$expected'"
        return 1
    fi
}

# check_all <mode> <find arguments...>: checks every path find prints; NUL-separated, so a name with a space is one path
check_all() {
    local expected=$1 file
    shift
    while IFS= read -r -d '' file; do
        check_permission "$expected" "$file" || exit_code=1
    done < <(find "$@" -print0)
}

# the scripts, setup.sh and the CI's own scripts are run: --rwxr-xr-x = 755
check_all 755 scripts setup.sh .github/scripts
# sources are sourced or read: --rw-r--r-- = 644, their folders 755
check_all 644 sources -type f
check_all 755 sources -type d

exit "$exit_code"
