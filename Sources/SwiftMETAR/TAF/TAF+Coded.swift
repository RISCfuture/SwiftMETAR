import Foundation

extension TAF: StandardCodedRepresentable {
  private static let missing = "NIL"
  private static let cancelled = "CNL"

  /**
   The canonical coded representation of this forecast, e.g.
   `"TAF KSFO 121720Z 1218/1324 09010KT P6SM FEW020 FM130200 05005KT ..."`.

   The body is regenerated from the forecast's components, in the order and
   spelling of its ``standard``; remarks are emitted verbatim from the stored
   `remarksString` values. Because some components have more than one valid coded
   spelling, this is a canonical form and may differ from the original ``text``.
   */
  public var codedString: String {
    (codedHeader + codedForecast + codedRemarks).joined(separator: " ")
  }

  private var codedHeader: [String] {
    let modifier = issuance == .routine ? [] : [issuance.rawValue]
    return ["TAF"] + modifier + [airportID, METAR.zuluTimestamp(originCalendarDate)]
  }

  private var codedForecast: [String] {
    switch status {
      case .active: codedGroups
      case .missing: [Self.missing]
      case .cancelled(let period): [Group.Period.range(period).codedString, Self.cancelled]
    }
  }

  /// The forecast groups and temperatures. Temperatures come before any changes in an
  /// ICAO forecast, and at the end of a US military one.
  private var codedGroups: [String] {
    let initialForecasts = groups.prefix(standard == .icao ? 1 : groups.count)
    let changes = groups.dropFirst(initialForecasts.count)
    return initialForecasts.map(\.codedString)
      + temperatures.map(\.codedString)
      + changes.map(\.codedString)
  }

  /// The remarks, which `RMK` only introduces in Canada.
  private var codedRemarks: [String] {
    guard let remarksString else { return [] }
    return standard == .canada ? ["RMK", remarksString] : [remarksString]
  }

  /**
   Parses a coded TAF. This is the synchronous decoding path used by `Codable`;
   unlike ``from(string:on:as:source:)`` it takes no reference date, so dates
   resolve against the current date.

   - Parameter coded: The coded TAF string.
   - Parameter standard: The standard the TAF is written to.
   - Throws: An ``Error`` if `coded` is not a valid TAF under `standard`.
   */
  public init(coded: String, as standard: ReportStandard) throws(Error) {
    self = try TAFParser.parseSynchronously(coded, as: standard)
  }
}

extension TAF.Group: StandardCodedRepresentable {
  private static let windshearConditionsIndicator = "WSCONDS"

  /// The canonical coded representation of this forecast group, beginning with
  /// its period (e.g. `"FM130200 05005KT P6SM SCT040"`), in the order and spelling
  /// of its ``standard``. It cannot be parsed again if the group has no elements, like
  /// that of a TAF that only says `AMD NOT SKED`, or if it is from ``TAF/during(_:)`` and
  /// combines elements that the standard does not allow in one group.
  public var codedString: String {
    let sky = ForecastSky(visibility: visibility, weather: weather, conditions: conditions)
      .codedGroups
    var groups = [period.codedString]
    if let wind { groups.append(wind.codedString) }
    groups += standard == .canada ? codedWindshear + sky : sky + codedAsh + codedWindshear
    groups += icing.map(\.codedString) + turbulence.map(\.codedString)
    if let altimeter { groups.append(altimeter.codedForecast) }
    if let remarksString { groups.append(remarksString) }
    return groups.joined(separator: " ")
  }

  private var codedAsh: [String] { volcanicAsh.map { [$0.codedString] } ?? [] }

  private var codedWindshear: [String] {
    if let windshear { return [windshear.codedString] }
    return windshearConditions ? [Self.windshearConditionsIndicator] : []
  }

  /**
   Parses a coded TAF forecast group, e.g. `"FM130200 05005KT P6SM SCT040"`.
   This is the synchronous decoding path used by `Codable`; it takes no reference
   date, so dates resolve against the current date.

   - Parameter coded: The coded group string.
   - Parameter standard: The standard the group is written to.
   - Throws: An ``Error`` if `coded` is not a valid forecast group under `standard`.
   */
  public init(coded: String, as standard: ReportStandard) throws(Error) {
    self = try TAFParser.parseGroup(coded, as: standard)
  }
}

extension Altimeter {
  private static let forecastDigits = 3..<7

  /// The setting as military TAFs write it, in inches of mercury (`QNH2992INS`).
  fileprivate var codedForecast: String {
    let inches = measurement.converted(to: .inchesOfMercury).value
    return unsafe String(format: "QNH%04dINS", Int((inches * 100).rounded()))
  }

  /// Parses a setting as military TAFs write it.
  init(codedForecast coded: String) throws(Error) {
    let digits = coded.dropFirst(Self.forecastDigits.lowerBound).prefix(Self.forecastDigits.count)
    guard let value = UInt16(digits) else { throw Error.invalidAltimeter(coded) }
    self = .inHg(value)
  }
}

extension TAF.Temperature {

  /// The canonical coded representation of this forecast temperature, e.g.
  /// `"TX17/2419Z"` (maximum) or `"TNM04/2509Z"` (minimum). A temperature forecast for
  /// hour 24 (`TX07/2424Z`) is written for hour 00 of the next day (`TX07/2500Z`).
  public var codedString: String {
    let letter = type == .minimum ? "N" : "X"
    let coded = CodedTemperature(value, isMinusZero: isMinusZero).codedString
    let dayHour = unsafe String(format: "%02d%02d", time.day ?? 0, time.hour ?? 0)
    return "T\(letter)\(coded)/\(dayHour)Z"
  }
}
