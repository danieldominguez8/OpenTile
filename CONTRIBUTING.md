# Contributing to OpenTile

[Open an issue](https://github.com/danieldominguez8/OpenTile/issues) for a reproducible bug or a feature idea. Include the macOS version, app, display arrangement, shortcut and expected result. Redact private window contents, names and paths from screenshots.

For a change, fork the project and make a branch. Run `swift test` and `./build.sh` with Xcode installed. Quit your installed copy before testing another build so they do not compete for shortcuts. A new build may need its own window control permission.

Check snapping and undo in Finder, and test both light and dark appearances for interface changes. For display changes, include a test with negative coordinates or unequal screen dimensions. Describe what you verified and any remaining limitations in your pull request.

Keep layouts and settings usable offline. Exclude build products, signing materials and personal workspace data. Contributions are under the project's MIT license.
