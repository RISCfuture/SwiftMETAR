import Foundation

actor METARParser {
  static let shared = METARParser()

  nonisolated private static let visibilityParser = warmed(VisibilityParser())
  nonisolated private static let rvrParser = warmed(RVRParser())
  nonisolated private static let weatherParser = warmed(WeatherParser())
  nonisolated private static let conditionsParser = warmed(ConditionsParser())
  nonisolated private static let temperatureParser = warmed(METARTemperatureParser())
  nonisolated private static let altimeterParser = warmed(AltimeterParser())
  nonisolated private static let dateParser = warmed(DayHourMinuteParser())
  nonisolated private static let supplementaryParser = warmed(SupplementaryInformationParser())
  nonisolated private static let trendParser = warmed(TrendParser())

  private init() {}

  /// Parses a METAR synchronously off the actor, using the shared warmed parsers.
  /// Used by the synchronous `Codable` decode path.
  static func parseSynchronously(
    _ codedMETAR: String,
    on referenceDate: Date? = nil,
    lenientRemarks: Bool = false
  ) throws(Error) -> METAR {
    let remarkParsers = RemarksParser.sharedParsers
    func parseRemarks(
      _ parts: inout [Substring],
      _ date: DateComponents
    ) throws(Error) -> ([RemarkEntry], String?) {
      try RemarksParser.parse(
        &parts,
        using: remarkParsers,
        date: date,
        lenientRemarks: lenientRemarks
      )
    }

    return try assemble(codedMETAR, referenceDate: referenceDate, parseRemarks: parseRemarks)
  }

  /// The isolation-free parsing core, shared by the async and synchronous paths.
  /// It matches against the shared warmed component-parser singletons; only
  /// `parseRemarks` differs between callers.
  private static func assemble(
    _ codedMETAR: String,
    referenceDate: Date?,
    parseRemarks: (_ parts: inout [Substring], _ date: DateComponents) throws(Error) -> (
      [RemarkEntry], String?
    )
  ) throws(Error) -> METAR {
    var parts = codedMETAR.split(separator: .whitespacesAndNewlines)
    let issuance = try parseIssuance(&parts)
    var isCorrected = consumeCorrection(&parts)
    let stationID = try parseLocationID(&parts)
    let date = try dateParser.parse(&parts, referenceDate: referenceDate)
    let (observer, correctedInModifiers) = try parseModifiers(&parts)
    isCorrected = isCorrected || correctedInModifiers
    let wind = try orMissing(&parts, defaultValue: nil, WindParser.parse)

    let visibility: Visibility?
    let runwayViz: [RunwayVisibility]
    let weather: [Weather]?
    let conditions: [Condition]
    if parts.first == "CAVOK" {
      parts.removeFirst()
      visibility = .greaterThan(.meters(9999))
      runwayViz = []
      weather = []
      conditions = [.cavok]
    } else {
      visibility = try parseVisibility(&parts)
      runwayViz = try rvrParser.parse(&parts)
      weather = try orMissing(&parts, defaultValue: nil, weatherParser.parse)
      conditions = try orMissing(&parts, defaultValue: [], conditionsParser.parse)
    }
    let tempDewpoint = try orMissing(&parts, defaultValue: (nil, nil), temperatureParser.parse)
    let altimeter = try orMissing(&parts, defaultValue: nil, altimeterParser.parseMETAR)
    let supplementary = try supplementaryParser.parse(&parts)
    let colorState = METAR.ColorState.parse(&parts)
    let trends = try trendParser.parse(&parts, observedAt: date)
    let (remarks, remarksString) = try parseRemarks(&parts, date)

    return METAR(
      text: codedMETAR,
      issuance: issuance,
      stationID: stationID,
      calendarDate: date,
      observer: observer,
      isCorrected: isCorrected,
      wind: wind,
      visibility: visibility,
      runwayVisibility: runwayViz,
      weather: weather,
      conditions: conditions,
      temperature: tempDewpoint.0,
      dewpoint: tempDewpoint.1,
      altimeter: altimeter,
      recentWeather: supplementary.recentWeather,
      runwayWindshear: supplementary.runwayWindshear,
      seaSurface: supplementary.seaSurface,
      runwayStates: supplementary.runwayStates,
      colorState: colorState,
      trends: trends,
      remarks: remarks,
      remarksString: remarksString
    )
  }

  /// Parses one trend group with the shared trend parser, for `METAR.Trend.init(coded:)`.
  static func parseTrend(
    _ parts: inout [Substring],
    observedAt: DateComponents
  ) throws(Error) -> METAR.Trend? {
    try trendParser.parseTrend(&parts, observedAt: observedAt)
  }

  private static func parseIssuance(_ parts: inout [String.SubSequence]) throws(Error)
    -> METAR.Issuance
  {
    guard !parts.isEmpty else { throw Error.badFormat }

    let typeCode = String(parts[0])
    guard let type = METAR.Issuance(rawValue: typeCode) else {
      return .routine
    }
    parts.removeFirst()
    return type
  }

  private static func consumeCorrection(_ parts: inout [String.SubSequence]) -> Bool {
    guard parts.first == "COR" else { return false }
    parts.removeFirst()
    return true
  }

  /// Consumes the `COR` and `AUTO` modifiers that may follow the time, in either order.
  private static func parseModifiers(_ parts: inout [String.SubSequence]) throws(Error)
    -> (observer: METAR.Observer, isCorrected: Bool)
  {
    guard !parts.isEmpty else { throw Error.badFormat }

    var observer = METAR.Observer.human
    var isCorrected = false
    while let modifier = parts.first {
      switch modifier {
        case "AUTO": observer = .automated
        case "COR": isCorrected = true
        default: return (observer, isCorrected)
      }
      parts.removeFirst()
    }
    return (observer, isCorrected)
  }

  private static func parseVisibility(_ parts: inout [Substring]) throws(Error) -> Visibility? {
    if parts.first == "////" {
      parts.removeFirst()
      return nil
    }
    return try orMissing(&parts, defaultValue: nil, visibilityParser.parse)
  }

  private static func orMissing<T>(
    _ parts: inout [Substring],
    defaultValue: T,
    _ parser: (_ parts: inout [Substring]) throws(Error) -> T
  ) throws(Error) -> T {
    if parts.first == "M" {
      parts.removeFirst()
      return defaultValue
    }
    return try parser(&parts)
  }

  func parse(_ codedMETAR: String, on referenceDate: Date? = nil, lenientRemarks: Bool = false)
    throws(Error) -> METAR
  {
    func parseRemarks(
      _ parts: inout [Substring],
      _ date: DateComponents
    ) throws(Error) -> ([RemarkEntry], String?) {
      try RemarksParser.parse(
        &parts,
        using: RemarksParser.sharedParsers,
        date: date,
        lenientRemarks: lenientRemarks
      )
    }

    return try Self.assemble(
      codedMETAR,
      referenceDate: referenceDate,
      parseRemarks: parseRemarks
    )
  }
}
