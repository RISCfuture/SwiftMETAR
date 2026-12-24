public import Foundation

/**
 Terminal aerodrome forecasts (TAFs) are point forecasts of a 5-mile area around
 a forecast location. They are generated every 6 hours, and are valid for 24 or
 28 hours depending on the reporting station.

 A TAF object consists of an origin date, when it was originally reported, and
 one or more ``Group``s, each of which contains a valid period, and the weather
 that is forecasted during that valid period.
 */

public struct TAF: Sendable {

  /// The standard the TAF is written to.
  public let standard: ReportStandard

  /// The raw text of the TAF.
  public let text: String?

  /// The reason for this TAF's issuance.
  public let issuance: Issuance

  /// The reporting station ICAO code (typically an airport).
  public let airportID: String

  /// The components of the date that the forecast was generated.
  public let originCalendarDate: DateComponents

  /// Whether there is a forecast.
  public let status: Status

  /// The forecasted weather changes, and the valid periods for each forecast. Empty
  /// if the TAF is missing or cancelled.
  public let groups: [Group]

  /// The forecasted temperature changes and temperature extremes.
  public let temperatures: [Temperature]

  /// Additional remarks following the forecast. In a US TAF, which has no `RMK`, this
  /// is the note on amendments (`AMD NOT SKED`), or the text after the temperatures
  /// of a military forecast.
  public let remarks: [RemarkEntry]

  /// Raw remarks, before parsing
  public let remarksString: String?

  /// The date that the forecast was generated.
  public var originDate: Date { originCalendarDate.date! }

  /**
   Parse a TAF from its text. Only the forms that `standard` defines are accepted, in
   the order it gives them. The word `TAF` can be left out, and the text can end
   with `=`.

   - Parameter string: The TAF text.
   - Parameter date: TAF dates only include the day and hour. By default, the
                     month and year of issue are taken from the current date.
                     If you pass in a date here, its month and year will be
                     used. If that month is too short to have the day of
                     issue, the closest month that has it is used. Dates in
                     the forecast can be in the month after the TAF was
                     issued.
   - Parameter standard: The standard the TAF is written to, usually that of the
                         country that issued it.
   - Parameter source: Where the text was obtained.
   - Returns: The parsed TAF.
   - Throws: If a parsing error occurs. ``Error/unexpectedGroup(_:)`` names the
             first group that has no place in the forecast, and
             ``Error/missingGroup(_:)`` a required one that is absent.
   */
  public static func from(
    string: String,
    on date: Date? = nil,
    as standard: ReportStandard,
    source _: ReportSource = .original
  ) async throws(Error) -> Self {
    try await TAFParser.shared.parse(string, on: date, as: standard)
  }

  /**
   Parse TAFs from aviationweather.gov cache XML data (`tafs.cache.xml`). Each
   entry is parsed from its raw text, with dates resolved against its issue time.

   - Parameter data: The XML data.
   - Parameter standard: The standard the TAFs are written to. Entries written to
                         another standard fail.
   - Returns: An `AsyncStream` of ``XMLParseResult`` values, allowing callers
     to handle parse errors for individual entries. Failed entries include
     the raw TAF string. If the XML is malformed or cut off, the last result is
     a failure for that.
   */
  public static func from(
    xml data: Data,
    as standard: ReportStandard
  ) -> AsyncStream<XMLParseResult<Self>> {
    ReportXMLParser.TAFs.parse(data) { text, date throws(Error) in
      try TAFParser.parseSynchronously(text, on: date, as: standard)
    }
  }

