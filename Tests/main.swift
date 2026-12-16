import Foundation

var signatures = Set<[Double]>()
for profile in Switch.allCases {
  let press = profile.tones(key: 0, up: false)
  assert(press.allSatisfy { $0.delay + $0.ms <= 6.5 })
  assert(profile.gain(up: false, force: 1) < 1)
  assert(profile.gain(up: false, force: 0) < profile.gain(up: false, force: 1))
  assert(profile.gain(up: true, force: 1) < profile.gain(up: false, force: 0))
  for color in [0.0, 1.0] {
    for force in [0.0, 1.0] {
      let space = profile.tones(key: 49, up: false, color: color, force: force)
      assert(space.allSatisfy { abs($0.hz * $0.ms - 1000) < 0.001 && $0.ms + $0.delay < 6.5 })
      assert(space.allSatisfy { $0.weight > 0 })
      assert(abs(space.reduce(0) { $0 + $1.weight } - 1) < 0.001)
    }
  }
  // Different key rows should not replay exactly the same pulse.
  assert(press != profile.tones(key: 12, up: false))
  assert(press != profile.tones(key: 6, up: false))
  signatures.insert(press.map { $0.hz })
  assert(press != profile.tones(key: 49, up: false))
  assert(press != profile.tones(key: 0, up: true))
  for key: UInt16 in [0, 49, 36, 51] {
    for up in [true, false] {
      let tones = profile.tones(key: key, up: up)
      assert(tones.reduce(0) { $0 + $1.weight } <= 1.001)
      assert(tones.allSatisfy { $0.ms > 0 && $0.ms + $0.delay <= 10 })
    }
  }
}
assert(signatures.count == 24)
assert(Switch.Collection.allCases.count == 4)
for collection in Switch.Collection.allCases {
  assert(Switch.allCases.filter { $0.collection == collection }.count == 6)
  assert(collection.profiles.count == 6)
}
assert(Switch.silentRed.gain(up: false, force: 0.5) < Switch.sharp.gain(up: false, force: 0.5))
assert(Switch.pebble.tones(key: 0, up: false)[1].hz > Switch.black.tones(key: 0, up: false)[1].hz)
for (board, space) in [(Switch.cream, Switch.deep), (.pop, .purple)] {
  assert(board.tones(key: 0, up: false) != space.tones(key: 0, up: false))
  for up in [true, false] {
    assert(board.tones(key: 49, up: up) == space.tones(key: 49, up: up))
    assert(board.gain(up: up, force: 0.5, key: 49) == space.gain(up: up, force: 0.5))
  }
}
assert(Switch.cream.tones(key: 0, up: false)[1].hz < Switch.silver.tones(key: 0, up: false)[1].hz)
assert(
  Switch.deep.tones(key: 0, up: false)[1].hz < Switch.pebble.tones(key: 0, up: false)[1].hz)
assert(Switch.purple.gain(up: true, force: 0.5) > Switch.cream.gain(up: true, force: 0.5))
let red = Switch.red.tones(key: 0, up: false)
let brown = Switch.brown.tones(key: 0, up: false)
let blue = Switch.blue.tones(key: 0, up: false)
assert(red.count == 2 && red.allSatisfy { $0.delay == 0 })
assert(brown[0].weight < brown[1].weight && brown[1].delay > 1)
assert(blue[0].weight > blue[2].weight && blue[2].delay > brown[1].delay)
assert(Switch.red.gain(up: false, force: 0.5) < Switch.black.gain(up: false, force: 0.5))
assert(Switch.silentRed.gain(up: false, force: 0.5) < Switch.red.gain(up: false, force: 0.5))
var keys = Keys()
assert(!keys.accept(1, up: true, repeated: false))
assert(keys.accept(1, up: false, repeated: false))
assert(!keys.accept(1, up: false, repeated: true))
assert(keys.accept(1, up: true, repeated: false))
var impact = Impact()
assert(impact.strength(at: 0) == nil)
impact.sample([0, 0, -1], at: 0)
impact.sample([0, 0, -0.997], at: 0.002)
assert(impact.strength(at: 0.003) == 0)
impact.sample([0, 0, -0.91], at: 0.005)
assert(impact.strength(at: 0.006) == 1)
impact.maskMotor(at: 0.007)
impact.sample([0, 0, -1], at: 0.012)
assert(impact.strength(at: 0.013) == nil)
impact.sample([0, 0, -0.97], at: 0.030)
assert((0.1...0.9).contains(impact.strength(at: 0.031)!))
assert(impact.strength(at: 0.031, sensitivity: 2)! > impact.strength(at: 0.031)!)
assert(impact.strength(at: 0.1) == nil)
for profile in Switch.allCases {
  let light = profile.tones(key: 0, up: false, color: 0, force: 0)
  let bright = profile.tones(key: 0, up: false, color: 1, force: 1)
  assert(light[0].hz < bright[0].hz && light[0].weight < bright[0].weight)
  assert((light + bright).allSatisfy { $0.weight > 0 })
}
for profile in [Switch.blue, .green, .white] {
  let tones = profile.tones(key: 49, up: false)
  assert(tones.count == 4)
  assert(tones[2].delay > tones[0].ms)
}
let suite = UUID().uuidString
let store = UserDefaults(suiteName: suite)!
defer { store.removePersistentDomain(forName: suite) }
let initial = try Preferences.load(from: store)
assert(initial.profile == .brown && !initial.background && !initial.adaptive)
let saved = Preferences(
  profile: .green, level: 0.7, color: 0.8, adaptive: true, sensitivity: 2, release: true,
  enabled: false, background: true)
