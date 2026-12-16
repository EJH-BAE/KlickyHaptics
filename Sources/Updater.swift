import AppKit
import UserNotifications

@MainActor final class Updater: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
  static let shared = Updater()
  private let center = UNUserNotificationCenter.current()
  private let defaults = UserDefaults.standard
  private let installed = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
  private var timer: Timer?
  private var pendingManualCheck = false
  @Published private(set) var available: Update?
  @Published private(set) var busy = false
  @Published var automatic =
    UserDefaults.standard.object(forKey: "automaticUpdates") as? Bool ?? true
  {
    didSet {
      defaults.set(automatic, forKey: "automaticUpdates")
      if automatic {
        check(manual: false)
      } else {
        center.removeDeliveredNotifications(withIdentifiers: ["update"])
      }
    }
  }

  var title: String {
    if busy { return "업데이트 처리 중…" }
    return available.map { "v\($0.version) 업데이트…" } ?? "업데이트 확인…"
  }

  func start() {
    center.delegate = self
    if automatic { check(manual: false) }
    timer = Timer.scheduledTimer(withTimeInterval: 12 * 3600, repeats: true) { [weak self] _ in
      Task { @MainActor in
        if let self, self.automatic { self.check(manual: false) }
      }
    }
    timer?.tolerance = 300
  }

  func check(manual: Bool = true) {
    guard !busy else {
      if manual { pendingManualCheck = true }
      return
    }
    busy = true
    Task {
      defer {
        busy = false
        if pendingManualCheck {
          pendingManualCheck = false
          check()
        }
      }
      do {
        available = try await Update.latest(installed: installed)
        guard let update = available else {
          center.removeDeliveredNotifications(withIdentifiers: ["update"])
          if manual { alert("최신 버전입니다", "KlickyHaptics v" + installed) }
          return
        }
        if manual {
          guard
            alert(
              "KlickyHaptics v\(update.version)",
              "GitHub에서 다운로드하고 서명을 확인한 뒤 현재 앱을 교체하고 다시 엽니다. 설정은 유지됩니다.",
              action: "다운로드 및 설치")
          else { return }
          try await install(update)
        } else if automatic {
          try await notify(update)
        }
      } catch {
        if manual {
          alert("업데이트 실패", error.localizedDescription)
        } else {
          NSLog("Update check failed: %@", error.localizedDescription)
        }
      }
    }
  }

  private func notify(_ update: Update) async throws {
    guard defaults.string(forKey: "notifiedVersion") != update.version else { return }
    guard try await center.requestAuthorization(options: [.alert]), automatic else { return }
    let content = UNMutableNotificationContent()
    content.title = "KlickyHaptics v\(update.version)"
    content.body = "새 버전이 있습니다. 눌러서 업데이트를 확인하세요."
    try await center.add(
      UNNotificationRequest(identifier: "update", content: content, trigger: nil))
    defaults.set(update.version, forKey: "notifiedVersion")
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions { [.banner, .list] }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
  ) async {
    if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
      await MainActor.run { self.check() }
    }
  }

  @discardableResult private func alert(_ title: String, _ message: String, action: String? = nil)
    -> Bool
  {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = message
    alert.addButton(withTitle: action ?? "확인")
    if action != nil { alert.addButton(withTitle: "나중에") }
    NSApp.activate(ignoringOtherApps: true)
    return alert.runModal() == .alertFirstButtonReturn
  }

  private func install(_ update: Update) async throws {
    let app = Bundle.main.bundleURL
    let staged = try await update.stage(replacing: app)
    let folder = staged.deletingLastPathComponent()
    do { try Update.swap(app, staged) } catch {
      Update.clean(folder)
      throw error
    }
    let config = NSWorkspace.OpenConfiguration()
    config.createsNewApplicationInstance = true
    do {
      _ = try await NSWorkspace.shared.openApplication(at: app, configuration: config)
    } catch {
      // Preserve the old bundle if macOS refuses both launch and rollback.
      do { try Update.swap(app, staged) } catch { throw UpdateFailure.restore }
      Update.clean(folder)
      throw error
    }
    Update.clean(folder)
    NSApp.terminate(nil)
  }
}
