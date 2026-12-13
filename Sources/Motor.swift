import Foundation

// Private MultitouchSupport ABI and waveform keys documented by github.com/os6/nospeaker.
private typealias Pointer = UnsafeMutableRawPointer
private let framework = dlopen(
  "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
private func symbol<T>(_ name: String, _ type: T.Type) throws -> T {
  guard let framework, let pointer = dlsym(framework, name) else {
    throw MotorError(message: "이 macOS에서 지원되지 않아요 · " + name)
  }
  return unsafeBitCast(pointer, to: type)
}

struct MotorError: LocalizedError {
  let message: String
  var errorDescription: String? { message }
}

final class Motor {
  private let devices: CFArray
  private let motor: CFTypeRef
  private let close: @convention(c) (CFTypeRef) -> Int32
  private let make: @convention(c) (CFDictionary, Int32) -> Pointer?
  private let play: @convention(c) (Pointer, Pointer, UInt32, Float, Float) -> Int32

  init() throws {
    let list = try symbol("MTDeviceCreateList", (@convention(c) () -> Unmanaged<CFArray>?).self)
    let builtin = try symbol("MTDeviceIsBuiltIn", (@convention(c) (Pointer) -> Bool).self)
    let identify = try symbol(
      "MTDeviceGetDeviceID", (@convention(c) (Pointer, UnsafeMutablePointer<UInt64>) -> Int32).self)
    let create = try symbol(
      "MTActuatorCreateFromDeviceID", (@convention(c) (UInt64) -> Unmanaged<CFTypeRef>?).self)
    let open = try symbol("MTActuatorOpen", (@convention(c) (CFTypeRef) -> Int32).self)
    close = try symbol("MTActuatorClose", (@convention(c) (CFTypeRef) -> Int32).self)
    make = try symbol(
      "MTActuationCreateFromDictionary", (@convention(c) (CFDictionary, Int32) -> Pointer?).self)
    play = try symbol(
      "MTActuationActuate", (@convention(c) (Pointer, Pointer, UInt32, Float, Float) -> Int32).self)
    let unavailable = MotorError(message: "내장 트랙패드 모터를 열 수 없어요.")
    guard let array = list()?.takeRetainedValue() else { throw unavailable }
    devices = array
    for index in 0..<CFArrayGetCount(array) {
      guard let device = Pointer(mutating: CFArrayGetValueAtIndex(array, index)), builtin(device)
      else { continue }
      var id: UInt64 = 0
      if identify(device, &id) == 0, let handle = create(id)?.takeRetainedValue(), open(handle) == 0
      {
        motor = handle
        return
      }
    }
    throw unavailable
  }

  deinit {
    let result = close(motor)
    if result != 0 { NSLog("MTActuatorClose failed %d", result) }
  }

  func strike(_ tones: [Tone], level: Double) throws {
    let duration = tones.map { $0.delay + $0.ms }.max() ?? 0
    let waves: [[String: Any]] = tones.map {
      [
        "Type": "Sine", "Amplitude": $0.weight, "FrequencykHz": $0.hz / 1000,
        "DurationMS": $0.ms, "DelayMS": $0.delay,
      ]
    }
    let shape: [String: Any] = [
      "BaseWaveform": ["Type": "Gaussian", "Amplitude": 0.0, "DurationMS": duration],
      "Tones": waves,
    ]
    guard let pulse = make(shape as CFDictionary, 0) else { throw MotorError(message: "진동 생성 실패") }
    defer { Unmanaged<AnyObject>.fromOpaque(pulse).release() }
    let result = play(
      pulse, Unmanaged.passUnretained(motor).toOpaque(), 0, Float(min(1, max(0, level))), 0)
    if result != 0 { throw MotorError(message: "진동 출력 실패 (\(result))") }
  }
}