try saved.save(to: store)
let restored = try Preferences.load(from: UserDefaults(suiteName: suite)!)
assert(restored == saved)
let legacy = try JSONDecoder().decode(Switch.self, from: Data(#""레트로 무접점""#.utf8))
assert(legacy == .bubble)
let retired = try JSONDecoder().decode(Switch.self, from: Data(#""이전 설정""#.utf8))
assert(retired == .brown)
for profile in Switch.allCases {
  var selection = initial
  selection.profile = profile
  try selection.save(to: store)
  let loaded = try Preferences.load(from: store)
  assert(selection == loaded && !loaded.adaptive)
}
assert(Preferences.levelRange == 0.05...1.5)
for profile in Switch.allCases {
  for force in [0.0, 0.5, 1.0] {
    for up in [false, true] {
      let base = profile.gain(up: up, force: force, key: 49)
      var settings = Preferences(profile: profile, level: 1)
      assert(settings.outputLevel(key: 49, up: up, force: force) == base)
      settings.level = 1.25
      let middle = settings.outputLevel(key: 49, up: up, force: force)
      settings.level = 1.5
      let maximum = settings.outputLevel(key: 49, up: up, force: force)
      assert(base < middle && middle < maximum && maximum <= 1)
    }
  }
}
let boosted = Preferences(level: 1.5)
try boosted.save(to: store)
let reloaded = try Preferences.load(from: store)
assert(reloaded == boosted)
var customized = Preferences(profile: .red, level: 0.5, release: true)
assert(customized.tuning == Tuning())
let baseSpace = customized.outputLevel(key: 49, up: false, force: 0.5)
let baseReturn = customized.outputLevel(key: 0, up: true, force: 0.5)
customized.tuning.space = 0.5
customized.tuning.returnGain = 2
customized.tuning.attack = 1
assert(customized.outputLevel(key: 49, up: false, force: 0.5) == baseSpace * 0.5)
assert(customized.outputLevel(key: 0, up: true, force: 0.5) == baseReturn * 2)
customized.profile = .brown
assert(customized.tuning == Tuning())
customized.profile = .red
try customized.save(to: store)
let tuned = try Preferences.load(from: store)
assert(tuned.tuning.attack == 1 && tuned == customized)
for profile in Switch.allCases {
  for key: UInt16 in [0, 12, 49, 36] {
    let soft = profile.tones(key: key, up: false, color: 0, force: 0, attack: 0)
    let crisp = profile.tones(key: key, up: false, color: 1, force: 1, attack: 1)
    let neutral = profile.tones(key: key, up: false)[0].weight
    assert(profile.tones(key: key, up: false, attack: 0)[0].weight < neutral)
    assert(profile.tones(key: key, up: false, attack: 1)[0].weight > neutral)
    assert(crisp[0].weight > soft[0].weight)
    for tones in [soft, crisp] {
      assert(tones.allSatisfy { $0.weight > 0 && $0.ms + $0.delay < 6.5 })
      assert(abs(tones.reduce(0) { $0 + $1.weight } - 1) < 0.001)
    }
  }
}
print("Passed")
