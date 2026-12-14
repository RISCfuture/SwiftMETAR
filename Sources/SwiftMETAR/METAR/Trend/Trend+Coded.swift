import Foundation

extension METAR.Trend: CodedRepresentable {
  private static let noSignificantChangeKeyword = "NOSIG"
  private static let becomingKeyword = "BECMG"
  private static let temporaryKeyword = "TEMPO"

  /**
   The coded representation of this trend, e.g. `"NOSIG"` or
   `"TEMPO FM0000 3500 SHRA BKN006"`.
   */
  public var codedString: String {
    switch self {
      case .noSignificantChange: Self.noSignificantChangeKeyword
      case .becoming(let forecast): Self.coded(Self.becomingKeyword, forecast)
      case .temporary(let forecast): Self.coded(Self.temporaryKeyword, forecast)
    }
  }

  /**
   Parses a coded trend, e.g. `"NOSIG"` or `"BECMG TL1230 BKN015"`. A coded
   trend carries only hours and minutes, so times resolve against the current
   UTC minute: a time earlier than now falls on the next day. Decoding a
   `Codable` trend therefore yields dates relative to when it is decoded; to
   resolve times against an observation, parse or decode the whole METAR.

   - Parameter coded: The coded trend, which must contain exactly one group.
   - Throws: ``Error/badFormat`` if `coded` is not a single valid trend.
   */
  public init(coded: String) throws(Error) {
    var parts = coded.split(whereSeparator: \.isWhitespace)
    var observedAt = zuluCal.dateComponents(in: zulu, from: Date())
    observedAt.second = 0
    observedAt.nanosecond = 0
    guard let trend = try METARParser.parseTrend(&parts, observedAt: observedAt),
      parts.isEmpty
    else { throw Error.badFormat }
    self = trend
  }

  private static func coded(_ keyword: String, _ forecast: Forecast) -> String {
    ([keyword] + forecast.codedTokens).joined(separator: " ")
  }
}

extension METAR.Trend.Forecast {
  private static let timeIndicators = ["FM", "TL", "AT"]

  fileprivate var codedTokens: [String] {
    var tokens = [from, until, at].enumerated().compactMap { index, time in
      time.map { Self.timeIndicators[index] + Self.coded(time: $0) }
    }
    if let wind { tokens.append(wind.codedString) }
    tokens.append(contentsOf: codedSkyTokens)
    if let colorState { tokens.append(colorState.codedString) }
    return tokens
  }

  private var codedSkyTokens: [String] {
    if conditions.contains(.cavok) { return [Condition.cavok.codedString] }

    var tokens = [String]()
    if let visibility { tokens.append(visibility.codedString) }
    if let weather {
      tokens.append(contentsOf: weather.isEmpty ? ["NSW"] : weather.map(\.codedString))
    }
    tokens.append(contentsOf: conditions.map(\.codedString))
    return tokens
  }

  private static func coded(time: DateComponents) -> String {
    unsafe String(format: "%02d%02d", time.hour ?? 0, time.minute ?? 0)
  }
}
