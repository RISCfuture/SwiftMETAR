import Foundation

/// Parses TAFs strictly under the rules of a ``ReportStandard``: groups are taken in
/// the standard's order, and one that has no place in it is an error.
actor TAFParser {
  static let shared = TAFParser()

  private static let identifier: Substring = "TAF"
  private static let missing: Substring = "NIL"
  private static let cancelled: Substring = "CNL"

  private init() {}

  /// Parses a TAF synchronously, off the actor.
  static func parseSynchronously(
    _ text: String,
    on referenceDate: Date? = nil,
    as standard: ReportStandard
  ) throws(Error) -> TAF {
    let grammar = standard.grammar.taf
    var parts = ReportText.groups(of: text)

    let issuance = parseIssuance(&parts, grammar: grammar)
    guard let airportID = try grammar.stationID.take(&parts) else {
      throw try parts.first.map { group throws(Error) in try .misplaced(group) } ?? .badFormat
    }
    let originDate = try ReportTimestamp.take(&parts, referenceDate: referenceDate)

    let (status, forecast) = try parseForecast(&parts, as: standard, issuedAt: originDate)
    let remarks = parseRemarks(
      &parts,
      after: forecast,
      grammar: grammar,
      issuedAt: originDate
    )
    if let group = parts.first { throw try Error.misplaced(group, in: forecast.form) }
    if let group = forecast.absentGroup { throw .missingGroup(group) }

    return TAF(
      standard: standard,
      text: text,
      issuance: issuance,
      airportID: airportID,
      originCalendarDate: originDate,
      status: status,
      groups: forecast.groups,
      temperatures: forecast.temperatures,
      remarks: remarks?.entries ?? [],
      remarksString: remarks?.text
    )
  }

  /// Parses a single forecast group, such as `FM130200 05005KT P6SM SCT040`,
  /// synchronously. It can use any of the forms the standard has.
  static func parseGroup(
    _ text: String,
    as standard: ReportStandard
  ) throws(Error) -> TAF.Group {
    let parts = ReportText.groups(of: text)
    let now = zuluCal.dateComponents(in: zulu, from: Date())
    var firstError: Error?

    for form in try standard.grammar.taf.forms(for: parts) {
      do {
        return try TAFForecastParser(standard: standard, form: form, issuedAt: now)
          .parseSingleGroup(parts)
      } catch {
        firstError = firstError ?? error
      }
    }
    throw firstError ?? .badFormat
  }

  private static func parseIssuance(
    _ parts: inout [Substring],
    grammar: TAFGrammar
  ) -> TAF.Issuance {
    _ = parts.take(identifier)
    guard let issuance = parts.first.map(String.init).flatMap(TAF.Issuance.init),
      issuance != .corrected || grammar.allowsCorrection
    else { return .routine }
    parts.removeFirst()
    return issuance
  }

  private static func parseForecast(
    _ parts: inout [Substring],
    as standard: ReportStandard,
    issuedAt originDate: DateComponents
  ) throws(Error) -> (TAF.Status, TAFForecastParser.Forecast) {
    if parts.take(missing) { return (.missing, .init()) }
    if standard.grammar.taf.allowsCancellation,
      let period = try parseCancellation(&parts, issuedAt: originDate)
    {
      return (.cancelled(period), .init())
    }

    let initialForecast = try TAFForecastParser.initialForecast(in: parts)
    guard let form = try standard.grammar.taf.forms(for: initialForecast).first else {
      throw .badFormat
    }
    let parser = TAFForecastParser(standard: standard, form: form, issuedAt: originDate)
    return (.active, try parser.parse(&parts))
  }

  /// Parses the period and `CNL` of a cancelled TAF, if that is what `parts` has.
  private static func parseCancellation(
    _ parts: inout [Substring],
    issuedAt originDate: DateComponents
  ) throws(Error) -> DateComponentsInterval? {
    guard parts.dropFirst().first == cancelled else { return nil }
    guard
      case .range(let period) = try PeriodParser.shared.parse(
        &parts,
        issuedAt: originDate.date
      )
    else {
      throw try parts.first.map { group throws(Error) in try .misplaced(group) } ?? .badFormat
    }
    parts.removeFirst()
    return period
  }

  /// Parses the remarks after `RMK`, or else those that ended the forecast.
  private static func parseRemarks(
    _ parts: inout [Substring],
    after forecast: TAFForecastParser.Forecast,
    grammar: TAFGrammar,
    issuedAt originDate: DateComponents
  ) -> (entries: [RemarkEntry], text: String)? {
    if grammar.allowsRemarks {
      return RemarksParser.takeSection(&parts, date: originDate, decoding: true)
    }
    guard let text = forecast.closingText else { return nil }
    return (RemarksParser.parse(text, date: originDate), text)
  }

  func parse(
    _ text: String,
    on referenceDate: Date?,
    as standard: ReportStandard
  ) throws(Error) -> TAF {
    try Self.parseSynchronously(text, on: referenceDate, as: standard)
  }
}
