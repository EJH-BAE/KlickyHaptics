import Foundation
import IOKit.hid

// AppleSPU acceleration reports use Q16 g at offsets 6, 10 and 14.
// https://github.com/olvvier/apple-silicon-accelerometer
final class Sensor {
  private var device: IOHIDDevice?
  private let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
  var impact = Impact()

  func start() throws {
    guard device == nil else { return }
    let match = IOServiceMatching("AppleSPUHIDDevice") as NSMutableDictionary
    match["IOPropertyMatch"] = ["PrimaryUsagePage": 65280, "PrimaryUsage": 3]
    let service = IOServiceGetMatchingService(kIOMainPortDefault, match)
    guard service != 0 else { throw SensorError.missing }
    defer { IOObjectRelease(service) }
    guard let input = IOHIDDeviceCreate(nil, service) else { throw SensorError.missing }
    let status = IOHIDDeviceOpen(input, 0)
    guard status == 0 else { throw SensorError.denied(status) }
    device = input
    IOHIDDeviceRegisterInputReportCallback(
      input, buffer, 64,
      { context, result, _, _, _, bytes, size in
        guard let context, result == 0, size == 22 else { return }
        let sensor = Unmanaged<Sensor>.fromOpaque(context).takeUnretainedValue()
        func axis(_ offset: Int) -> Double {
          let raw = UnsafeRawPointer(bytes).loadUnaligned(fromByteOffset: offset, as: Int32.self)
          return Double(Int32(littleEndian: raw)) / 65536
        }
        sensor.impact.sample(
          [axis(6), axis(10), axis(14)], at: ProcessInfo.processInfo.systemUptime)
      }, Unmanaged.passUnretained(self).toOpaque())
    IOHIDDeviceScheduleWithRunLoop(input, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
  }

  func stop() {
    guard let device else { return }
    IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    let result = IOHIDDeviceClose(device, 0)
    if result != 0 { NSLog("Sensor close failed %d", result) }
    self.device = nil
    impact = Impact()
  }

  deinit {
    stop()
    buffer.deallocate()
  }

  enum SensorError: Error {
    case missing
    case denied(Int32)
  }
}
