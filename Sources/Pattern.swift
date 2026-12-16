struct Tone: Equatable {
  let hz, ms, delay, weight: Double
}

enum Switch: String, CaseIterable, Codable {
  case red = "적축"
  case brown = "갈축"
  case blue = "청축"
  case black = "흑축"
  case silver = "은축"
  case green = "녹축"
  case light = "연갈축"
  case heavy = "진갈축"
  case purple = "자축"
  case clear = "백축"
  case amber = "황축"
  case grey = "회축"
  case white = "경쾌한 클릭"
  case sharp = "고음 클릭"
  case dry = "건식 클릭"
  case pebble = "조약돌"
  case deep = "저음 공명"
  case pop = "팝"
  case silentRed = "저소음 적축"
  case silentBrown = "저소음 갈축"
  case silentBlack = "저소음 흑축"
  case cream = "크리미"
  case bubble = "무접점"
  case soft = "사각"

  init(from decoder: Decoder) throws {
    let name = try decoder.singleValueContainer().decode(String.self)
    if let profile = Self(rawValue: name) {
      self = profile
    } else if name.contains("무접점") {
      self = .bubble
    } else if name.contains("클릭") || name.contains("청축") {
      self = .blue
    } else if name.contains("적축") {
      self = .red
    } else {
      self = .brown
    }
  }

  enum Collection: String, CaseIterable {
    case classic = "기본"
    case touch = "넌클릭"
    case accent = "클릭 · 공명"
    case quiet = "저소음"
    var profiles: [Switch] {
      Switch.allCases.filter { $0.collection == self }
    }
  }

  var collection: Collection {
    switch self {
    case .red, .brown, .blue, .black, .silver, .green: return .classic
    case .light, .heavy, .purple, .clear, .amber, .grey: return .touch
    case .white, .sharp, .dry, .pebble, .deep, .pop: return .accent
    case .silentRed, .silentBrown, .silentBlack, .cream, .bubble, .soft: return .quiet
    }
  }

  private enum Texture {
    case linear, click, rounded, cushioned, pop, tactile, quiet
  }

  // One-cycle pulses, tuned for the trackpad. Frequencies are synthesis parameters
  // in Hz, not measured switch frequencies. Gap is the delay to bottom-out in ms.
  private var voice:
    (texture: Texture, body: Double, click: Double, edge: Double, gap: Double, gain: Double)
  {
    switch self {
    case .red: return (.linear, 450, 825, 0.21, 0, 0.73)
    case .brown: return (.tactile, 525, 740, 0.26, 2.75, 0.9)
    case .blue: return (.click, 600, 1390, 0.69, 3.85, 0.98)
    case .black: return (.linear, 292, 550, 0.17, 0, 1)
    case .silver: return (.linear, 850, 1320, 0.53, 0, 0.77)
    case .green: return (.click, 425, 935, 0.54, 3.12, 1)
    case .light: return (.tactile, 610, 855, 0.19, 1.45, 0.7)
    case .heavy: return (.tactile, 360, 795, 0.46, 2.6, 1)
    case .purple: return (.tactile, 620, 1160, 0.59, 1.94, 0.95)
    case .clear: return (.tactile, 495, 650, 0.43, 3.55, 0.97)
    case .amber: return (.rounded, 430, 870, 0.24, 1.16, 0.89)
    case .grey: return (.tactile, 310, 505, 0.38, 1.66, 0.94)
    case .white: return (.click, 760, 1410, 0.63, 2.22, 0.79)
    case .sharp: return (.click, 880, 1530, 0.76, 3.62, 0.89)
    case .dry: return (.click, 650, 1040, 0.55, 1.68, 0.94)
    case .pebble: return (.rounded, 675, 1020, 0.4, 0.6, 0.91)
    case .deep: return (.rounded, 395, 620, 0.29, 0.91, 1)
    case .pop: return (.pop, 725, 1210, 0.46, 0.48, 0.93)
    case .silentRed: return (.linear, 475, 695, 0.16, 0, 0.33)
    case .silentBrown: return (.tactile, 455, 670, 0.23, 2.28, 0.43)
    case .silentBlack: return (.linear, 320, 490, 0.22, 0, 0.47)
    case .cream: return (.cushioned, 425, 790, 0.25, 0.46, 0.64)
    case .bubble: return (.rounded, 480, 705, 0.2, 1.45, 0.63)
    case .soft: return (.quiet, 625, 1150, 0.38, 0.2, 0.4)
    }
  }

  // A larger key gets a deeper or more pronounced bottom-out.
  func switchForKey(_ key: UInt16) -> Switch {
    guard key == 49 else { return self }
    switch self {
    case .cream: return .deep
    case .pop: return .purple
    default: return self
    }
  }

  func gain(up: Bool, force: Double, key: UInt16 = 0) -> Double {
    let sound = switchForKey(key).voice
    if up {
      switch sound.texture {
      case .tactile: return sound.gain * 0.17
      case .click: return sound.gain * 0.15
      case .linear, .cushioned, .quiet: return sound.gain * 0.07
      case .pop, .rounded: return sound.gain * 0.11
      }
    }
    let pressure = min(1, max(0, force))
    return sound.gain * (0.50 + 0.42 * pressure * (2 - pressure))
  }

