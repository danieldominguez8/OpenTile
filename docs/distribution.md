# Distribution and privacy

OpenTile uses the macOS Accessibility API to read and set window geometry. [Apple’s App Sandbox guidance](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox) lists assistive Accessibility API use among incompatible activities. [Mac App Store rule 2.4.5](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility) requires sandboxing. This implementation uses direct Developer ID distribution. No App Store approval is claimed.

Window management works offline. OpenTile saves application identifiers, user-chosen workspace names, display numbers, proportions, rules and preferences in local user defaults. Optional size memory stores width and height by app identifier. Forget saved sizes clears those dimensions. Neighbor alignment uses on-screen geometry, and optional close recovery observes recently arranged windows for move and close events. Undo history is in memory. The app does not collect analytics or save window titles or contents. The signed distribution includes Sparkle. Manual checks and optional automatic checks contact GitHub for the update feed and downloads. GitHub receives ordinary network request metadata. Automatic checks default to off. Source builds omit the updater.

The optional mouse controls intercept only modified left-button drags and clicks in the active window. OpenTile does not store pointer or key history. Compositions, menu preferences and application IDs stay local. The other app names, descriptions and icons in Settings ship with OpenTile. Opening Settings does not fetch a catalog. Selecting an app opens an untracked App Store link handled by macOS. The last row opens a Discord invitation for the OpenTile channel. Apple and Discord handle visits under their own privacy policies.

## Release checks

Before distribution, verify each App Store link and the permanent Discord invite, and review age ratings and content disclosures for external chat access. Run `swift test` and `./build.sh` for local builds. Run `scripts/test-more-apps` from an Accessibility-authorized terminal to verify packaged icons, row order and external links in an isolated test app. It intercepts link activation before opening any website. For distribution, set OPENTILE_SIGN_IDENTITY to your Developer ID Application identity and NOTARY_PROFILE to your stored notarytool profile. Set VERSION and a monotonically increasing BUILD_NUMBER, then run `scripts/distribute`. Verify the stapled image before publishing. The signing key for app updates must match scripts/update-public-key.txt. Forks must use their own feed URL, bundle ID and signing keys.

After the DMG has been stapled, run `scripts/feed VERSION BUILD_NUMBER` with the actual version and build number. Upload the exact image and checksum to the release before publishing docs/appcast.xml. Keep the private key in Keychain. Do not commit signing credentials.

## Testing

Try snapping two resizable windows, linked resizing, undo, restoring several windows from one application, disconnecting a display, and using keyboard navigation with VoiceOver. Submit feedback through [GitHub issues](https://github.com/danieldominguez8/OpenTile/issues). Version updates can require renewed permission when the signing identity changes.
