import AppIntents
import AppKit
import Layout

struct CommandFailure: LocalizedError {
  let reason: String
  var errorDescription: String? { reason }
}

extension Controller {
  func execute(_ command: Command, completion: @escaping (Result<String, CommandFailure>) -> Void) {
    cancelDrag()
    interruptComposition()
    func fail(_ reason: String) { completion(.failure(CommandFailure(reason: tr(reason)))) }
    guard AXIsProcessTrusted() else {
      fail("Enable Accessibility for window control.")
      return
    }
    guard let display = pointerDisplay else {
      fail("No display found.")
      return
    }
    func finish(_ placed: Int, _ total: Int) {
      func report(_ count: Int) {
        let message = self.placementMessage(count, total)
        if count == total && total > 0 {
          completion(.success(message))
        } else {
          completion(.failure(CommandFailure(reason: message)))
        }
      }
      if let targets = self.commandTargets {
        // Read back after the asynchronous minimum-size correction, even if the
        // initial frame was stale. Missing targets still count against total.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
          report(targets.filter { $0.window.frame == $0.target }.count)
        }
      } else {
        report(placed)
      }
    }
    let active = column.isShown || panel?.isVisible == true ? captured : Window()
    switch command {
    case .compose(let name):
      guard let scene = compositions().first(where: { $0.name == name }) else {
        fail("Unknown layout.")
        return
      }
      launch(scene, on: display, openMissing: true, completion: finish)
    case .workspace(let name):
      guard let data = prefs.data(forKey: "workspaces"),
        let saved = try? JSONDecoder().decode([String: [Slot]].self, from: data),
        let slots = saved[name]
      else {
        fail("Unknown workspace.")
        return
      }
      finish(restoreWorkspace(slots), slots.count)
    case .tile(let tile):
      guard let w = active, let frame = w.frame, let s = screenFor(frame),
        let rect = target(tile, s, frame)
      else {
        fail("No eligible windows found.")
        return
      }
      finish(place([Placement(w, s, rect)]), 1)
    default:
      let targets = batch(command, active: active, destination: display)
      finish(place(targets), targets.count)
    }
  }
  func cli(_ args: [String]) {
    if args == ["--help"] || args == ["help"] {
      print(
        "opentile <layout> | rescue | fill | gather | rotate | teleport | split columns|rows|grid|main | workspace NAME | compose NAME"
      )
      print(Tile.allCases.filter { $0 != .restore }.map(\.slug).joined(separator: " "))
      exit(0)
    }
    guard let command = Command.parse(args), command != .tile(.restore) else {
      fputs("Unknown command. Use opentile --help.\n", stderr)
      exit(64)
    }
    execute(command) { result in
      switch result {
      case .success(let message):
        print(message)
        exit(0)
      case .failure(let error):
        fputs(error.reason + "\n", stderr)
        exit(1)
      }
    }
  }
}

struct OpenTileAction: AppIntent {
  static var title: LocalizedStringResource = "Arrange Windows with OpenTile"
  static var description = IntentDescription(
    "Use a layout such as left, right or bottom-third. For workspace or compose, supply the saved name separately."
  )
  @Parameter(title: "Command") var command: String
  @Parameter(title: "Name or split style") var argument: String?
  @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> {
    let parts = [command] + (argument.map { [$0] } ?? [])
    guard let action = Command.parse(parts), action != .tile(.restore) else {
      throw CommandFailure(reason: tr("Unknown command."))
    }
    let value: String = try await withCheckedThrowingContinuation { continuation in
      controller.execute(action) { result in
        continuation.resume(with: result.mapError { $0 as Error })
      }
    }
    return .result(value: value)
  }
}
