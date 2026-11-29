#!/usr/bin/env fish
set -l here (dirname (status filename))

if not test -f "$here/build.sh"
    echo "build.fish: 找不到同目录的 build.sh" >&2
    exit 2
end

exec sh "$here/build.sh" $argv