  /**
   Generates a snapshot of the forecasted weather at a given time within the
   forecast period, as an aggregate ``Group``. It starts from the closest prior
   `FM` (from) entry, or the initial forecast, and adds these entries to it:

   1. `BECMG` entries whose period has ended, since what they forecast prevails
      until another `BECMG` or `FM` entry changes it.
   2. `BECMG`, `TEMPO` and `PROB` entries whose period includes the time, in the
      order they were written. The conditions of a `BECMG` entry are included from the
      start of its period, although the change can happen at any time within it.
      `TEMPO` and `PROB` entries are included regardless of probability.

   Each entry replaces only what it forecasts; no significant weather (`NSW`) clears
   earlier weather. In a US military TAF, wind shear also ends with the next `BECMG`
   entry.

   The result can combine elements that the standard does not allow in one group, such as
   `NSW` in an `FM` group. Its ``Group/codedString`` then does not parse, so it cannot be
   decoded after being encoded. Encode the TAF and the date instead.

   - Parameter date: The date to generate aggregate weather for.
   - Returns: The aggregate weather at that time, or `nil` if `date` is
              outside the forecast period, or if the TAF is missing or
              cancelled.
   */
  public func during(_ date: Date) -> Group? {
    guard covers(date) else { return nil }

    let period = Group.Period.from(zuluCal.dateComponents(in: zulu, from: date))
    var combinedGroup = Group(standard: standard, period: period)

    let forecasts = selfContainedForecasts(at: date)
    let prevailing = forecasts.filter { $0.period.hasPrevailed(by: date) }
    let ongoing = forecasts.filter { $0.period.isOngoing(at: date) }
    for group in prevailing {
      if group.endsWindshear { combinedGroup.clearWindshear() }
      combinedGroup.overlay(group)
    }
    for group in ongoing { combinedGroup.overlay(group) }

    return combinedGroup
  }

  /// The self-contained part of the forecast that `date` is in: the initial forecast or
  /// the last `FM` group to have begun, and the groups after it.
  private func selfContainedForecasts(at date: Date) -> ArraySlice<Group> {
    let start = groups.lastIndex { group in
      guard case .from(let start) = group.period, let start = start.date else { return false }
      return start <= date
    }
    return groups[(start ?? groups.startIndex)...]
  }

  /**
   Returns `true` if the given date is within this TAF's forecast period.

   - Parameter date: A date.
   - Returns: Whether `date` is within the forecast period. A missing or cancelled
              TAF has none.
   */
  public func covers(_ date: Date) -> Bool {
    guard case .range(let period) = groups.first?.period else { return false }
    return period.contains(date)
  }

  /// Reasons for a TAF issuance.
  public enum Issuance: String, Codable, Sendable {

    /// Routine 6-hour issuance.
    case routine = ""

    /// Amended TAF with additional forecasts.
    case amended = "AMD"

    /// Correction of incorrect information.
    case corrected = "COR"
  }

  /// Whether a TAF has a forecast.
  public enum Status: Equatable, Sendable {

    /// The TAF has a forecast.
    case active

    /// The forecast is missing (`NIL`).
    case missing

    /**
     The forecast was cancelled (`CNL`).

     - Parameter period: The period that the cancelled forecast was valid for.
     */
    case cancelled(_ period: DateComponentsInterval)
  }

  /// A forecasted temperature value.
  public struct Temperature: Codable, Equatable, Sendable {

    /// Which temperature extreme this is.
    public let type: TemperatureType

    /// The temperature value, in °C.
    public let value: Int

    /// The temperature is below zero but rounds to it (`M00`), so ``value`` is 0.
    public let isMinusZero: Bool

    /// The start time of the forecasted temperature.
    public let time: DateComponents

    /// The temperature as a `Measurement`, which can be converted to other
    /// units.
    public var measurement: Measurement<UnitTemperature> {
      .init(value: Double(value), unit: .celsius)
    }

    init(type: TemperatureType, value: Int, isMinusZero: Bool = false, time: DateComponents) {
      self.type = type
      self.value = value
      self.isMinusZero = isMinusZero
      self.time = time
    }

    /// Temperature extreme types
    public enum TemperatureType: String, Codable, Sendable {

      /// Minimum temperature for the forecast period.
      case minimum = "N"

      /// Maximum temperature for the forecast period.
      case maximum = "X"
    }
  }

  /// A snapshot of weather conditions for a forecast period. Not all weather
  /// information need be supplied.
  public struct Group: Equatable, Sendable {

    /// The standard the forecast is written to.
    public let standard: ReportStandard

    /// The raw text of the Group.
    public var text: String?

    /// The period during which these forecasts are valid.
    public let period: Period

    /// The forecasted winds.
    public var wind: Wind?

