import Foundation
import RegexBuilder

final class WeatherParser: WarmableParser, @unchecked Sendable {
  static let shared = WeatherParser()

  private static let intensityRef = Reference<Weather.Intensity>()
  private static let descriptorRef = Reference<Weather.Descriptor?>()
  private static let phenomenaRef = Reference<Substring>()

  private static let weatherRx = LockedRegex(
    Regex {
      Anchor.startOfSubject
      Capture(as: intensityRef) {
        Weather.Intensity.rx
      } transform: {
        .init(rawValue: String($0))!
      }
      Capture(as: descriptorRef) {
        Optionally { Weather.Descriptor.rx }
      } transform: {
        .init(rawValue: String($0))
      }
      Capture(as: phenomenaRef) {
        OneOrMore { Weather.Phenomenon.rx }
      }
      Anchor.endOfSubject
    }
  )
  private static let vicinityShowers = "VCSH"

  /// Parses a weather group, whether or not any standard allows its combination of
  /// intensity, descriptor, and phenomena.
  func parseGroup(_ token: Substring) throws(Error) -> Weather? {
    if token == Self.vicinityShowers {
      return Weather(intensity: .vicinity, descriptor: .showering, phenomena: [])
    }
    guard let match = try Self.weatherRx.wholeMatch(in: token) else { return nil }

    return Weather(
      intensity: match[Self.intensityRef],
      descriptor: match[Self.descriptorRef],
      phenomena: String(match[Self.phenomenaRef]).partition(by: 2)
        .compactMap(Weather.Phenomenon.init(rawValue:))
    )
  }
}
