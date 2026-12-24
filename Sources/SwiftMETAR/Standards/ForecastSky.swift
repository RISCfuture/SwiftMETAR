import Foundation

/// The visibility, weather, and clouds of a forecast, any of which it can leave
/// out.
struct ForecastSky: Sendable {
  static let cavok = Self(
    visibility: .greaterThan(.meters(9999)),
    weather: [],
    conditions: [.cavok]
  )

  private static let noSignificantWeather = "NSW"

  var visibility: Visibility?

  /// The weather, which is empty when none is significant (`NSW`), and `nil` when
  /// the forecast does not mention it.
  var weather: [Weather]?

  var conditions = [Condition]()

  var isEmpty: Bool { visibility == nil && weather == nil && conditions.isEmpty }

  /// The groups that code these elements.
  var codedGroups: [String] {
    if conditions.contains(.cavok) { return [Condition.cavok.codedString] }

    return (visibility.map { [$0.codedString] } ?? [])
      + codedWeather
      + conditions.map(\.codedString)
  }

  private var codedWeather: [String] {
    guard let weather else { return [] }
    return weather.isEmpty ? [Self.noSignificantWeather] : weather.map(\.codedString)
  }
}

/// The rules for the visibility, weather, and clouds of a forecast.
struct ForecastSkyGrammar: Sendable {
  private static let CAVOK: Substring = "CAVOK"
  private static let noSignificantWeather: Substring = "NSW"

  /// Whether `CAVOK` can replace visibility, weather, and clouds.
  var allowsCAVOK: Bool

  let visibility: GroupPattern
  var weather: WeatherGrammar

  /// Whether `NSW` can replace weather.
  var allowsNoSignificantWeather = true

  let clouds: SkyGrammar

  /// Removes the visibility, weather, and cloud groups at the front of `parts`.
  func take(_ parts: inout [Substring]) throws(Error) -> ForecastSky {
    if allowsCAVOK, parts.take(Self.CAVOK) { return .cavok }

    return .init(
      visibility: try visibility.take(&parts).map(Visibility.init(coded:)),
      weather: try takeWeather(&parts),
      conditions: try clouds.take(&parts)
    )
  }

  private func takeWeather(_ parts: inout [Substring]) throws(Error) -> [Weather]? {
    if allowsNoSignificantWeather, parts.take(Self.noSignificantWeather) { return [] }
    let weather = try weather.take(&parts)
    return weather.isEmpty ? nil : weather
  }
}
