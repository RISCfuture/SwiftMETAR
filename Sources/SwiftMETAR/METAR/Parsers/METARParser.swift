import Foundation
import NumberKit

/// Parses METARs strictly under the rules of a ``ReportStandard``: groups are
/// taken in the standard's order, and one that has no place in it is an error.
actor METARParser {
  static let shared = METARParser()

  private static let correctionLetter = GroupPattern(#/CC[A-Z]/#)

  private static let correction: Substring = "COR"
  private static let automated: Substring = "AUTO"
  private static let missing: Substring = "NIL"
  private static let CAVOK: Substring = "CAVOK"
  private static let weatherNotObserved: Substring = "//"
  private static let altimeterNotObserved = "Q////"

  private static let tenMiles = Visibility.Value.statuteMiles(10)
  private static let atLeastTenMiles = Visibility.greaterThan(tenMiles)

  private init() {}

  /// Parses a METAR synchronously, off the actor.
  static func parseSynchronously(
    _ text: String,
    on referenceDate: Date? = nil,
    as standard: ReportStandard,
    source: ReportSource = .original
  ) throws(Error) -> METAR {
    let grammar = standard.grammar.metar
    var parts = ReportText.groups(of: text)
    if standard == .icao, source == .aviationWeatherCenter { restoreCorrection(&parts) }

    let issuance = parseIssuance(&parts)
    let header = try parseHeader(&parts, grammar: grammar, referenceDate: referenceDate)
    let body =
      header.isMissing
      ? .missing : try parseBody(&parts, grammar: grammar, observedAt: header.date)
    if let group = parts.first { throw try Error.misplaced(group) }
    if grammar.requiresEveryElement, !header.isMissing, let group = body.absentGroup {
      throw .missingGroup(group)
    }

    return METAR(
      standard: standard,
      text: text,
      issuance: issuance,
      stationID: header.stationID,
      calendarDate: header.date,
      isMissing: header.isMissing,
      observer: header.observer,
      isCorrected: header.isCorrected,
      correctionLetter: header.correctionLetter,
      wind: body.wind,
      visibility: body.sky.visibility,
      minimumVisibility: body.sky.minimumVisibility,
      runwayVisibility: body.sky.runwayVisibility,
      weather: body.sky.weather,
      conditions: body.sky.conditions,
      temperature: body.temperature?.int8,
      isTemperatureMinusZero: body.temperature?.isMinusZero ?? false,
      dewpoint: body.dewpoint?.int8,
      isDewpointMinusZero: body.dewpoint?.isMinusZero ?? false,
      altimeter: body.altimeter,
      recentWeather: body.supplementary.recentWeather,
      runwayWindshear: body.supplementary.runwayWindshear,
      seaSurface: body.supplementary.seaSurface,
      runwayStates: body.supplementary.runwayStates,
      trends: body.trends,
      remarks: body.remarks,
      remarksString: body.remarksString
    )
  }

  /// Moves a `COR` that follows the time back before the station.
  private static func restoreCorrection(_ parts: inout [Substring]) {
    let stationIndex = parts.first.map(String.init).flatMap(METAR.Issuance.init) == nil ? 0 : 1
    let correctionIndex = stationIndex + 2
    guard parts.indices.contains(correctionIndex), parts[correctionIndex] == correction,
      parts[stationIndex] != correction
    else { return }
    parts.insert(parts.remove(at: correctionIndex), at: stationIndex)
  }

  private static func parseIssuance(_ parts: inout [Substring]) -> METAR.Issuance {
    guard let issuance = parts.first.map(String.init).flatMap(METAR.Issuance.init) else {
      return .routine
    }
    parts.removeFirst()
    return issuance
  }

  private static func parseHeader(
    _ parts: inout [Substring],
    grammar: METARGrammar,
    referenceDate: Date?
  ) throws(Error) -> Header {
    var isCorrected = grammar.correction == .beforeStation && parts.take(correction)
    guard let stationID = try grammar.stationID.take(&parts) else {
      throw try parts.first.map { group throws(Error) in try .misplaced(group) } ?? .badFormat
    }
    let date = try ReportTimestamp.take(&parts, referenceDate: referenceDate)
    let isMissing = grammar.allowsMissing && parts.take(missing)
    let isAutomated = !isMissing && parts.take(automated)
    if grammar.correction == .inPlaceOfAutomated, !isAutomated {
      isCorrected = parts.take(correction)
    }
    let letter =
      grammar.correction == .lettered
      ? try correctionLetter.take(&parts).map { String($0.suffix(1)) } : nil

    return .init(
      stationID: stationID,
      date: date,
      isMissing: isMissing,
      observer: isAutomated ? .automated : .human,
      isCorrected: isCorrected || letter != nil,
      correctionLetter: letter
    )
  }

  private static func parseBody(
    _ parts: inout [Substring],
    grammar: METARGrammar,
    observedAt date: DateComponents
  ) throws(Error) -> Body {
    let wind = try grammar.wind.take(&parts).map(Wind.init(coded:))
    let sky = try parseSky(&parts, grammar: grammar)
    let temperatures = try grammar.temperatures.take(&parts).map(METARTemperatureParser.parse)
    let altimeterGroup = try grammar.altimeter.take(&parts)
    let supplementary = try SupplementaryInformation(&parts, grammar: grammar)
    let trends =
      if let trend = grammar.trend {
        try TrendParser(grammar: trend, observedAt: date).parse(&parts)
      } else {
        [METAR.Trend]()
      }
    let remarks = RemarksParser.takeSection(
      &parts,
      date: date,
      decoding: grammar.decodesRemarks
    )

    return .init(
      wind: wind,
      sky: sky,
      temperature: temperatures?.temperature,
      dewpoint: temperatures?.dewpoint,
      altimeter: try parseAltimeter(altimeterGroup),
      supplementary: supplementary,
      trends: trends,
      remarks: remarks?.entries ?? [],
      remarksString: remarks?.text,
      absentGroup: absentGroup(
        wind: wind,
        sky: sky,
        hasTemperatures: temperatures != nil,
        hasAltimeter: altimeterGroup != nil
      )
    )
  }

  private static func parseSky(
    _ parts: inout [Substring],
    grammar: METARGrammar
  ) throws(Error) -> Sky {
    if grammar.allowsCAVOK, parts.take(CAVOK) { return .cavok }

    let visibility = try parseVisibility(&parts, grammar: grammar)
    return .init(
      visibility: visibility,
      minimumVisibility: visibility == nil
        ? nil
        : try grammar.minimumVisibility?.take(&parts).map(DirectionalVisibility.init(coded:)),
      runwayVisibility: try grammar.runwayVisibility
        .takeAll(&parts, limit: grammar.maxRunwayVisibilities ?? .max)
        .map(RunwayVisibility.init(coded:)),
      weather: grammar.weather.allowsNotObserved && parts.take(weatherNotObserved)
        ? nil : try grammar.weather.take(&parts),
      conditions: try grammar.sky.take(&parts)
    )
  }

  private static func parseVisibility(
    _ parts: inout [Substring],
    grammar: METARGrammar
  ) throws(Error) -> Visibility? {
    let visibility = try grammar.visibility.take(&parts).map(Visibility.init(coded:))
    guard grammar.reportsVisibilityBeyondTenMiles, visibility == atLeastTenMiles else {
      return visibility
    }
    return .equal(tenMiles)
  }

  private static func parseAltimeter(_ group: String?) throws(Error) -> Altimeter? {
    guard let group, group != altimeterNotObserved else { return nil }
    return try Altimeter(coded: group)
  }

  /// The first of the main elements of an observation that has no group, not even
  /// one of slashes.
  private static func absentGroup(
    wind: Wind?,
    sky: Sky,
    hasTemperatures: Bool,
    hasAltimeter: Bool
  ) -> Error.RequiredGroup? {
    if wind == nil { return .wind }
    if sky.visibility == nil { return .visibility }
    if sky.conditions.isEmpty { return .clouds }
    if !hasTemperatures { return .temperature }
    return hasAltimeter ? nil : .altimeter
  }

  func parse(
    _ text: String,
    on referenceDate: Date?,
    as standard: ReportStandard,
    source: ReportSource
  ) throws(Error) -> METAR {
    try Self.parseSynchronously(text, on: referenceDate, as: standard, source: source)
  }

  /// What identifies a report, through its `AUTO` and correction modifiers.
  private struct Header {
    let stationID: String
    let date: DateComponents
    let isMissing: Bool
    let observer: METAR.Observer
    let isCorrected: Bool
    let correctionLetter: String?
  }

  /// The observation, after the header.
  private struct Body {

    /// The body of a report that says nothing was observed.
    static let missing = Self()

    var wind: Wind?
    var sky = Sky()
    var temperature: CodedTemperature?
    var dewpoint: CodedTemperature?
    var altimeter: Altimeter?
    var supplementary = SupplementaryInformation()
    var trends = [METAR.Trend]()
    var remarks = [RemarkEntry]()
    var remarksString: String?
    var absentGroup: Error.RequiredGroup?
  }

  /// The groups that `CAVOK` replaces.
  private struct Sky {
    static let cavok = Self(
      visibility: .greaterThan(.meters(9999)),
      weather: [],
      conditions: [.cavok]
    )

    var visibility: Visibility?
    var minimumVisibility: DirectionalVisibility?
    var runwayVisibility = [RunwayVisibility]()
    var weather: [Weather]?
    var conditions = [Condition]()
  }
}
