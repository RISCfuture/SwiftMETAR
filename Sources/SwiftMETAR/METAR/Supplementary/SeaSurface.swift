public import Foundation

extension METAR {

  /// Sea-surface conditions reported by stations on coasts and offshore
  /// platforms (`W15/S2`, `W12/H75`).
  public struct SeaSurface: Equatable, Sendable {

    /// The sea-surface temperature, in degrees Celsius.
    public let temperature: Int8?

    /// The state of the sea.
    public let stateOfSea: StateOfSea?

    /// The significant wave height, in decimetres.
    public let significantWaveHeight: UInt16?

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
  private static let belowFreezing: Character = "M"
  private static let notObserved = "//"
  private static let maxHeightDigits = 3

  /**
   The coded representation of this report, e.g. `"W15/S2"`, `"WM01/S3"`, or
   `"W12/H75"`. Unobserved parts are written as slashes. A report with a state
   of sea is written with that state, otherwise with its wave height.
   */
  public var codedString: String {
    let report =
      if let stateOfSea {
        "\(Self.stateMarker)\(stateOfSea.rawValue)"
      } else if let significantWaveHeight {
        "\(Self.heightMarker)\(significantWaveHeight)"
      } else {
        Self.notObserved
      }
    return "\(Self.prefix)\(Self.coded(temperature: temperature))\(Self.separator)\(report)"
  }

  /**
   Parses a coded sea-surface group, e.g. `"W15/S2"` or `"W///H19"`.

   - Parameter coded: The coded group, which must contain exactly one report.
   - Throws: ``Error/badFormat`` if `coded` is not a single valid group.
   */
  public init(coded: String) throws(Error) {
    var parts = coded.split(whereSeparator: \.isWhitespace)
    guard let value = Self.parse(&parts), parts.isEmpty else { throw Error.badFormat }
    self = value
  }

  private init?(token: Substring) {
    guard token.first == Self.prefix else { return nil }
    var rest = token.dropFirst()

    let temperature: Int8?
    if rest.hasPrefix(Self.notObserved) {
      temperature = nil
      rest = rest.dropFirst(Self.notObserved.count)
    } else {
      let isNegative = rest.first == Self.belowFreezing
      let digits = rest.dropFirst(isNegative ? 1 : 0).prefix(2)
      guard digits.count == 2, digits.isASCIIDigits, let magnitude = Int8(digits) else {
        return nil
      }
      temperature = isNegative ? -magnitude : magnitude
      rest = rest.dropFirst((isNegative ? 1 : 0) + digits.count)
    }

    guard rest.first == Self.separator else { return nil }
    rest = rest.dropFirst()

    guard let (stateOfSea, significantWaveHeight) = Self.parse(report: rest) else { return nil }
    self.init(
      temperature: temperature,
      stateOfSea: stateOfSea,
      significantWaveHeight: significantWaveHeight
    )
  }

  /// Consumes a sea-surface group from the front of `parts`, if there is one.
  static func parse(_ parts: inout [Substring]) -> Self? {
    guard let token = parts.first, let value = Self(token: token) else { return nil }
    parts.removeFirst()
    return value
  }

  private static func parse(report: Substring) -> (StateOfSea?, UInt16?)? {
    if report == notObserved { return (nil, nil) }

    let value = report.dropFirst()
    switch report.first {
      case stateMarker:
        guard value.count == 1, value.isDigitsOrUnobserved else { return nil }
        return (UInt8(value).flatMap(StateOfSea.init(rawValue:)), nil)
      case heightMarker:
        guard (1...maxHeightDigits).contains(value.count), value.isDigitsOrUnobserved else {
          return nil
        }
        return (nil, UInt16(value))
      default:
        return nil
    }
  }

  private static func coded(temperature: Int8?) -> String {
    guard let temperature else { return notObserved }
    let magnitude = unsafe String(format: "%02d", abs(Int(temperature)))
    return temperature < 0 ? "\(belowFreezing)\(magnitude)" : magnitude
  }
}