    /// The forecasted visibility.
    public var visibility: Visibility?

    /// Any forecasted weather phenomena. An empty array means that no
    /// significant weather is forecasted (`NSW` or `CAVOK`); `nil` means the
    /// group does not mention weather.
    public var weather: [Weather]?

    /// Any forecasted cloud coverage, or other sky conditions. A `CAVOK`
    /// forecast is ``Condition/cavok`` alone.
    public var conditions = [Condition]()

    /// Any forecasted volcanic ash layer.
    public var volcanicAsh: VolcanicAsh?

    /// Any forecasted windshear.
    public var windshear: Windshear?

    /// If windshear conditions are present.
    public var windshearConditions = false

    /// Any forecasted icing conditions.
    public var icing = [Icing]()

    /// Any forecasted turbulence conditions.
    public var turbulence = [Turbulence]()

    /// Forecasted minimum altimeter setting.
    public var altimeter: Altimeter?

    /// Additional remarks following the forecast. Only military forecasts have
    /// them.
    public var remarks = [RemarkEntry]()

    /// Raw remarks, before parsing
    public var remarksString: String?

    /// Whether this change ends earlier wind shear without having to mention it. In US
    /// TAFs, of which only military ones have `BECMG`, wind shear prevails until the
    /// next `FM` or `BECMG` group (AFMAN 15-124, 1.3.9.2.2).
    fileprivate var endsWindshear: Bool { standard == .faa && period.kind == .becoming }

    fileprivate mutating func clearWindshear() {
      windshear = nil
      windshearConditions = false
    }

    /// Replaces the elements that `change` forecasts, keeping the others.
    mutating func overlay(_ change: Self) {
      if let wind = change.wind { self.wind = wind }
      if let visibility = change.visibility { self.visibility = visibility }
      if let weather = change.weather { self.weather = weather }
      if let volcanicAsh = change.volcanicAsh { self.volcanicAsh = volcanicAsh }
      if let windshear = change.windshear { self.windshear = windshear }
      if change.windshearConditions { windshearConditions = true }
      if !change.icing.isEmpty { icing = change.icing }
      if !change.turbulence.isEmpty { turbulence = change.turbulence }
      if let altimeter = change.altimeter { self.altimeter = altimeter }

      if !change.conditions.isEmpty {
        conditions = change.conditions
      } else if conditions == [.cavok], change.visibility != nil || change.weather != nil {
        // The change ends CAVOK's visibility or weather, but not its lack of significant clouds.
        conditions = [.noSignificantClouds]
      }
    }

    /// A valid period for a TAF or one of its groups.
    public enum Period: CodedRepresentable, Equatable, Sendable {

      /**
       Forecast is valid between two dates.

       - Parameter period: The valid period.
       */
      case range(_ period: DateComponentsInterval)

      /**
       Forecast is valid starting at a date.

       - Parameter from: The start date.
       */
      case from(_ from: DateComponents)

      /**
       Forecast is valid between two dates within a larger date range
       covered by a ``from(_:)`` entry.

       - Parameter period: The valid period.
       - Parameter probability: The probability of this forecast, if given
                                (`PROB30 TEMPO`).
       */
      case temporary(_ period: DateComponentsInterval, probability: Probability? = nil)

      /**
       Changing to this forecast within this time period. It prevails afterwards.

       - Parameter period: The valid period.
       */
      case becoming(_ period: DateComponentsInterval)

      /**
       Forecast has a probability of becoming valid between two dates.

       - Parameter probability: The probability of this forecast.
       - Parameter period: The valid period.
       */
      case probability(_ probability: Probability, period: DateComponentsInterval)

      /**
       The coded representation of this period, e.g. `"2515/2615"` for a range,
       `"FM261500"` for a `from`, `"TEMPO 2515/2615"`, `"BECMG 2515/2615"`,
       `"PROB30 2515/2615"`, or `"PROB30 TEMPO 2515/2615"`. Dates carry only day,
       hour, and (for `from`) minute; the month and year are not encoded. A
       period ending at midnight ends at hour 24 of the day before.
       */
      public var codedString: String {
        switch self {
          case .range(let period): Self.coded(period)
          case .from(let from): "FM\(Self.dayHourMinute(from))"
          case .temporary(let period, probability: nil): "TEMPO \(Self.coded(period))"
          case let .temporary(period, probability?):
            "\(Self.coded(probability)) TEMPO \(Self.coded(period))"
          case .becoming(let period): "BECMG \(Self.coded(period))"
          case let .probability(probability, period):
            "\(Self.coded(probability)) \(Self.coded(period))"
        }
      }

