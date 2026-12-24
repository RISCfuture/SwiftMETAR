import Foundation

extension METAR: StandardCodedRepresentable {
  private static let weatherNotObserved = "//"
  private static let temperatureNotObserved = "//"
  private static let altimeterNotObserved = "Q////"
  private static let missing = "NIL"

  /**
   The canonical coded representation of this observation, e.g.
   `"METAR KSFO 121953Z 03015KT 10SM FEW020 18/12 A2992 RMK AO2"`.

   The body is regenerated from the observation's components, in the order and
   spelling of its ``standard``; the remarks section is emitted verbatim from
   ``remarksString`` (parsed remark values are not re-serialized). Because some
   groups have more than one valid spelling, this is a canonical form and may
   differ from the original ``text``. An `RMK` without any remarks is left out.
   */
  public var codedString: String {
    let groups = codedHeader + (isMissing ? [Self.missing] : codedBody)
    return groups.joined(separator: " ")
  }

  private var codedHeader: [String] {
    let identification = [stationID, Self.zuluTimestamp(calendarDate)]
    let automated = observer == .automated ? [observer.rawValue] : []
    let correction = isCorrected ? [correctionLetter.map { "CC\($0)" } ?? "COR"] : []

    return [issuance.rawValue]
      + (standard == .icao
        ? correction + identification + automated
        : identification + automated + correction)
  }

  private var codedBody: [String] {
    var groups = [String]()
    if let wind { groups.append(wind.codedString) }
    groups.append(contentsOf: codedSky)
    groups.append(contentsOf: [codedTemperatures, codedAltimeter].compactMap(\.self))
    groups.append(contentsOf: codedSupplementaryInformation)
    groups.append(contentsOf: trends.map(\.codedString))
    if let remarksString { groups.append("RMK \(remarksString)") }
    return groups
  }

  private var codedSky: [String] {
    if conditions.contains(.cavok) { return [Condition.cavok.codedString] }

    return [visibility?.codedString, minimumVisibility?.codedString].compactMap(\.self)
      + runwayVisibility.map(\.codedString)
      + (weather?.map(\.codedString) ?? [Self.weatherNotObserved])
      + conditions.map(\.codedString)
  }

  /// The temperature and dew point. Both must be given in an ICAO report, so
  /// slashes replace a missing one; elsewhere a missing dew point leaves only the
  /// slash before it.
  private var codedTemperatures: String? {
    let temperature = temperature.map {
      CodedTemperature($0, isMinusZero: isTemperatureMinusZero).codedString
    }
    let dewpoint = dewpoint.map {
      CodedTemperature($0, isMinusZero: isDewpointMinusZero).codedString
    }
    if standard == .icao {
      return [temperature, dewpoint].map { $0 ?? Self.temperatureNotObserved }
        .joined(separator: "/")
    }
    return temperature.map { "\($0)/\(dewpoint ?? "")" }
  }

  private var codedAltimeter: String? {
    altimeter?.codedString ?? (standard == .icao ? Self.altimeterNotObserved : nil)
  }

  private var codedSupplementaryInformation: [String] {
    (recentWeather?.map(\.codedString) ?? [Self.weatherNotObserved]).map { "RE\($0)" }
      + runwayWindshear.map { $0.codedString(as: standard) }
      + (seaSurface.map { [$0.codedString] } ?? [])
      + runwayStates.map(\.codedString)
  }

  /**
   Parses a coded METAR, e.g.
   `"METAR KSFO 121953Z 03015KT 10SM FEW020 18/12 A2992 RMK AO2"`. This is the
   synchronous decoding path used by `Codable`; unlike
   ``from(string:on:as:source:)`` it takes no reference date, so dates resolve
   against the current date.

   - Parameter coded: The coded METAR string.
   - Parameter standard: The standard the METAR is written to.
   - Throws: An ``Error`` if `coded` is not a valid METAR under `standard`.
   */
  public init(coded: String, as standard: ReportStandard) throws(Error) {
    self = try METARParser.parseSynchronously(coded, as: standard)
  }

  static func zuluTimestamp(_ components: DateComponents) -> String {
    unsafe String(
      format: "%02d%02d%02dZ",
      components.day ?? 0,
      components.hour ?? 0,
      components.minute ?? 0
    )
  }
}
