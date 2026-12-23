import Layout
import SwiftUI

func tr(_ key: String) -> String { NSLocalizedString(key, comment: "") }

struct Studio: View {
  @State var zones = savedZones()
  @State var index = 0
  @State var mode = 0
  @State var message = ""
  @AppStorage("cycling") var cycling = false
  @AppStorage("assist") var assist = false
  @State var rules = prefs.dictionaryRepresentation().compactMapValues { $0 as? String }.filter {
    $0.key.hasPrefix("rule.")
  }
  @State var assigned = prefs.string(forKey: "auto." + connectedDisplays()) ?? ""
  var names: [String] {
    guard let data = prefs.data(forKey: "workspaces"),
      let items = try? JSONDecoder().decode([String: [Slot]].self, from: data)
    else { return [] }
    return items.keys.sorted()
  }
  var body: some View {
    VStack(spacing: 12) {
      Picker("Tools", selection: $mode) {
        Text("Zones").tag(0)
        Text("Automation").tag(1)
        Text("History").tag(2)
      }.pickerStyle(.segmented).labelsHidden().frame(width: 360)
      switch mode {
      case 0: designer
      case 1: automation
      default: timeline
      }
    }
  }
  var designer: some View {
    VStack(spacing: 10) {
      Text("Select a zone and drag to draw it. Values are percentages.").foregroundStyle(.secondary)
      HStack(spacing: 18) {
        GeometryReader { proxy in
          let size = proxy.size
          ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 10).fill(Color.indigo.opacity(0.14))
            ForEach(0..<3, id: \.self) { i in
              let r = zones[i].frame(in: CGRect(origin: .zero, size: size))
              RoundedRectangle(cornerRadius: 7).fill(
                Color.accentColor.opacity(i == index ? 0.84 : 0.18)
              )
              .overlay(Text("\(i+1)").bold()).frame(
                width: max(1, r.width - 4), height: max(1, r.height - 4)
              ).position(x: r.midX, y: r.midY)
              .zIndex(i == index ? 1 : 0)
            }
          }.contentShape(Rectangle()).gesture(
            DragGesture(minimumDistance: 5).onChanged { g in
              func pct(_ d: CGFloat, _ b: CGFloat) -> Int {
                max(0, min(100, Int((100 * d / b).rounded())))
              }
              let a = pct(g.startLocation.x, size.width)
              let b = pct(g.startLocation.y, size.height)
              let c = pct(g.location.x, size.width)
              let d = pct(g.location.y, size.height)
              let z = Zone(min(a, c), min(b, d), abs(a - c), abs(b - d))
              if z.valid {
                zones[index] = z
                message = ""
              }
            })
        }.frame(width: 350, height: 202)
        VStack(alignment: .leading) {
          Picker("Zone", selection: $index) {
            ForEach(0..<3, id: \.self) { Text("\($0+1)").tag($0) }
          }.pickerStyle(.segmented)
          control("X", \.x, 0...(100 - zones[index].w))
          control("Y", \.y, 0...(100 - zones[index].h))
          control("Width", \.w, 10...(100 - zones[index].x))
          control("Height", \.h, 10...(100 - zones[index].y))
        }
      }
      HStack {
        Button("Reset") {
          zones = Zone.starter
          message = ""
        }
        Button("Three columns") {
          zones = [Zone(0, 0, 33, 100), Zone(33, 0, 34, 100), Zone(67, 0, 33, 100)]
          message = ""
        }
        Spacer()
        Text(message).foregroundStyle(.secondary)
        Button("Save zones") { save() }.buttonStyle(.borderedProminent)
        Button("Apply zone") {
          save()
          controller.performTile(Tile.allCases.count + 1 + Action.zone1.rawValue + index)
        }.disabled(controller.captured == nil)
      }
      Text("Assign each zone a key in Shortcuts. Overlapping zones are allowed.").font(.caption)
    }
  }
  func save() {
    prefs.set(try? JSONEncoder().encode(zones), forKey: "zones")
    message = tr("Saved")
  }
  func control(_ key: String, _ path: WritableKeyPath<Zone, Int>, _ range: ClosedRange<Int>)
    -> some View
  {
    Stepper(
      "\(tr(key))  \(zones[index][keyPath:path])%",
      value: Binding(
        get: { zones[index][keyPath: path] },
        set: {
          zones[index][keyPath: path] = $0
          message = ""
        }), in: range)
  }
  var automation: some View {
    Form {
      Toggle("Cycle sizes with repeated arrow shortcuts", isOn: $cycling)
      Toggle("Snap Assist for complementary layouts", isOn: $assist)
      Picker("Restore when these displays reconnect", selection: $assigned) {
        Text("Off").tag("")
        ForEach(names, id: \.self) { Text($0).tag($0) }
      }.onChange(of: assigned) { prefs.set($0, forKey: "auto." + connectedDisplays()) }
      Section("Position the first window at launch") {
        ForEach(apps, id: \.self) { id in
          let key = "rule." + id
          let name =
            NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.localizedName
            ?? id
          Picker(
            name,
            selection: Binding(
              get: { rules[key] ?? "" },
              set: { choice in
                rules[key] = choice
                prefs.set(choice.isEmpty ? nil : choice, forKey: key)
              })
          ) {
            Text("Off").tag("")
            ForEach(Tile.allCases.filter { $0 != .restore }, id: \.self) {
              Text(tr($0.rawValue)).tag($0.rawValue)
            }
          }
        }
      }
    }.formStyle(.grouped)
  }
  var apps: [String] {
    let running = NSWorkspace.shared.runningApplications.filter {
      $0.activationPolicy == .regular && $0.processIdentifier != getpid()
    }.compactMap { $0.bundleIdentifier }
    return Set(running + rules.keys.map { String($0.dropFirst(5)) }).sorted()
  }
  var timeline: some View {
    ScrollView {
      if controller.undoStack.isEmpty { Text("Arrange a window to start your history.") }
      ForEach(controller.undoStack.indices.reversed().map { $0 }, id: \.self) { i in
        let group = controller.undoStack[i]
        HStack {
          Canvas { ctx, size in
            let b = NSScreen.screens.reduce(CGRect.null) { $0.union(convert($1.frame)) }
            for (_, r) in group {
              let frame = CGRect(
                x: (r.minX - b.minX) * size.width / b.width,
                y: (r.minY - b.minY) * size.height / b.height,
                width: r.width * size.width / b.width, height: r.height * size.height / b.height)
              ctx.fill(
                Path(roundedRect: frame.insetBy(dx: 1, dy: 1), cornerRadius: 3),
                with: .color(.accentColor.opacity(0.75)))
            }
          }.frame(width: 112, height: 60).background(.quaternary).clipped()
          Text("\(controller.undoStack.count-i) · \(group.count) " + tr("windows changed"))
          Spacer()
          Button("Restore") {
            controller.restoreHistory(i)
            controller.panel?.close()
          }
        }.padding(6)
      }
    }
  }
}

struct Welcome: View {
  @AppStorage("lastAccessCheck") var allowed = false
  var body: some View {
    VStack(spacing: 16) {
      Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 88, height: 88)
      Text("Welcome to OpenTile").font(.largeTitle.bold())
      Text(
        "OpenTile needs Accessibility permission to move and resize windows. Window positions and saved layouts stay on this Mac."
      ).multilineTextAlignment(.center).frame(maxWidth: 430)
      if allowed {
        Label("Window control enabled", systemImage: "checkmark.circle.fill").foregroundStyle(
          .green)
      } else {
        Text(
          "In Privacy & Security, enable OpenTile under Accessibility or Device Control and Data Access."
        ).foregroundStyle(.secondary).multilineTextAlignment(.center)
        HStack {
          Button("Request access") { controller.authorize() }.buttonStyle(.borderedProminent)
          Button("Open System Settings") {
            NSWorkspace.shared.open(
              URL(
                string:
                  "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
          }
        }
      }
      Text("Focus a window and press Control–Option–Space to pick a layout.").font(.callout)
      Button("Done") {
        prefs.set(true, forKey: "welcomed")
        controller.panel?.close()
      }.keyboardShortcut(.defaultAction)
    }.padding(28).frame(width: 550, height: 440)
  }
}
