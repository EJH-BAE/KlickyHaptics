import Foundation

struct Tuning: Codable, Equatable {
  var attack = 0.5
  var space = 1.0
  var returnGain = 1.0
}

struct Preferences: Codable, Equatable {
  static let levelRange = 0.05...1.5

  var profile = Switch.brown
  var level = 0.42
  var color = 0.62
  var adaptive = false
  var sensitivity = 1.0
  var release = false
  var enabled = true
  var background = false
  // Absent in settings saved by 1.0.
  var adjustments: [String: Tuning]?

  var tuning: Tuning {
    get { adjustments?[profile.rawValue] ?? Tuning() }
    set {
      if adjustments == nil { adjustments = [:] }
      adjustments?[profile.rawValue] = newValue
    }
  }

  func outputLevel(key: UInt16, up: Bool, force: Double) -> Double {
    let base = profile.gain(up: up, force: force, key: key)
    var output = base * level
    if level > 1 {
      let maximum = min(base * Self.levelRange.upperBound, base + 0.95 * (1 - base))
      let progress = (level - 1) / (Self.levelRange.upperBound - 1)
      output = base + (maximum - base) * progress
    }
    if key == 49 { output *= tuning.space }
    if up { output *= tuning.returnGain }
    return min(1, max(0, output))
  }

  private static let key = "typingSettings"
  static func load(from store: UserDefaults = .standard) throws -> Self {
    if store.data(forKey: key) == nil, store === UserDefaults.standard,
      let oldData = store.persistentDomain(forName: "local.typinghaptics.app")?[key] as? Data
    {
      let migrated = try PropertyListDecoder().decode(Self.self, from: oldData)
      try migrated.save(to: store)
      return migrated
    }
    guard let data = store.data(forKey: key) else { return Self() }
    return try PropertyListDecoder().decode(Self.self, from: data)
  }

  func save(to store: UserDefaults = .standard) throws {
    store.set(try PropertyListEncoder().encode(self), forKey: Self.key)
  }
}
