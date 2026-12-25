#!/bin/bash
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title OpenTile
# @raycast.mode compact
# @raycast.packageName Window Management
# @raycast.argument1 { "type": "text", "placeholder": "Command, e.g. left" }
# @raycast.argument2 { "type": "text", "placeholder": "Workspace, composition or split style", "optional": true }
set -eu
command=$1
shift
if [[ -z "${1:-}" ]]; then set --; fi
exec /Applications/OpenTile.app/Contents/Resources/opentile "$command" "$@"
