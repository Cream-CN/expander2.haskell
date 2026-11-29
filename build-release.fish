#!/usr/bin/env fish
set -l here (dirname (status filename))
exec sh "$here/build.sh" -Mode release $argv
