public import Foundation

extension METAR {

  /// Sea-surface conditions reported by stations on coasts and offshore
  /// platforms (`W15/S2`, `W12/H75`).
  public struct SeaSurface: Equatable, Sendable {

    /// The sea-surface temperature, in degrees Celsius.
    public let temperature: Int8?

    /// The temperature is below zero but rounds to it (`M00`), so ``temperature`` is 0.
    public let isTemperatureMinusZero: Bool

    /// The state of the sea.
    public let stateOfSea: StateOfSea?

    /// The significant wave height, in decimetres.
    public let significantWaveHeight: UInt16?

    /// Whether the report has a place for a wave height rather than for a state of
    /// the sea. If neither was observed, this tells `W15/H///` from `W15/S/`.
    let reportsWaveHeight: Bool

    /// The sea-surface temperature as a `Measurement`, which can be converted
    /// to other units.
    public var temperatureMeasurement: Measurement<UnitTemperature>? {
      temperature.map { .init(value: Double($0), unit: .celsius) }
    }

    /// The significant wave height as a `Measurement`, which can be converted
    /// to other units.
    public var significantWaveHeightMeasurement: Measurement<UnitLength>? {
      significantWaveHeight.map { .init(value: Double($0), unit: .decimeters) }
    }

    init(
      temperature: Int8?,
      isTemperatureMinusZero: Bool = false,
      stateOfSea: StateOfSea?,
      significantWaveHeight: UInt16?,
      reportsWaveHeight: Bool? = nil
    ) {
      self.temperature = temperature
      self.isTemperatureMinusZero = isTemperatureMinusZero
      self.stateOfSea = stateOfSea
      self.significantWaveHeight = significantWaveHeight
      self.reportsWaveHeight = reportsWaveHeight ?? (significantWaveHeight != nil)
    }

    /// The state of the sea, per WMO code table 3700.
    public enum StateOfSea: UInt8, Codable, Sendable {

      /// Calm, with a glassy surface (code 0).
      case calmGlassy = 0

      /// Calm, with a rippled surface (code 1).
      case calmRippled = 1

      /// Smooth (code 2).
      case smooth = 2

      /// Slight (code 3).
      case slight = 3

      /// Moderate (code 4).
      case moderate = 4

      /// Rough (code 5).
      case rough = 5

      /// Very rough (code 6).
      case veryRough = 6

      /// High (code 7).
      case high = 7

      /// Very high (code 8).
      case veryHigh = 8

      /// Phenomenal (code 9).
      case phenomenal = 9
    }
  }
}

extension METAR.SeaSurface: CodedRepresentable {
  private static let prefix: Character = "W"
  private static let separator: Character = "/"
  private static let stateMarker: Character = "S"
  private static let heightMarker: Character = "H"
  private static let temperatureNotObserved = "//"
  private static let stateNotObserved = "/"
  private static let heightNotObserved = "///"
  private static let maxHeightDigits = 3

  /**
   The coded representation of this report, e.g. `"W15/S2"`, `"WM01/S3"`, or
   `"W12/H75"`. Unobserved parts are written as slashes, e.g. `"W///S4"` or
   `"W12/H///"`.
   */
  public var codedString: String {
    let report =
      if reportsWaveHeight {
        "\(Self.heightMarker)\(significantWaveHeight.map { "\($0)" } ?? Self.heightNotObserved)"
      } else {
        "\(Self.stateMarker)\(stateOfSea.map { "\($0.rawValue)" } ?? Self.stateNotObserved)"
      }
    let temperature = temperature.map {
      CodedTemperature($0, isMinusZero: isTemperatureMinusZero).codedString
    }
    return
      "\(Self.prefix)\(temperature ?? Self.temperatureNotObserved)\(Self.separator)\(report)"
  }

  /**
   Parses a coded sea-surface group, e.g. `"W15/S2"` or `"W///H19"`.

   - Parameter coded: The coded group, which must contain exactly one report.
   - Throws: ``Error/badFormat`` if `coded` is not a single valid group.
   */
  public init(coded: String) throws(Error) {
    guard let value = Self(token: coded[...]) else { throw Error.badFormat }
    self = value
  }

  private init?(token: Substring) {
    guard token.first == Self.prefix else { return nil }
    var rest = token.dropFirst()

    let temperatureCode =
      rest.hasPrefix(Self.temperatureNotObserved)
      ? rest.prefix(Self.temperatureNotObserved.count) : rest.prefix { $0 != Self.separator }
    let temperature = CodedTemperature(temperatureCode)
    guard temperature != nil || temperatureCode == Self.temperatureNotObserved else { return nil }
    rest = rest.dropFirst(temperatureCode.count)

    guard rest.first == Self.separator else { return nil }
    rest = rest.dropFirst()

    let value = rest.dropFirst()
    switch rest.first {
      case Self.stateMarker:
        guard value == Self.stateNotObserved || (value.count == 1 && value.isASCIIDigits) else {
          return nil
        }
        self.init(
          temperature: temperature?.int8,
          isTemperatureMinusZero: temperature?.isMinusZero ?? false,
          stateOfSea: UInt8(value).flatMap(StateOfSea.init(rawValue:)),
          significantWaveHeight: nil
        )
      case Self.heightMarker:
        guard
          value == Self.heightNotObserved
            || (value.count <= Self.maxHeightDigits && value.isASCIIDigits)
        else { return nil }
        self.init(
          temperature: temperature?.int8,
          isTemperatureMinusZero: temperature?.isMinusZero ?? false,
          stateOfSea: nil,
          significantWaveHeight: UInt16(value),
          reportsWaveHeight: true
        )
      default:
        return nil
    }
  }
}