  private static func keyScale(_ key: UInt16) -> Double {
    // Physical macOS key positions keep the same timbre across input languages.
    switch key {
    case 49: return 0.83
    case 36, 76: return 0.90
    case 48, 51, 117: return 0.95
    case 18...29, 50: return 1.05
    case 12...17, 30...35, 42: return 1.025
    case 6...9, 11, 43...47: return 0.975
    default: return 1
    }
  }

  func tones(key: UInt16, up: Bool, color: Double = 0.5, force: Double = 0.5, attack: Double = 0.5)
    -> [Tone]
  {
    let sound = switchForKey(key).voice
    let scale = Self.keyScale(key)
    let brightness = min(1, max(0, color)) - 0.5
    let impact = min(1, max(0, force)) - 0.5
    // The keycap changes the bottom-out pitch more than the switch click.
    let body = sound.body * scale * (1 + brightness * 0.13)
    let click = sound.click * (1 + (scale - 1) * 0.4) * (1 + brightness * 0.19)
    // Shift weight between the initial impact and the lower bottom-out tone.
    let natural = sound.edge + brightness * 0.20 + impact * 0.08
    let bias = up ? 0 : (min(1, max(0, attack)) - 0.5) * 1.4
    let edge = natural + bias * (bias > 0 ? 1 - natural : natural)
    let base = 1 - edge
    let gap = sound.gap

    func pulse(_ hz: Double, _ delay: Double, _ weight: Double) -> Tone {
      Tone(hz: hz, ms: 1000 / hz, delay: delay, weight: weight)
    }

    if up {
      switch sound.texture {
      case .tactile, .click:
        return [pulse(click * 1.08, 0, edge), pulse(body * 1.45, 0.48, base)]
      case .linear, .quiet, .cushioned:
        return [pulse(body * 1.22, 0, base), pulse(click, 0.09, edge)]
      case .pop, .rounded:
        return [pulse(click, 0, edge), pulse(body * 1.25, 0.27, base)]
      }
    }

    switch sound.texture {
    case .linear:
      // A single impact, with both components starting together.
      return [pulse(click, 0, edge), pulse(body, 0, base)]
    case .click:
      return [
        pulse(click, 0, edge * 0.84), pulse(click * 1.27, 0.10, edge * 0.16),
        pulse(body, gap, base * 0.83), pulse(body * 1.57, gap, base * 0.17),
      ]
    case .rounded:
      // A low, delayed rebound gives the two impacts distinct pitches.
      let rebound = self == .bubble ? 0.4 : 0.29
      return [
        pulse(click, 0, edge), pulse(body, gap, base * (1 - rebound)),
        pulse(body * 0.90, gap + 0.55 + gap * 0.6, base * rebound),
      ]
    case .cushioned:
      return [
        pulse(click, 0, edge), pulse(body, gap, base * 0.85),
        pulse(body * 1.24, gap + 0.28, base * 0.15),
      ]
    case .pop:
      return [
        pulse(click, 0, edge), pulse(body, gap, base * 0.73),
        pulse(body * 1.67, gap + 0.15, base * 0.27),
      ]
    case .tactile:
      return [
        pulse(click, 0, edge), pulse(body, gap, base * 0.88),
        pulse(body * 1.35, gap + 0.23, base * 0.12),
      ]
    case .quiet:
      return [pulse(click, 0, edge), pulse(body, gap, base)]
    }
  }
}

// A short window of acceleration differences suppresses gravity and slow movement.
struct Impact {
  private var previous: SIMD3<Double>?
  private var last = -Double.infinity
  private var ignoreUntil = -Double.infinity
  private var peaks: [(time: Double, energy: Double)] = []

  mutating func sample(_ value: SIMD3<Double>, at time: Double) {
    defer {
      previous = value
      last = time
    }
    guard let previous, time - last < 0.02, time >= ignoreUntil else { return }
    let delta = value - previous
    let energy = (delta * delta).sum()
    peaks.removeAll { time - $0.time > 0.016 }
    peaks.append((time, energy))
  }

  mutating func maskMotor(at time: Double) {
    peaks.removeAll(keepingCapacity: true)
    ignoreUntil = time + 0.022
  }

  func strength(at time: Double, sensitivity: Double = 1) -> Double? {
    guard time - last < 0.025 else { return nil }
    let peak = peaks.filter { time - $0.time <= 0.016 }.map { $0.energy }.max()
    guard let peak else { return nil }
    // Initial thresholds in g, adjustable through the output sensitivity.
    return min(1, max(0, (peak.squareRoot() - 0.008) * sensitivity / 0.065)).squareRoot()
  }
}

struct Keys {
  private var pressed = Set<UInt16>()
  mutating func accept(_ key: UInt16, up: Bool, repeated: Bool) -> Bool {
    if repeated { return false }
    if up { return pressed.remove(key) != nil }
    pressed.insert(key)
    return true
  }
}
