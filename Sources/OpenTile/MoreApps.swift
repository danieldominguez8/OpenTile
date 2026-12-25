import AppKit
import SwiftUI

struct MoreApp: Identifiable {
  let id: String
  let name: String
  let line: String
  let storeID: Int

  var url: URL { URL(string: "https://apps.apple.com/app/id\(storeID)")! }

  var icon: NSImage? {
    guard
      let path = Bundle.main.url(forResource: id, withExtension: "png", subdirectory: "MoreApps")
    else { return nil }
    return NSImage(contentsOf: path)
  }

  // The iPhone apps are offered only on Apple silicon, including translated processes.
  static func available(macOS: Int, appleSilicon: Bool) -> [MoreApp] {
    guard macOS >= 14 else { return [] }
    var apps = [
      MoreApp(
        id: "capture-plus", name: "Capture Plus", line: "Record your Mac's screen with sound",
        storeID: 6_827_365_293)
    ]
    if macOS >= 15 && appleSilicon {
      apps += [
        MoreApp(
          id: "ironstride", name: "Ironstride", line: "Lifting and running in one plan",
          storeID: 6_835_751_974),
        MoreApp(
          id: "crosscut", name: "Crosscut", line: "Record with both cameras at once",
          storeID: 6_838_386_170),
      ]
    }
    return apps
  }

  static let current: [MoreApp] = {
    #if arch(arm64)
      let appleSilicon = true
    #else
      var translated: Int32 = 0
      var size = MemoryLayout.size(ofValue: translated)
      let appleSilicon =
        sysctlbyname("sysctl.proc_translated", &translated, &size, nil, 0) == 0 && translated == 1
    #endif
    return available(
      macOS: ProcessInfo.processInfo.operatingSystemVersion.majorVersion, appleSilicon: appleSilicon
    )
  }()
}

struct MoreAppsSection: View {
  static let discordURL = URL(string: "https://discord.gg/6Vgu3mZYU6")!
  let apps: [MoreApp]

  var body: some View {
    Section("More apps by the developer") {
      ForEach(apps) { app in
        DeveloperLink(
          id: app.id, icon: app.icon, name: app.name,
          line: NSLocalizedString(app.line, comment: ""), url: app.url
        )
      }
      DeveloperLink(
        id: "discord", icon: nil, name: NSLocalizedString("Developer's Discord", comment: ""),
        line: NSLocalizedString("Suggestions and help", comment: ""), url: Self.discordURL)
    }
  }
}

private struct DeveloperLink: View {
  let id: String
  let icon: NSImage?
  let name: String
  let line: String
  let url: URL

  var body: some View {
    Link(destination: url) {
      HStack(spacing: 12) {
        Group {
          if id == "discord" {
            Image(systemName: "bubble.left.and.bubble.right.fill").font(.title2)
              .foregroundStyle(Color.accentColor).frame(width: 40, height: 40)
              .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
          } else if let icon {
            Image(nsImage: icon).resizable().clipShape(RoundedRectangle(cornerRadius: 9))
          } else {
            Image(systemName: "app").font(.title)
          }
        }.frame(width: 40, height: 40).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text(name).font(.body.weight(.medium))
          Text(line).font(.callout).foregroundStyle(.secondary)
        }.multilineTextAlignment(.leading).lineLimit(nil).fixedSize(
          horizontal: false, vertical: true)
        Spacer(minLength: 0)
        Image(systemName: "arrow.up.right").foregroundStyle(Color.accentColor).accessibilityHidden(
          true)
      }.frame(minHeight: 44).padding(.vertical, 2).contentShape(Rectangle())
    }.buttonStyle(.plain)
      .accessibilityLabel(Text(verbatim: "\(name). \(line)"))
      .accessibilityIdentifier("settings.moreApps.\(id)")
  }
}
