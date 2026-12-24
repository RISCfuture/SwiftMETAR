import Foundation

/// Supplementary information that follows the altimeter in a METAR.
struct SupplementaryInformation {
  private static let maxRecentWeather = 3
  private static let recentWeatherPrefix = "RE"
  private static let recentWeatherNotObserved: Substring = "RE//"

  var recentWeather: [Weather]? = []
  var runwayWindshear = [METAR.RunwayWindshear]()
  var seaSurface: METAR.SeaSurface?
  var runwayStates = [METAR.RunwayState]()

  private static func parseRecentWeather(
    _ parts: inout [Substring],
    grammar: METARGrammar
  ) throws(Error) -> [Weather]? {
    guard let pattern = grammar.recentWeather else { return [] }
    if parts.first == recentWeatherNotObserved {
      parts.removeFirst()
      return nil
    }

    var weather = [Weather]()
    while weather.count < maxRecentWeather, let group = parts.first,
      group != recentWeatherNotObserved, try pattern.matches(group),
      let recent = try WeatherParser.shared.parseGroup(group.dropFirst(recentWeatherPrefix.count)),
      grammar.weather.admits(recent)
    {
      parts.removeFirst()
      weather.append(recent)
    }
    return weather
  }
}

extension SupplementaryInformation {

  /// Parses the supplementary groups that `grammar` allows from the front of
  /// `parts`.
  init(_ parts: inout [Substring], grammar: METARGrammar) throws(Error) {
    recentWeather = try Self.parseRecentWeather(&parts, grammar: grammar)
    runwayWindshear =
      try grammar.runwayWindshear?.takeAll(&parts).map(METAR.RunwayWindshear.init(coded:)) ?? []
    seaSurface = try grammar.seaSurface?.take(&parts).map(METAR.SeaSurface.init(coded:))
    runwayStates =
      try grammar.runwayState?.takeAll(&parts).map(METAR.RunwayState.init(coded:)) ?? []
  }
}
