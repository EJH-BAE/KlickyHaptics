import SwiftUI

final class Feedback: ObservableObject {
  @Published var message = ""
  @Published var global = false
  @Published var tuningOpen = false
  @Published var collection: Switch.Collection = .classic
  @Published var settings = Preferences() {
    didSet {
      guard oldValue != settings else { return }
      if oldValue.enabled != settings.enabled || oldValue.adaptive != settings.adaptive {
        keys = Keys()
        updateSensor()
      }
      do { try settings.save() } catch { message = "설정 저장 실패 · " + error.localizedDescription }
    }
  }
  @Published var measured: Double?
  @Published var sensorError = ""
  private let sensor = Sensor()

  private func updateSensor() {
    measured = nil
    sensorError = ""
    guard settings.enabled && settings.adaptive else {
      sensor.stop()
      return
    }
    do { try sensor.start() } catch { sensorError = "가속도계 연결 실패 · 고정 세기로 동작합니다. (\(error))" }
  }
  private var motor: Motor?
  private var keys = Keys()
  private var tap: CFMachPort?
  private var monitor: Any?

  init() {
    do { settings = try Preferences.load() } catch {
      message = "설정 복원 실패 · " + error.localizedDescription
    }
    updateSensor()
    if settings.background { setGlobal(true) }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(reconnect(_:)),
      name: NSWorkspace.didActivateApplicationNotification,
      object: nil)
    monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
      self?.handle(event.keyCode, up: event.type == .keyUp, repeated: event.isARepeat)
      if event.modifierFlags.contains(.command)
        || [48, 53, 123, 124, 125, 126].contains(event.keyCode)
      {
        return event
      }
      return nil
    }
  }

  func handle(_ code: UInt16, up: Bool, repeated: Bool) {
    guard settings.enabled, keys.accept(code, up: up, repeated: repeated) else { return }
    play(code, up: up, preview: false)
  }

  private func play(_ code: UInt16, up: Bool, preview: Bool) {
    guard settings.enabled, !up || settings.release else { return }
    let now = ProcessInfo.processInfo.systemUptime
    let useSensor = settings.adaptive && !up && !preview
    let reading =
      useSensor ? sensor.impact.strength(at: now, sensitivity: settings.sensitivity) : nil
    if useSensor { measured = reading }
    let force = reading ?? 0.5
    let amplitude = settings.outputLevel(key: code, up: up, force: force)
    do {
      if motor == nil { motor = try Motor() }
      let tones = settings.profile.tones(
        key: code, up: up, color: settings.color, force: force, attack: settings.tuning.attack)
      try motor?.strike(tones, level: amplitude)
      sensor.impact.maskMotor(at: ProcessInfo.processInfo.systemUptime)
    } catch {
      motor = nil
      settings.enabled = false
      message = error.localizedDescription
    }
  }

  private var pendingRelease: DispatchWorkItem?

  func select(_ profile: Switch) {
    settings.profile = profile
    preview()
  }

  func preview(space: Bool = false) {
    pendingRelease?.cancel()
    let code: UInt16 = space ? 49 : .max
    play(code, up: false, preview: true)
    let release = DispatchWorkItem { [weak self] in
      self?.play(code, up: true, preview: true)
    }
    pendingRelease = release
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.09, execute: release)
  }

  func chooseBackground(_ active: Bool) {
    settings.background = active
    setGlobal(active, request: active)
  }

  @objc func reconnect(_ notification: Notification) {
    if settings.background && !global && CGPreflightListenEventAccess() { setGlobal(true) }
  }

  private func setGlobal(_ active: Bool, request: Bool = false) {
    if let tap { CFMachPortInvalidate(tap) }
    tap = nil
    global = false
    keys = Keys()
    message = ""
    guard active else { return }
    guard CGPreflightListenEventAccess() || (request && CGRequestListenEventAccess()) else {
      message = "시스템 설정 → 개인정보 보호 및 보안 → 입력 모니터링에서 허용 후 다시 켜세요."
      return
    }
    let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
    let port = CGEvent.tapCreate(
      tap: .cgSessionEventTap, place: .tailAppendEventTap,
      options: .listenOnly, eventsOfInterest: mask,
      callback: { _, type, event, context in
        guard let context else { return nil }
        let feedback = Unmanaged<Feedback>.fromOpaque(context).takeUnretainedValue()
        if type == .tapDisabledByTimeout, let tap = feedback.tap {
          feedback.keys = Keys()
          CGEvent.tapEnable(tap: tap, enable: true)
        } else if type == .tapDisabledByUserInput {
          feedback.setGlobal(false)
          feedback.message = "입력 감지가 중단됐어요. 다시 켜세요."
        } else if !NSApp.isActive {
          feedback.handle(
            UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode)),
            up: type == .keyUp, repeated: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
        }
        return Unmanaged.passUnretained(event)
      }, userInfo: Unmanaged.passUnretained(self).toOpaque())
    guard let port, let source = CFMachPortCreateRunLoopSource(nil, port, 0) else {
      message = "입력 모니터링 권한을 확인하고 앱을 다시 열어 주세요."
      return
    }
    tap = port
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    global = true
  }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
  func applicationWillFinishLaunching(_ notification: Notification) {
    Updater.shared.start()
    if let icon = Bundle.main.url(forResource: "KlickyHaptics", withExtension: "icns") {
      NSApp.applicationIconImage = NSImage(contentsOf: icon)
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(windowClosing),
      name: NSWindow.willCloseNotification, object: nil)
  }

  @objc private func windowClosing(_ notification: Notification) {
    guard let window = notification.object as? NSWindow, window.canBecomeMain,
      !(window is NSPanel)
    else { return }
    NSApp.setActivationPolicy(.accessory)
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main struct KlickyHaptics: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
  @Environment(\.openWindow) private var openWindow
  @StateObject private var feedback = Feedback()
  @ObservedObject private var updater = Updater.shared
  var body: some Scene {
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    Window("KlickyHaptics " + version, id: "main") {
      Panel(feedback: feedback, updater: updater)
        .onAppear { NSApp.setActivationPolicy(.regular) }
        .onReceive(
          NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { notification in
          feedback.reconnect(notification)
        }
    }.windowResizability(.contentSize)
    MenuBarExtra {
      Text(feedback.global && feedback.settings.enabled ? "백그라운드 작동 중" : "백그라운드 꺼짐")
      Toggle("진동", isOn: $feedback.settings.enabled)
      Text("현재 축 · " + feedback.settings.profile.rawValue)
      ForEach(Switch.Collection.allCases, id: \.self) { group in
        Menu(group.rawValue) {
          ForEach(group.profiles, id: \.self) { item in
            Button {
              feedback.select(item)
            } label: {
              if item == feedback.settings.profile {
                Label(item.rawValue, systemImage: "checkmark")
              } else {
                Text(item.rawValue)
              }
            }
          }
        }
      }
      Divider()
      Button(updater.title) { updater.check() }.disabled(updater.busy)
      Toggle("자동 업데이트 확인 및 알림", isOn: $updater.automatic)
      Divider()
      Button("설정 열기…") {
        NSApp.setActivationPolicy(.regular)
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
      }
      Button("KlickyHaptics 종료") { NSApp.terminate(nil) }.keyboardShortcut("q")
    } label: {
      if feedback.settings.enabled {
        Image(nsImage: Self.menuIcon).renderingMode(.original).accessibilityLabel("KlickyHaptics")
      } else {
        Image(systemName: "pause.circle").accessibilityLabel("KlickyHaptics")
      }
    }
  }

  private static let menuIcon: NSImage = {
    let image = NSApp.applicationIconImage.copy() as! NSImage
    image.size = NSSize(width: 19, height: 19)
    return image
  }()
}

extension Switch {
  fileprivate var appearance: (color: Color, caption: String) {
    switch self {
    case .red: return (.red, "걸림 없이 사뿐한 톡")
    case .brown: return (.brown, "살짝 걸린 뒤 도각")
    case .blue: return (.blue, "선명하게 딸깍")
    case .black: return (.primary, "낮고 묵직한 탁")
    case .silver: return (.gray, "짧고 빠른 틱")
    case .green: return (.green, "무게감 있는 철컥")
    case .light: return (.orange, "가벼운 걸림")
    case .heavy: return (.brown, "깊고 뚜렷한 걸림")
    case .purple: return (.purple, "초반에 튀는 팝")
    case .clear: return (.gray, "끝이 단단한 턱")
    case .amber: return (.yellow, "부드러운 두 박자")
    case .grey: return (.indigo, "낮게 걸리는 둑")
    case .white: return (.cyan, "얇은 이중 클릭")
    case .sharp: return (.pink, "유리처럼 맑은 칙")
    case .dry: return (.orange, "짧게 끊기는 딱")
    case .pebble: return (.teal, "구르는 도도각")
    case .deep: return (.purple, "두툼한 울림")
    case .pop: return (.mint, "탄력 있게 팡")
    case .silentRed: return (.red, "작고 매끈한 톡")
    case .silentBrown: return (.brown, "옅은 걸림과 톡")
    case .silentBlack: return (.primary, "둔탁하고 짧은 툭")
    case .cream: return (.orange, "폭신한 도각")
    case .bubble: return (.teal, "몽글한 보글보글")
    case .soft: return (.indigo, "조용한 사각사각")
    }
  }
}

struct Panel: View {
  @ObservedObject var feedback: Feedback
  @ObservedObject var updater: Updater
  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 36, height: 36)
        Text("KlickyHaptics").font(.title.bold())
        Text(feedback.settings.profile.rawValue).foregroundStyle(.secondary)
        Spacer()
        Toggle("진동", isOn: $feedback.settings.enabled).toggleStyle(.switch)
          .onChange(of: feedback.settings.enabled) {
            if feedback.settings.enabled { feedback.message = "" }
          }
      }
      Picker("축 모음", selection: $feedback.collection) {
        ForEach(Switch.Collection.allCases, id: \.self) { group in
          Text(group.rawValue).tag(group)
        }
      }.pickerStyle(.segmented).labelsHidden()
        .onChange(of: feedback.settings.profile, initial: true) {
          feedback.collection = feedback.settings.profile.collection
        }
      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10
      ) {
        ForEach(feedback.collection.profiles, id: \.self) {
          item in
          let selected = feedback.settings.profile == item
          let (color, caption) = item.appearance
          Button {
            feedback.select(item)
          } label: {
            VStack(spacing: 8) {
              ZStack {
                RoundedRectangle(cornerRadius: 6).fill(color.opacity(0.20)).frame(
                  width: 34, height: 30)
                RoundedRectangle(cornerRadius: 4).fill(color).frame(width: 22, height: 22)
                Image(systemName: "plus").font(.system(size: 14, weight: .heavy))
                  .foregroundStyle(.black.opacity(0.58))
              }
              Text(item.rawValue).bold()
              Text(caption)
                .font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity).padding(.vertical, 12)
              .background(
                color.opacity(selected ? 0.17 : 0.05), in: RoundedRectangle(cornerRadius: 15)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 15).stroke(color.opacity(selected ? 0.9 : 0.15)))
          }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        }
      }
      Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 12) {
        GridRow {
          Text("음색")
          Slider(value: $feedback.settings.color, in: 0...1).accessibilityLabel("음색")
          Text(
            feedback.settings.color < 0.4 ? "포근하게" : feedback.settings.color > 0.6 ? "선명하게" : "균형"
          )
          .foregroundStyle(.secondary)
        }
        GridRow {
          Text("세기")
          Slider(value: $feedback.settings.level, in: Preferences.levelRange).accessibilityLabel(
            "세기")
          Text(feedback.settings.level, format: .percent.precision(.fractionLength(0)))
            .monospacedDigit()
        }
        if feedback.settings.adaptive {
          GridRow {
            Text("감도")
            Slider(value: $feedback.settings.sensitivity, in: 0.25...3).accessibilityLabel("감도")
            Text(feedback.settings.sensitivity, format: .percent.precision(.fractionLength(0)))
              .monospacedDigit()
          }
        }
      }
      HStack {
        Toggle("타건 강도 반영", isOn: $feedback.settings.adaptive)
        Spacer()
        Toggle("키를 뗄 때도 진동", isOn: $feedback.settings.release)
      }
      if feedback.settings.adaptive && feedback.settings.enabled {
        if feedback.sensorError.isEmpty {
          HStack {
            Text("최근 타격")
            ProgressView(value: feedback.measured ?? 0)
            Text(
              feedback.measured.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "—"
            ).monospacedDigit().frame(
              width: 48)
          }.font(.caption).foregroundStyle(.secondary)
        } else {
          Text(feedback.sensorError).font(.caption)
        }
      }
      HStack {
        Toggle(
          "백그라운드에서 사용",
          isOn: Binding(get: { feedback.settings.background }, set: feedback.chooseBackground))
        Spacer()
        Button("축별 세부 조절…") { feedback.tuningOpen = true }
          .popover(isPresented: $feedback.tuningOpen) { TuningPanel(feedback: feedback) }
      }
      HStack {
        Toggle("자동 업데이트 확인 및 알림", isOn: $updater.automatic)
        Spacer()
        Button(updater.title) { updater.check() }.disabled(updater.busy)
      }
      Text(
        feedback.message.isEmpty
          ? (feedback.global ? "창을 닫아도 메뉴 막대에서 계속 실행됩니다." : "축을 클릭하거나 이 창에서 키를 눌러 보세요.")
          : feedback.message
      )
      .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }.padding(24).frame(width: 480)
  }
}

