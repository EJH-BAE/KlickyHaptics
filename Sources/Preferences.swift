import Foundation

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

  func outputLevel(key: UInt16, up: Bool, force: Double) -> Double {
    let base = profile.gain(up: up, force: force, key: key)
    guard level > 1 else { return base * level }

    // Spread the remaining headroom across the slider, preserving force differences.
    let maximum = min(base * Self.levelRange.upperBound, base + 0.95 * (1 - base))
    let progress = (level - 1) / (Self.levelRange.upperBound - 1)
    return base + (maximum - base) * progress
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
