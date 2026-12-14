import Foundation

/// Supplementary information that follows the altimeter in an ICAO METAR.
struct SupplementaryInformation {
  var recentWeather = [Weather]()
  var runwayWindshear = [METAR.RunwayWindshear]()
  var seaSurface: METAR.SeaSurface?
  var runwayStates = [METAR.RunwayState]()
}

final class SupplementaryInformationParser: WarmableParser, @unchecked Sendable {
  private static let recentWeatherPrefix = "RE"
  private static let notObserved = "//"

  private let weatherParser = WeatherParser()

  /// Parses supplementary groups from the front of `parts`, in any order.
  func parse(_ parts: inout [Substring]) throws(Error) -> SupplementaryInformation {
    var information = SupplementaryInformation()

    while !parts.isEmpty {
      if let weather = try parseRecentWeather(&parts) {
        information.recentWeather.append(contentsOf: weather)
      } else if let windshear = METAR.RunwayWindshear.parse(&parts) {
        information.runwayWindshear.append(windshear)
      } else if let seaSurface = METAR.SeaSurface.parse(&parts) {
        information.seaSurface = seaSurface
      } else if let state = METAR.RunwayState.parse(&parts) {
        information.runwayStates.append(state)
      } else {
        break
      }
    }
    return information
  }

  /// Parses a recent weather group. Returns an empty array for a group that
  /// reports its weather as not observable, and `nil` if there is no group.
  private func parseRecentWeather(_ parts: inout [Substring]) throws(Error) -> [Weather]? {
    guard let token = parts.first, token.hasPrefix(Self.recentWeatherPrefix) else { return nil }

    let phenomena = token.dropFirst(Self.recentWeatherPrefix.count)
    if phenomena == Self.notObserved {
      parts.removeFirst()
      return []
    }

    var weatherParts = [phenomena]
    guard let weather = try weatherParser.parse(&weatherParts), weatherParts.isEmpty,
      weather.count == 1
    else { return nil }

    parts.removeFirst()
    return weather
  }
}
