import CoreAudio
import Foundation

// Client-scoped ducking. Never modify hardware volume or capture another app's audio.
@MainActor final class Ducking {
  typealias Apply = (AudioDeviceID, Float, Float) -> OSStatus
  private typealias Duck =
    @convention(c) (AudioDeviceID, Float32, UnsafePointer<AudioTimeStamp>?, Float32) -> OSStatus
  private let output: () -> AudioDeviceID
  private let apply: Apply?
  private var attenuated: AudioDeviceID?
  private var gain: Float = 1
  private var gap: DispatchWorkItem?
  private var watcher: Timer?
  private(set) var lastError: OSStatus?
  var supported: Bool { apply != nil }
  var active: Bool { attenuated != nil }

  convenience init() {
    let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "AudioDeviceDuck")
    let operation: Apply? = symbol.map { ptr in
      let fn = unsafeBitCast(ptr, to: Duck.self)
      return { id, level, seconds in fn(id, level, nil, seconds) }
    }
    self.init(
      output: {
        var address = AudioObjectPropertyAddress(
          mSelector: kAudioHardwarePropertyDefaultOutputDevice,
          mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard
          AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil,
            &size, &device) == noErr
        else { return 0 }
        return device
      }, apply: operation)
  }

  init(output: @escaping () -> AudioDeviceID, apply: Apply?) {
    self.output = output
    self.apply = apply
  }

  // Return the lead-in needed only for the first phrase of a continuous passage.
  func begin(decibels: Double) -> TimeInterval {
    gap?.cancel()
    gap = nil
    guard supported, decibels > 0 else {
      end()
      return 0
    }
    gain = Float(pow(10, -min(18, decibels) / 20))
    let first = !active
    refresh(force: true)
    guard active else { return 0 }
    if watcher == nil {
      let timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
        MainActor.assumeIsolated { self?.refresh() }
      }
      RunLoop.main.add(timer, forMode: .common)
      watcher = timer
    }
    return first ? 0.15 : 0
  }

  func refresh(force: Bool = false) {
    guard let apply else { return }
    let id = output()
    guard force || id != attenuated else { return }
    if let old = attenuated, old != id {
      _ = apply(old, 1, 0.12)
      attenuated = nil
    }
    guard id != kAudioObjectUnknown else { return }
    let status = apply(id, gain, 0.15)
    lastError = status == noErr ? nil : status
    if status == noErr { attenuated = id }
  }

  func betweenPhrases() {
    guard active else { return }
    gap?.cancel()
    let work = DispatchWorkItem { [weak self] in self?.end() }
    gap = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
  }

  func end() {
    gap?.cancel()
    gap = nil
    watcher?.invalidate()
    watcher = nil
    if let id = attenuated, let apply {
      let status = apply(id, 1, 0.15)
      if status != noErr { lastError = status }
    }
    attenuated = nil
  }
}