struct TuningPanel: View {
  @ObservedObject var feedback: Feedback

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(feedback.settings.profile.rawValue + " 세부 조절").font(.headline)
        Spacer()
        Button("초기화") { feedback.settings.tuning = Tuning() }
      }
      control("첫 타격 선명도", $feedback.settings.tuning.attack, 0...1)
      control("스페이스바 세기", $feedback.settings.tuning.space, 0...1.5, space: true)
      Toggle("키를 뗄 때도 진동", isOn: $feedback.settings.release)
      control("복귀음 세기", $feedback.settings.tuning.returnGain, 0...3)
        .disabled(!feedback.settings.release)
      HStack {
        Button("일반 키 테스트") { feedback.preview() }
        Button("스페이스바 테스트") { feedback.preview(space: true) }
        Spacer()
        Button("완료") { feedback.tuningOpen = false }
      }
    }.padding(18).frame(width: 360)
  }

  private func control(
    _ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>,
    space: Bool = false
  ) -> some View {
    VStack(spacing: 4) {
      HStack {
        Text(title)
        Spacer()
        Text(value.wrappedValue, format: .percent.precision(.fractionLength(0))).monospacedDigit()
      }
      Slider(value: value, in: range, step: 0.01) { editing in
        if !editing { feedback.preview(space: space) }
      }.accessibilityLabel(title)
    }
  }
}
