#!/bin/bash
# Alfred Run Script, input as argv. A keyword can be followed by a saved name.
set -eu
query=$1
command=${query%% *}
if [[ "$query" == "$command" ]]; then
  exec /Applications/OpenTile.app/Contents/Resources/opentile "$command"
fi
exec /Applications/OpenTile.app/Contents/Resources/opentile "$command" "${query#* }"
