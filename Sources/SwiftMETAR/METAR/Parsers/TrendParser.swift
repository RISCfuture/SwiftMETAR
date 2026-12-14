import Foundation

final class TrendParser: WarmableParser, @unchecked Sendable {
  private static let minutesPerHour = 60
  private static let hoursPerDay = 24
  private static let timeGroupLength = 6

  private let visibilityParser = warmed(VisibilityParser())
  private let weatherParser = WeatherParser()
  private let conditionsParser = ConditionsParser()

  private static func minuteOfDay(_ time: Substring) -> Int? {
    guard time.isASCIIDigits, let hhmm = Int(time) else { return nil }

    let (hour, minute) = hhmm.quotientAndRemainder(dividingBy: 100)
    guard hour <= hoursPerDay, minute < minutesPerHour, hour < hoursPerDay || minute == 0
    else { return nil }
    return hour * minutesPerHour + minute
  }

  /// Resolves a time of day to the first such time at or after the observation,
  /// treating `2400` as the start of the next day.
  private static func resolve(
    minuteOfDay: Int,
    observedAt: DateComponents
  ) throws(Error) -> DateComponents {
    guard let observed = zuluCal.date(from: observedAt),
      let startOfDay = observed.startOf(.day),
      var date = zuluCal.date(byAdding: .minute, value: minuteOfDay, to: startOfDay)
    else { throw Error.invalidDate(String(describing: observedAt)) }

    if date < observed, let nextDay = zuluCal.date(byAdding: .day, value: 1, to: date) {
      date = nextDay
    }
    return zuluCal.dateComponents(in: zulu, from: date)
  }

  /// Parses every trend group at the front of `parts`. Times resolve against
  /// the observation time `observedAt`.
  func parse(
    _ parts: inout [Substring],
    observedAt: DateComponents
  ) throws(Error) -> [METAR.Trend] {
    var trends = [METAR.Trend]()
    while let trend = try parseTrend(&parts, observedAt: observedAt) {
      trends.append(trend)
    }
    return trends
  }

  /// Parses a single trend group from the front of `parts`, if there is one.
  func parseTrend(
    _ parts: inout [Substring],
    observedAt: DateComponents
  ) throws(Error) -> METAR.Trend? {
    guard let keyword = parts.first else { return nil }

    switch keyword {
      case "NOSIG":
        parts.removeFirst()
        _ = METAR.ColorState.parse(&parts)
        return .noSignificantChange
      case "BECMG":
        parts.removeFirst()
        return .becoming(try parseForecast(&parts, observedAt: observedAt))
      case "TEMPO":
        parts.removeFirst()
        return .temporary(try parseForecast(&parts, observedAt: observedAt))
      default:
        return nil
    }
  }

  private func parseForecast(
    _ parts: inout [Substring],
    observedAt: DateComponents
  ) throws(Error) -> METAR.Trend.Forecast {
    var times = [TimeIndicator: DateComponents]()
    while let (indicator, time) = try parseTime(&parts, observedAt: observedAt) {
      times[indicator] = time
    }

    let wind = try WindParser.parse(&parts)
    let visibility: Visibility?
    let weather: [Weather]?
    let conditions: [Condition]
    if parts.first == "CAVOK" {
      parts.removeFirst()
      (visibility, weather, conditions) = (.greaterThan(.meters(9999)), [], [.cavok])
    } else {
      visibility = try visibilityParser.parse(&parts)
      weather = try parseWeather(&parts)
      conditions = try conditionsParser.parse(&parts)
    }

    return .init(
      from: times[.from],
      until: times[.until],
      at: times[.at],
      wind: wind,
      visibility: visibility,
      weather: weather,
      conditions: conditions,
      colorState: .parse(&parts)
    )
  }

  /// Parses weather, distinguishing a missing weather group (`nil`) from an
  /// explicit lack of weather (`[]`).
  private func parseWeather(_ parts: inout [Substring]) throws(Error) -> [Weather]? {
    let remaining = parts.count
    let weather = try weatherParser.parse(&parts)
    return parts.count == remaining ? nil : weather
  }

  private func parseTime(
    _ parts: inout [Substring],
    observedAt: DateComponents
  ) throws(Error) -> (TimeIndicator, DateComponents)? {
    guard let token = parts.first, token.count == Self.timeGroupLength,
      let indicator = TimeIndicator(rawValue: String(token.prefix(2))),
      let minuteOfDay = Self.minuteOfDay(token.dropFirst(2))
    else { return nil }

    parts.removeFirst()
    return (indicator, try Self.resolve(minuteOfDay: minuteOfDay, observedAt: observedAt))
  }

  private enum TimeIndicator: String {
    case from = "FM"
    case until = "TL"
    case at = "AT"
  }
}
