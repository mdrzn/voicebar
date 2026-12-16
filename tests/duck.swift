import CoreAudio
import Foundation

@main struct DuckTests {
  @MainActor static func main() {
    var writes = [(UInt32, Float, Float)]()
    var device: UInt32 = 1
    let duck = Ducking(
      output: { device },
      apply: {
        writes.append(($0, $1, $2))
        return 0
      })
    precondition(duck.begin(decibels: 0) == 0 && writes.isEmpty)
    precondition(duck.begin(decibels: 6) == 0.15 && abs(writes[0].1 - 0.501187) < 0.0001)
    duck.betweenPhrases()
    precondition(duck.begin(decibels: 6) == 0)
    RunLoop.main.run(until: Date().addingTimeInterval(0.25))
    precondition(duck.active && !writes.contains(where: { $0.1 == 1 }))
    device = 2
    duck.refresh()
    precondition(
      writes.suffix(2).first!.0 == 1 && writes.suffix(2).first!.1 == 1 && writes.last!.0 == 2)
    duck.betweenPhrases()
    RunLoop.main.run(until: Date().addingTimeInterval(0.25))
    precondition(!duck.active && writes.last!.1 == 1 && writes.last!.2 == 0.15)
    let failed = Ducking(output: { 3 }, apply: { _, _, _ in -1 })
    precondition(failed.begin(decibels: 6) == 0 && !failed.active)
    print("Envelope, continuous phrases, output change, long gap, failure OK")
    if CommandLine.arguments.contains("--live") {
      let live = Ducking()
      let delay = live.begin(decibels: 6)
      print("CoreAudio duck", live.supported, live.active, delay, live.lastError as Any)
      RunLoop.main.run(until: Date().addingTimeInterval(0.8))
      live.end()
      RunLoop.main.run(until: Date().addingTimeInterval(0.75))
      print("CoreAudio release", live.lastError as Any)
    }
  }
}
