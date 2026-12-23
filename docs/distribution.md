# Distribution and privacy

OpenTile uses the macOS Accessibility API to read and set window geometry. [Apple’s App Sandbox guidance](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox) lists assistive Accessibility API use among incompatible activities. [Mac App Store rule 2.4.5](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility) requires sandboxing. This implementation uses direct Developer ID distribution. No App Store approval is claimed.

Window management works offline. OpenTile saves application identifiers, user-chosen workspace names, display numbers, proportions, rules and preferences in local user defaults. Undo history is in memory. The app does not collect analytics or save window titles or contents. The signed distribution includes Sparkle. Manual checks and optional automatic checks contact GitHub for the update feed and downloads. GitHub receives ordinary network request metadata. Automatic checks default to off. Source builds omit the updater.

## Release checks

Run `swift test` and `./build.sh` for local builds. For distribution, set OPENTILE_SIGN_IDENTITY to your Developer ID Application identity and NOTARY_PROFILE to your stored notarytool profile. Set VERSION and a monotonically increasing BUILD_NUMBER, then run `scripts/distribute`. Verify the stapled image before publishing. The signing key for app updates must match scripts/update-public-key.txt. Forks must use their own feed URL, bundle ID and signing keys.

After the DMG has been stapled, run `scripts/feed VERSION BUILD_NUMBER` with the actual version and build number. Upload the exact image and checksum to the release before publishing docs/appcast.xml. Keep the private key in Keychain. Do not commit signing credentials.

## Testing

Try snapping two resizable windows, linked resizing, undo, restoring several windows from one application, disconnecting a display, and using keyboard navigation with VoiceOver. Submit feedback through [GitHub issues](https://github.com/danieldominguez8/OpenTile/issues). Version updates can require renewed permission when the signing identity changes.
