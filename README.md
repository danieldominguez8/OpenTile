<img src="docs/icon.png" width="88" alt="OpenTile icon">

# OpenTile

Free MIT-licensed menu bar window manager for macOS 13+. No account or analytics. Window management works offline. Optional Sparkle update checks use GitHub.

[Download OpenTile 1.8 for Mac](https://github.com/danieldominguez8/OpenTile/releases/download/v1.8.0/OpenTile-1.8.0.dmg) · [Website](https://danieldominguez8.github.io/OpenTile/) · [Privacy and distribution](docs/distribution.md) · [Roadmap](https://github.com/danieldominguez8/OpenTile/milestones)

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

## New in 1.8

Open **Drag regions…** to customize the eight trigger areas around the screen and the adjustable Shift overlay. Hold Shift while dragging a title bar and release Shift or the mouse over a region. [Try it on the website](https://danieldominguez8.github.io/OpenTile/) or see the [gesture guide](#drag-regions).

<img src="docs/shift.png" alt="OpenTile Shift layout editor with adjustable dividers" width="580">

Three optional features in **Settings → Smart windows** start off. Enable only the ones you want.

- **Snap to nearby windows** aligns the dragged window with an adjacent on-screen window within 12 points of the desired gap. Drag snapping must be on. Shift actions and edge regions take priority. Disabled edges stay disabled.
- **Fill space when a tile closes** can expand a remaining window over the combined area of two OpenTile placements sharing a full edge. This applies to recently arranged windows in the same session and visible workspace, when macOS reports closure and there is one unambiguous neighbor. Use Undo to undo the resize. Moving, resizing or minimizing a tile can break the pairing.
- **Remember sizes by app** saves the width and height of an exact OpenTile placement on this Mac. It applies to the first eligible window on the next app launch. Explicit placement rules and Composer take priority. Use **Forget saved sizes** to clear stored dimensions.

## Window tools

<img src="docs/composer.png" width="560" alt="Composer preview of three example apps in a main window and side stack">

Open **Tools** from the compact blue menu or the picker. The original layout shortcuts still work.

- **Menu** lets you pin favorites, reorder them and hide layouts. The full picker and right-click menu stay available.
- **Arrange** lets you select windows, split them into rows, columns, a grid, a main window with a stack, or your three custom zones. Choose the destination, send selected windows to it or rotate across screens. Undo reverses a batch. Rescue returns windows whose title bars are out of reach. Fill free space fits the active window into the largest available rectangle.
- **Composer** saves a named layout for two to six distinct applications. Start with the first app in the main slot. Move apps up to reorder. Enable Launch missing apps to open them when applying the layout. It uses the first eligible window per app. Custom layouts save a snapshot of up to three Studio zones.
- **Window actions** includes Gather windows, Move to pointer display, Fill free space and Rescue. The pointer display is the screen containing the cursor when the command runs.
- **Settings** includes optional sound, larger menu rows, preview color and opacity. With modifier controls enabled, hold Control and Option while dragging inside the active window to move it, adding Shift before dragging to resize. Release the modifiers before the mouse button to cancel. These gestures take precedence over the corresponding clicks in the focused window.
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

## Drag regions

Choose **Drag regions…** from the menu bar or **Settings → Layout**. **Snap when dragging** turns both edge snapping and Shift actions on or off. Your choices are saved on this Mac.

### Shift overlay

1. Drag a window by its title bar and hold **Shift**. Four light-blue regions appear on the display under the pointer.
2. Move the pointer into a region. A brighter border shows where the window will land.
3. **Release Shift** to snap immediately, even if you are still holding the mouse. Then release the mouse. Releasing the mouse first while Shift is held also works. Press **Control–Option–Shift–Z** to undo the move.

Open **Drag regions… → ⇧ Shift** to pick a layout. Start with four quarters, two or three columns or rows, six sections, or one large pane beside two stacked panes. Drag a blue handle or use the percentage controls to move the dividing lines. **Reset dividers** restores the selected preset’s proportions. Choosing another preset starts with its default proportions. Your active layout scales to each display’s usable area and respects the window gap.

**Shift action** also offers **Floating palette** and **Off**. The palette shows up to eight pinned layouts, excluding Center and Restore, or a default set. Hold Shift while dragging and release the mouse over a preset. Existing palette users keep that selection. Choose **Show regions** to use the overlay. Turning off the Shift action leaves regular edge snapping available.

### Edges

Each display has three equal sections along the top edge, three along the bottom and one on each side. Drag a window by its title bar until the pointer reaches a section. Release to apply the preview, or move away to cancel.

| Edge | Left third | Center third | Right third |
| --- | --- | --- | --- |
| Top | Left two-thirds | Maximize | Right two-thirds |
| Bottom | Full-height left third | Full-height center third | Full-height right third |

The left and right sides snap to their respective halves. For example, drop a window one quarter of the way across the bottom edge to put it in the left column. Drop it on the left side just above the bottom strip to fill the left half. Top and bottom sections take priority where they meet the sides, even if a section is disabled.

- Select a region in the diagram or under **Drag to**, then choose **Snap to**. Each region can use a preset, one of three Studio zones, or **Don’t snap**. The blue icons show where the window will land. Changes save immediately and apply to every display.
- **Edge depth** controls how close the pointer must get to that section of the screen edge, from 2 to 32 points. Each section starts at 6 points. Your window gap, the Dock, the menu bar and app minimum sizes affect placement.
- **Reset region** restores the selected action and depth. **Reset all** restores all eight. When upgrading from the local corner-based editor, custom actions transfer to the corresponding sections. Each horizontal edge’s depth carries over to all three sections. Old corner distances are ignored. Actions matching the former defaults follow the new defaults.
- The Shift overlay and floating palette take precedence over edges when active. Keyboard shortcuts, menu commands and modifier-based move and resize stay independent.

If macOS tiling or another window manager also reacts, try testing with just OpenTile enabled. A disabled OpenTile region cannot turn off macOS tiling on its own.

Restore history stays in memory for up to 100 windows until quit. Minimum window sizes, fullscreen apps and apps with limited Accessibility support may prevent exact placement.

## [Contribute](CONTRIBUTING.md)

For bugs include macOS version, app, display arrangement, and steps to reproduce. Please omit private window contents. Contributions that improve keyboard accessibility, localization and multi-display handling are welcome. Run the tests and try a snap and restore in Finder before submitting changes. For drag changes, run `scripts/test-drag-regions` from an Accessibility-authorized terminal. It uses a disposable window to check preview, release and undo.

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