      /**
       Parses a coded forecast period, e.g. `"2515/2615"` or `"FM261500"`.

       Because no reference date is available, the resulting components carry the
       coded day and hour (and minute), in the month that puts them closest to the
       current date.

       - Parameter coded: The coded string.
       - Throws: ``Error/invalidPeriod(_:)`` if `coded` is not a valid period.
       */
      public init(coded: String) throws(Error) {
        var parts = coded.split(whereSeparator: \.isWhitespace)
        guard let period = try PeriodParser.shared.parse(&parts), parts.isEmpty else {
          throw Error.invalidPeriod(coded)
        }
        self = period
      }

      private static func coded(_ period: DateComponentsInterval) -> String {
        "\(dayHour(period.start))/\(endDayHour(period.end))"
      }

      private static func coded(_ probability: Probability) -> String {
        "PROB\(probability.rawValue)"
      }

      private static func endDayHour(_ components: DateComponents) -> String {
        guard components.hour == 0,
          let midnight = zuluCal.date(from: components),
          let previousDay = zuluCal.date(byAdding: .day, value: -1, to: midnight)
        else { return dayHour(components) }
        return unsafe String(format: "%02d24", zuluCal.component(.day, from: previousDay))
      }

      private static func dayHour(_ components: DateComponents) -> String {
        unsafe String(format: "%02d%02d", components.day ?? 0, components.hour ?? 0)
      }

      private static func dayHourMinute(_ components: DateComponents) -> String {
        unsafe String(
          format: "%02d%02d%02d",
          components.day ?? 0,
          components.hour ?? 0,
          components.minute ?? 0
        )
      }

      public static func == (lhs: Self, rhs: Self) -> Bool {
        switch lhs {
          case .range(let lhsPeriod):
            guard case .range(let rhsPeriod) = rhs else { return false }
            return lhsPeriod == rhsPeriod
          case .from(let lhsFrom):
            guard case .from(let rhsFrom) = rhs else { return false }
            return lhsFrom == rhsFrom
          case let .temporary(lhsPeriod, lhsProb):
            guard case let .temporary(rhsPeriod, rhsProb) = rhs else { return false }
            return lhsPeriod == rhsPeriod && lhsProb == rhsProb
          case .becoming(let lhsPeriod):
            guard case .becoming(let rhsPeriod) = rhs else { return false }
            return lhsPeriod == rhsPeriod
          case let .probability(lhsProb, lhsPeriod):
            guard case let .probability(rhsProb, rhsPeriod) = rhs else { return false }
            return lhsProb == rhsProb && lhsPeriod == rhsPeriod
        }
      }

      /// Whether this begins the prevailing conditions, or is a change to them that
      /// was complete, by `date`.
      fileprivate func hasPrevailed(by date: Date) -> Bool {
        switch self {
          case .range(let period): period.dateInterval.start <= date
          case .from(let start): start.date.map { $0 <= date } ?? false
          case .becoming(let period): period.dateInterval.end <= date
          case .temporary, .probability: false
        }
      }

      /// Whether this is a change that can be in effect at `date` without having
      /// replaced the prevailing conditions.
      fileprivate func isOngoing(at date: Date) -> Bool {
        switch self {
          case .range, .from: false
          case .becoming(let period): period.contains(date) && !hasPrevailed(by: date)
          case .temporary(let period, _), .probability(_, let period): period.contains(date)
        }
      }

      /// The probability of a forecast, as a percentage. No other values are
      /// forecasted.
      public enum Probability: UInt8, Codable, Sendable {

        /// A 30% probability (`PROB30`).
        case thirty = 30

        /// A 40% probability (`PROB40`).
        case forty = 40
      }
    }
  }
}
