# Use OpenTile from other tools

The signed universal build includes the **Arrange Windows with OpenTile** action for Apple Shortcuts. In Shortcuts, add the action, enter a command, and add a second value only for a named workspace, a composition or a split style. To use Siri, name and run that shortcut. Shortcuts controls whether it is available on your system.

## Command line

With OpenTile in Applications, run the bundled tool directly or make a shell alias.

```sh
alias opentile='/Applications/OpenTile.app/Contents/Resources/opentile'
opentile --help
opentile bottom-third
opentile split columns
opentile workspace "Home office"
opentile compose "Review desk"
```

A tile or `fill` targets the frontmost window at invocation, which may be Terminal itself. The Shortcuts action also honors the picker’s captured window. Use a global shortcut or a saved workspace to avoid bringing a launcher to the foreground. A shell invocation may require Accessibility permission for the calling app. Only authorize software you trust.

| Command | Effect |
| --- | --- |
| `split columns`, `split rows`, `split grid`, `split main` | Divide all eligible windows on the pointer display |
| `rescue` | Recover inaccessible windows to that display |
| `gather` | Bring eligible windows from other screens to that display |
| `rotate` | Cycle eligible windows through displays |
| `teleport` | Send the active window to the pointer display |
| `workspace NAME` | Restore already open windows |
| `compose NAME` | Launch missing apps in a saved composition and arrange their first eligible windows |

Run `--help` for the complete list of tile names. The CLI runs in a separate process and has no shared undo history. Exit codes are 0 for exact placement, 1 for missing, constrained or failed targets, and 64 for invalid syntax. Nothing accepts web requests or executes arbitrary arguments as code.

## Launcher templates

- Raycast — add the folder containing `opentile-raycast.sh` as a Script Commands directory.
- Alfred — connect a keyword to a Run Script action with input as argv and invoke `opentile-alfred.sh "$1"` using its full path.
- Stream Deck — assign a button to an Apple shortcut created above, or run the example `OpenTile-Left.command` with a shell action that preserves foreground focus. Opening a .command file in Terminal may target Terminal.

These templates require the respective software. Review local scripts before using them. No third-party launcher is required by OpenTile.
