<img src="docs/icon.png" width="88" alt="OpenTile icon">

# OpenTile

Free MIT-licensed menu bar window manager for macOS 13+. No account or analytics. Window management works offline. Optional Sparkle update checks use GitHub.

[Download OpenTile 1.7 for Mac](https://github.com/danieldominguez8/OpenTile/releases/download/v1.7.0/OpenTile-1.7.0.dmg) · [Website](https://danieldominguez8.github.io/OpenTile/) · [Privacy and distribution](docs/distribution.md) · [Roadmap](https://github.com/danieldominguez8/OpenTile/milestones)

Open the notarized DMG, drag OpenTile to Applications and launch it. Use Getting started in the menu to review Accessibility permission. If upgrading from a development build, quit the old copy first. Renew window control access in System Settings if needed.

Focus a window and press **Control–Option–Space**. Hover over a tile to preview its location, then click to arrange the window. Press Escape to cancel.

<img src="docs/layouts.png" width="560" alt="OpenTile layout picker with halves, corners and custom zones">

## Install with Homebrew

```sh
brew tap danieldominguez8/opentile https://github.com/danieldominguez8/OpenTile.git
# If Homebrew asks for trust, review Casks/opentile.rb first.
brew trust --cask danieldominguez8/opentile/opentile
brew install --cask danieldominguez8/opentile/opentile
```

Skip the trust command on versions of Homebrew that do not offer it.

## New in 1.7

<img src="docs/composer.png" width="560" alt="Composer preview of three example apps in a main window and side stack">

Open **Tools** from the compact blue menu or the picker. The original layout shortcuts still work.

- **Menu** lets you pin favorites, reorder them and hide layouts. The full picker and right-click menu stay available.
- **Arrange** lets you select windows, split them into rows, columns, a grid, a main window with a stack, or your three custom zones. Choose the destination, send selected windows to it or rotate across screens. Undo reverses a batch. Rescue returns windows whose title bars are out of reach. Fill free space fits the active window into the largest available rectangle.
- **Composer** saves a named layout for two to six distinct applications. Start with the first app in the main slot. Move apps up to reorder. Enable Launch missing apps to open them when applying the layout. It uses the first eligible window per app. Custom layouts save a snapshot of up to three Studio zones.
- **Window actions** includes Gather windows, Move to pointer display, Fill free space and Rescue. The pointer display is the screen containing the cursor when the command runs.
- **Settings** includes optional sound, larger menu rows, preview color and opacity. Turn on the floating palette and drag a title bar with Shift held. Release on a preset. The palette uses up to eight pinned layouts, excluding Center and Restore, or a default set. With modifier controls enabled, hold Control and Option while dragging inside the active window to move it, adding Shift before dragging to resize. Release the modifiers before the mouse button to cancel. These gestures take precedence over the corresponding clicks in the focused window.
- **Integrations** include [Apple Shortcuts, CLI and launcher examples](Integrations/README.md).

Apps may enforce minimum sizes. Exact-placement counts reflect the frame read back from the app. Some windows, including those on other Spaces, may be reported differently by different applications. Refresh the selection after changing displays. Hidden, minimized and full-screen windows are skipped by group commands. A rescued window remains on a reachable display when its old screen is disconnected.

## Studio

<img src="docs/studio.png" width="560" alt="OpenTile Studio with a large left zone and two stacked right zones">

- **Zones** lets you draw three rectangles or enter percentages. Save them, then use Control–Option–Shift with 7, 8 or 9. Try the [community templates](docs/templates.md).
- **Automation** lets you choose per-app launch positions and associate a workspace with the current set of displays. Select Off to remove a rule. Open an app once to make it available in the list. Display identifiers can change with hardware configuration.
- **Snap Assist** offers another eligible window after snapping a half, third or two-thirds. Press Escape to dismiss. Turn it on under Automation.
- **Cycling** is optional. Repeat a Control–Option arrow within 1.6 seconds for half, third, two-thirds and restore.
- **History** shows the previous positions of changed windows. Restore an entry to reverse changes back to that point. Closing a window removes the ability to restore it.
- **Focus mode** centers the active window and dims its surroundings. Use Control–Option–Shift–F again to restore it. Switching or moving the window clears dimming.

## Window actions

Use the Window actions menu or hold Control, Option and Shift together.

| Key | Action |
| --- | --- |
| Left / Right arrow | Move between displays, keeping proportional size and position |
| S | Swap with a nearby standard window on the same display, favoring less overlap |
| Z | Undo the last arrangement, including a swap or workspace restore |

Undo keeps up to 30 arrangements in memory until quit. Restore returns the focused window to its original frame. If a window closes, undo skips it. Swapping works best with two visible windows. System window order and app minimum sizes can affect results.

## Settings

Choose Settings in the menu to enable startup at login, turn hover previews on or off, or set 0–32 points of spacing. Gaps take effect on the next snap. Login starts disabled. macOS may ask you to approve the login item.

At the bottom of Settings, More apps by the developer lists compatible Mac apps. Capture Plus requires macOS 14 or later. Ironstride and Crosscut require macOS 15 or later on Apple silicon. Selecting an app opens its App Store page. The last row, Developer's Discord, opens the OpenTile community for suggestions and help.

<img src="docs/settings.png" width="560" alt="Startup, layout and appearance settings">

## Build and try

With Xcode installed, run `swift test`, then `./build.sh`. Copy dist/OpenTile.app to Applications and open it. Allow OpenTile in System Settings → Privacy & Security → Accessibility (Device Control and Data Access on some versions) so it can read and change focused window positions and sizes. Relaunch if necessary. The build uses the first available Apple Development identity. Set OPENTILE_SIGN_IDENTITY to select another identity. Without a certificate, ad-hoc builds may require permission again after rebuilding. Use Enable window control in the menu to request access.

Try a resizable Finder window. Hold Control and Option together with the following keys.

| Key | Action |
| --- | --- |
| Arrow | Corresponding half |
| 1 / 2 | Upper left / right |
| 3 / 4 | Lower left / right |
| T / M / B | Top, middle, or bottom third |
| U / D | Top or bottom two thirds |
| L / R | Left or right half of the bottom third |
| Return | Maximize within usable screen |
| Delete | Restore geometry from before the first snap |

Drag a title bar to a side, corner, top (maximize), or bottom (lower half). Release when the preview appears. Use the split rectangle menu to disable drag snapping if it conflicts with macOS tiling. Quit other window managers while testing. Shortcuts marked unavailable are still accessible from the menu.

Restore history stays in memory for up to 100 windows until quit. Minimum window sizes, fullscreen apps and apps with limited Accessibility support may prevent exact placement.

## [Contribute](CONTRIBUTING.md)

For bugs include macOS version, app, display arrangement, and steps to reproduce. Please omit private window contents. Contributions that improve keyboard accessibility, localization and multi-display handling are welcome. Run the tests and try a snap and restore in Finder before submitting changes.

## Picker and workspaces

Click the menu bar icon for a single column of commands with blue placement diagrams. Expand Window actions, Columns, Sixths or Custom zones in place. Scroll on smaller displays. Press Control–Option–Space for the larger visual picker or right-click the menu bar icon for the native command menu. The picker remembers the window that was active when it opened. Escape closes it.

| Additional shortcut | Action |
| --- | --- |
| Control–Option–J / K / I | Left / center / right column |
| Control–Option–H / N | Left / right two thirds |
| Control–Option–Shift–1 through 6 | Sixths, reading across the top row first |
| Control–Option–C | Center at current size |

In Shortcuts, choose an action, modifiers and a key, then Apply. Choose None to disable it. Use default loads the original combination for review before Apply. Letter keys use US positions. Unavailable global shortcuts have no shortcut beside the menu item.

Workspaces saves positions locally for open standard windows of visible apps. It skips minimized and full-screen windows. It matches by bundle ID and window order, so two documents may swap places. It stores display numbers and proportional frames, without titles or file contents. A missing display falls back to the main screen. Restore only affects running apps.

Turn on linked resizing in the picker to adjust a neighboring window when you release the mouse after resizing. Both windows must have been arranged by OpenTile this session and share a full edge. App minimum sizes can cause overlap.
