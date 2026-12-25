import AppKit
import XCTest

@testable import OpenTile

final class MoreAppsTests: XCTestCase {
  func testExactMacDestinations() {
    let apps = MoreApp.available(macOS: 15, appleSilicon: true)
    XCTAssertEqual(apps.map(\.id), ["capture-plus", "ironstride", "crosscut"])
    XCTAssertEqual(apps.map(\.name), ["Capture Plus", "Ironstride", "Crosscut"])
    XCTAssertEqual(
      apps.map(\.url.absoluteString),
      [
        "https://apps.apple.com/app/id6827365293",
        "https://apps.apple.com/app/id6835751974",
        "https://apps.apple.com/app/id6838386170",
      ])
    // No Mac storefront, including USA, can install Roadmeter.
    XCTAssertFalse(apps.contains { $0.id == "roadmeter" })
  }

  func testMinimumMacOSAndProcessor() {
    for hardware in [false, true] {
      XCTAssertTrue(MoreApp.available(macOS: 13, appleSilicon: hardware).isEmpty)
      XCTAssertEqual(
        MoreApp.available(macOS: 14, appleSilicon: hardware).map(\.id), ["capture-plus"])
    }
    XCTAssertEqual(MoreApp.available(macOS: 27, appleSilicon: false).map(\.id), ["capture-plus"])
    XCTAssertEqual(MoreApp.available(macOS: 27, appleSilicon: true).count, 3)
  }

  func testDiscordDestination() {
    XCTAssertEqual(MoreAppsSection.discordURL.absoluteString, "https://discord.gg/6Vgu3mZYU6")
  }

  func testIconsAndSpanishCopy() throws {
    let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
    let spanish = try XCTUnwrap(
      NSDictionary(contentsOf: resources.appendingPathComponent("es.lproj/Localizable.strings")))
    XCTAssertEqual(spanish["More apps by the developer"] as? String, "Más apps del desarrollador")
    XCTAssertEqual(spanish["Developer's Discord"] as? String, "Discord del desarrollador")
    XCTAssertEqual(spanish["Suggestions and help"] as? String, "Sugerencias y ayuda")
    for item in MoreApp.available(macOS: 15, appleSilicon: true) {
      let path = resources.appendingPathComponent("MoreApps/\(item.id).png")
      let rep = try XCTUnwrap(NSBitmapImageRep(data: try Data(contentsOf: path)))
      XCTAssertEqual(rep.pixelsWide, 150)
      XCTAssertEqual(rep.pixelsHigh, 150)
      XCTAssertNotNil(spanish[item.line])
    }
  }
}
