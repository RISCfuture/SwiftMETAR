import Foundation
import RegexBuilder

final class WeatherParser: WarmableParser, @unchecked Sendable {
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
  private static let notObservedRx = LockedRegex(
    Regex {
      Anchor.startOfSubject
      Repeat("/", 2...5)
      Anchor.endOfSubject
    }
  )
  private static let noSignificantWeather = "NSW"
  private static let vicinityShowers = "VCSH"

  private static func parseGroup(_ token: Substring) throws(Error) -> Weather? {
    if token == vicinityShowers {
      return Weather(intensity: .vicinity, descriptor: .showering, phenomena: [])
    }
    guard let match = try weatherRx.wholeMatch(in: token) else { return nil }

    return Weather(
      intensity: match[intensityRef],
      descriptor: match[descriptorRef],
      phenomena: String(match[phenomenaRef]).partition(by: 2)
        .compactMap(Weather.Phenomenon.init(rawValue:))
    )
  }

  /// Parses the observed weather at the front of `parts`. Returns an empty array
  /// if there is none, and `nil` if the weather could not be observed (`//`).
  func parse(_ parts: inout [String.SubSequence]) throws(Error) -> [Weather]? {
    if let token = parts.first, try Self.notObservedRx.matches(token) {
      parts.removeFirst()
      return nil
    }
    return try parseForecast(&parts) ?? []
  }

  /// Parses the forecast weather at the front of `parts`. Returns an empty array
  /// for no significant weather (`NSW`), and `nil` if there is no weather group.
  func parseForecast(_ parts: inout [String.SubSequence]) throws(Error) -> [Weather]? {
    if let token = parts.first, token == Self.noSignificantWeather {
      parts.removeFirst()
      return []
    }

    var weather = [Weather]()
    while let token = parts.first, let group = try Self.parseGroup(token) {
      parts.removeFirst()
      weather.append(group)
    }
    return weather.isEmpty ? nil : weather
  }
}
