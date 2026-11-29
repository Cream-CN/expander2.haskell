#!/bin/sh
here=$(CDPATH= cd -P -- "$(dirname -- "$0")" && pwd)
exec sh "$here/build.sh" -Mode release "$@"
