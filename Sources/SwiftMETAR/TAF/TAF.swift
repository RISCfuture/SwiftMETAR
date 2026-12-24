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

  /// The raw text of the TAF.
  public let text: String?

  /// The reason for this TAF's issuance.
  public let issuance: Issuance

  /// The reporting station ICAO code (typically an airport).
  public let airportID: String

  /// The components of the date that the forecast was generated. If `nil`,
  /// forecast generation date was not provided, and all group dates will be
  /// assumed to be relative to the current month and year.
  public let originCalendarDate: DateComponents?

  /// The forecasted weather changes, and the valid periods for each forecast.
  public let groups: [Group]

  /// The forecasted temperature changes and temperature extremes.
  public let temperatures: [Temperature]

  /// Additional remarks following the forecast.
  public let remarks: [RemarkEntry]

  /// Raw remarks, before parsing
  public let remarksString: String?

  /// The date that the forecast was generated.
  public var originDate: Date? {
    guard let originCalendarDate else { return nil }
    return originCalendarDate.date
  }

  /**
   Parse a TAF from its text.

   - Parameter string: The TAF text.
   - Parameter date: TAF dates only include the day and hour. By default, the
                     month and year are taken from the current date. If you
                     pass in a date here, its month and year will be used for
                     the TAF dates.
   - Returns: The parsed TAF.
   - Throws: If a parsing error occurs.
   */
  public static func from(string: String, on date: Date? = nil) async throws(Error) -> Self {
    return try await TAFParser.shared.parse(string, on: date)
  }

  /**
   Parse TAFs from aviationweather.gov cache XML data (`tafs.cache.xml`).

   XML parsing has broader error tolerance since values are pre-parsed into
   structured fields by the data source, but does not populate remarks,
   temperatures, or wind direction ranges.

   - Parameter data: The XML data.
   - Returns: An `AsyncStream` of ``XMLParseResult`` values, allowing callers
     to handle parse errors for individual entries. Failed entries include
     the raw TAF string for fallback to textual parsing.
   */
  public static func from(xml data: Data) -> AsyncStream<XMLParseResult<Self>> {
    AsyncStream { continuation in
      Task {
        let results = await TAFXMLParser.shared.parse(data: data)
        for result in results {
          continuation.yield(result)
        }
        continuation.finish()
      }
    }
  }

  /**
   Generates a snapshot of the forecasted weather at a given time within the
   forecast period. The closest prior `FM` (from) entry is combined with any
   subsequent `TEMPO` or `PROB` entries (regardless of probability) to create
   an aggregate ``Group``, which is returned. Each entry replaces only what it
   forecasts; no significant weather (`NSW`) clears earlier weather.

   - Parameter date: The date to generate aggregate weather for.
   - Returns: The aggregate weather at that time, or `nil` if `date` is
              outside the forecast period.
   */
  public func during(_ date: Date) -> Group? {
    guard covers(date) else { return nil }

    let components = zuluCal.dateComponents(in: zulu, from: date)
    var combinedGroup = Group(
      period: .from(components),
      wind: nil,
      visibility: nil,
      weather: nil,
      conditions: [],
      windshear: nil,
      windshearConditions: false,
      icing: [],
      turbulence: [],
      remarks: [],
      remarksString: nil
    )

    for group in groups {
      switch group.period {
        case .from(let from):
          guard let fromDate = zuluCal.date(from: from) else { continue }
          if date < fromDate { continue }
        case .range(let period), .probability(_, let period), .temporary(let period, _),
          .becoming(let period):
          if !period.contains(date) { continue }
      }
      // if we're still here, this period covers the date in question

      switch group.period {
        case .from:  // reset all the fields
          combinedGroup.wind = group.wind
          combinedGroup.visibility = group.visibility
          combinedGroup.weather = group.weather
          combinedGroup.conditions = group.conditions
          combinedGroup.windshear = group.windshear
        default:
          combinedGroup.overlay(group)
      }
    }

    return combinedGroup
  }

  /**
   Returns `true` if the given date is within this TAF's forecast period.

   - Parameter date: A date.
   - Returns: Whether `date` is within the forecast period.
   */
  public func covers(_ date: Date) -> Bool {
    guard !groups.isEmpty else { return false }

    guard case .range(let period) = groups[0].period else {
      preconditionFailure("TAF must start with group with range period")
    }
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

  /// A forecasted temperature value.
  public struct Temperature: Codable, Equatable, Sendable {

    /// Whether this is a forecasted temperature or temperature extreme.
    public let type: TemperatureType?

    /// The temperature value, in °C.
    public let value: Int

    /// The start time of the forecasted temperature.
    public let time: DateComponents

    /// The temperature as a `Measurement`, which can be converted to other
    /// units.
    public var measurement: Measurement<UnitTemperature> {
      .init(value: Double(value), unit: .celsius)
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
  public struct Group: Codable, Equatable, Sendable {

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
    public var conditions: [Condition]

    /// Any forecasted windshear.
    public var windshear: Windshear?

    /// If windshear conditions are present.
    public var windshearConditions: Bool

    /// Any forecasted icing conditions.
    public var icing: [Icing]

    /// Any forecasted turbulence conditions.
    public var turbulence: [Turbulence]

    /// Forecasted minimum altimeter setting.
    public var altimeter: Altimeter?

    /// Additional remarks following the forecast.
    public var remarks: [RemarkEntry]

    /// Raw remarks, before parsing
    public var remarksString: String?

    /// Replaces the elements that `change` forecasts, keeping the others.
    mutating func overlay(_ change: Self) {
      if let wind = change.wind { self.wind = wind }
      if let visibility = change.visibility { self.visibility = visibility }
      if let weather = change.weather { self.weather = weather }
      if let windshear = change.windshear { self.windshear = windshear }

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
       Changing to this forecast within this time period.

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
       coded day and hour (and minute) but resolve their month and year against
       the current date.

       - Parameter coded: The coded string.
       - Throws: ``Error/invalidPeriod(_:)`` if `coded` is not a valid period.
       */
      public init(coded: String) throws(Error) {
        var parts = coded.split(whereSeparator: \.isWhitespace)
        guard let period = try PeriodParser().parse(&parts), parts.isEmpty else {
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
