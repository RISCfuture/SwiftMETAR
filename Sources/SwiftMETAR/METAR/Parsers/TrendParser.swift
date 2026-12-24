import Foundation

/// Parses the trend forecasts of a METAR under the rules of a ``TrendGrammar``.
struct TrendParser {
  private static let minutesPerHour = 60
  private static let noSignificantChange: Substring = "NOSIG"
  private static let becoming: Substring = "BECMG"
  private static let temporary: Substring = "TEMPO"

  let grammar: TrendGrammar

  /// The observation time, which change times resolve against.
  let observedAt: DateComponents

  /// Parses the trend at the front of `parts`: `NOSIG` alone, or any number of
  /// change groups.
  func parse(_ parts: inout [Substring]) throws(Error) -> [METAR.Trend] {
    var trends = [METAR.Trend]()
    while trends != [.noSignificantChange],
      trends.isEmpty || parts.first != Self.noSignificantChange,
      let trend = try parseTrend(&parts)
    {
      trends.append(trend)
    }
    return trends
  }

  /// Parses the single trend at the front of `parts`, if there is one.
  func parseTrend(_ parts: inout [Substring]) throws(Error) -> METAR.Trend? {
    switch parts.first {
      case Self.noSignificantChange:
        parts.removeFirst()
        return .noSignificantChange
      case Self.becoming: return .becoming(try parseForecast(&parts))
      case Self.temporary: return .temporary(try parseForecast(&parts))
      default: return nil
    }
  }

  private func parseForecast(_ parts: inout [Substring]) throws(Error) -> METAR.Trend.Forecast {
    let indicator = parts.removeFirst()
    let at = try parseTime(&parts, grammar.at)
    let from = at == nil ? try parseTime(&parts, grammar.from) : nil
    let until = at == nil ? try parseTime(&parts, grammar.until) : nil
    let wind = try grammar.wind.take(&parts).map(Wind.init(coded:))
    let sky = try grammar.sky.take(&parts)

    guard wind != nil || !sky.isEmpty else {
      guard let group = parts.first else { throw .unexpectedGroup(String(indicator)) }
      throw try Error.misplaced(group)
    }
    return .init(
      from: from,
      until: until,
      at: at,
      wind: wind,
      visibility: sky.visibility,
      weather: sky.weather,
      conditions: sky.conditions
    )
  }

  /// Parses a time group, which has two letters before the time of day.
  private func parseTime(
    _ parts: inout [Substring],
    _ pattern: GroupPattern
  ) throws(Error) -> DateComponents? {
    guard let group = try pattern.take(&parts), let time = Int(group.dropFirst(2)) else {
      return nil
    }
    let (hour, minute) = time.quotientAndRemainder(dividingBy: 100)
    return try resolve(minuteOfDay: hour * Self.minutesPerHour + minute)
  }

  /// Resolves a time of day to the first such time at or after the observation.
  /// Hour 24 is the start of the next day.
  private func resolve(minuteOfDay: Int) throws(Error) -> DateComponents {
    guard let observed = zuluCal.date(from: observedAt),
      let startOfDay = observed.startOf(.day),
      var date = zuluCal.date(byAdding: .minute, value: minuteOfDay, to: startOfDay)
    else { throw Error.invalidDate(String(describing: observedAt)) }

    if date < observed, let nextDay = zuluCal.date(byAdding: .day, value: 1, to: date) {
      date = nextDay
    }
    return zuluCal.dateComponents(in: zulu, from: date)
  }
}
