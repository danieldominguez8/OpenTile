import Cocoa
import Layout

// A CLI process does not share the menu process's in-memory suppression set.
enum ComposerLaunch {
  static func covers(start: Date, launch: Date) -> Bool {
    let elapsed = launch.timeIntervalSince(start)
    return abs(elapsed) < 0.001
  }
}
extension Controller {
  func interruptComposition() {
    if prefs.object(forKey: "activeComposition") != nil {
      prefs.removeObject(forKey: "activeComposition")
      prefs.synchronize()
    }
    cancelArrangement()
  }
  func cancelArrangement() {
    arrangementID = UUID()
    arrangingApps = []
  }
  func launch(
    _ composition: Composition, on screen: NSScreen, openMissing: Bool,
    completion: @escaping (Int, Int) -> Void
  ) {
    cancelArrangement()
    guard composition.valid, AXIsProcessTrusted() else {
      completion(0, composition.apps.count)
      return
    }
    let id = arrangementID
    prefs.set(id.uuidString, forKey: "activeComposition")
    prefs.synchronize()
    arrangingApps = Set(composition.apps)
    let b = convert(screen.visibleFrame)
    let rects = Arrange.split(
      composition.apps.count, in: b, style: composition.style, zones: composition.zones)
    if openMissing {
      for bundle in composition.apps
      where bundle != Bundle.main.bundleIdentifier
        && NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty
      {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle),
          url.pathExtension == "app", Bundle(url: url)?.bundleIdentifier == bundle
        else { continue }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.openApplication(at: url, configuration: config) { launched, error in
          // Suppress only this successful launch, not a later relaunch of the same app.
          if error == nil, let launched, let started = launched.launchDate,
            launched.bundleIdentifier == bundle,
            prefs.string(forKey: "rule." + bundle) != nil || prefs.bool(forKey: "rememberAppSize")
          {
            prefs.set(started, forKey: "composerLaunch." + bundle)
            prefs.synchronize()
          }
        }
      }
    }
    func attempt(_ remaining: Int) {
      guard id == arrangementID, prefs.string(forKey: "activeComposition") == id.uuidString else {
        if id == arrangementID { arrangingApps = [] }
        completion(0, rects.count)
        return
      }
      guard AXIsProcessTrusted(), NSScreen.screens.contains(screen) else {
        cancelArrangement()
        completion(0, rects.count)
        return
      }
      let available = windows().filter { $0.0.ordinal == 0 }
      let plans = zip(composition.apps, rects).compactMap { bundle, r -> Placement? in
        guard let w = available.first(where: { $0.0.app == bundle })?.1 else { return nil }
        return Placement(w, screen, spaced(r, in: b, gap: gap))
      }
      if plans.count != rects.count && remaining > 0 {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { attempt(remaining - 1) }
      } else {
        arrangingApps = []
        if prefs.string(forKey: "activeComposition") == id.uuidString {
          prefs.removeObject(forKey: "activeComposition")
        }
        completion(place(plans), rects.count)
      }
    }
    attempt(openMissing ? 12 : 0)
  }
}

func compositions() -> [Composition] {
  guard let data = prefs.data(forKey: "compositions"),
    let result = try? JSONDecoder().decode([Composition].self, from: data)
  else { return [] }
  return result.filter(\.valid)
}
