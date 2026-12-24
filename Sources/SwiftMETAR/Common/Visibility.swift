public import Foundation
public import NumberKit

/// A visibility report, made by a human or a transmissometer.
public enum Visibility: CodedRepresentable, Equatable, Sendable {

  /**
   Visibility is equal to this value.

   - Parameter value: The visibility value.
   */
  case equal(_ value: Value)

  /**
   Visibility is less than this value.

   - Parameter value: The visibility value.
   */
  case lessThan(_ value: Value)

  /**
   Visibility is greater than this value.

   - Parameter value: The visibility value.
   */
  case greaterThan(_ value: Value)

  /**
   Visibility is variable between these values.

   - Parameter low: The low value.
   - Parameter high: The high value.
   */
  indirect case variable(_ low: Self, _ high: Self)

  /// Visibility could not be observed (`////`).
  case notRecorded

  /// Values that are reported without a `P` when the visibility exceeds them.
  fileprivate static let unlimitedValues: [Value] = [.statuteMiles(10), .meters(9999)]

  /**
   The coded representation of this visibility, e.g. `"10SM"`, `"3/4SM"`,
   `"1 1/2SM"` (a whole number plus a fraction is a single value written with a
   space), `"1200FT"`, or `"0800"` (meters, as four digits). A range is prefixed
   with `M` for ``lessThan(_:)`` (e.g. `"M1/4SM"`) or `P` for ``greaterThan(_:)``
   (e.g. `"P6SM"`), except that `"10SM"` and `"9999"` alone mean at least that
   far. A ``variable(_:_:)`` visibility joins its two bounds with `V`, e.g.
   `"1000FTV1400FT"`. A ``notRecorded`` visibility is `"////"`.

   Canadian METARs write exactly 10 miles as `"10SM"` too. ``init(coded:)``, and so
   `Codable`, has no standard to tell the two apart and reads it as at least 10 miles.
   Encode the ``METAR`` to keep the difference.
   */
  public var codedString: String {
    switch self {
      case .equal(let value): value.codedString
      case .lessThan(let value): "M\(value.codedString)"
      case .greaterThan(let value) where Self.unlimitedValues.contains(value): value.codedString
      case .greaterThan(let value): "P\(value.codedString)"
      case let .variable(low, high): "\(low.codedString)V\(high.codedString)"
      case .notRecorded: "////"
    }
  }

  /**
   Parses a coded visibility group, e.g. `"10SM"`, `"M1/4SM"`, `"1 1/2SM"`,
   `"1200FT"`, `"3000"`, `"////"`, or a runway visual range that varies, like
   `"1000FTV1400FT"` or `"1000V1400FT"`.

   - Parameter coded: The coded visibility string.
   - Throws: ``Error/invalidVisibility(_:)`` if `coded` is not a valid
             visibility group.
   */
  public init(coded: String) throws(Error) {
    var parts = coded.split(whereSeparator: \.isWhitespace)
    guard let visibility = try VisibilityParser.shared.parse(&parts), parts.isEmpty else {
      throw Error.invalidVisibility(coded)
    }
    self = visibility
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch lhs {
      case .equal(let lhsValue):
        guard case .equal(let rhsValue) = rhs else { return false }
        return lhsValue == rhsValue
      case .lessThan(let lhsValue):
        guard case .lessThan(let rhsValue) = rhs else { return false }
        return lhsValue == rhsValue
      case .greaterThan(let lhsValue):
        guard case .greaterThan(let rhsValue) = rhs else { return false }
        return lhsValue == rhsValue
      case let .variable(lhsLow, lhsHigh):
        guard case let .variable(rhsLow, rhsHigh) = rhs else { return false }
        return lhsLow == rhsLow && lhsHigh == rhsHigh
      case .notRecorded:
        guard case .notRecorded = rhs else { return false }
        return true
    }
  }

  /// A distance as used in a visibility report.
  public enum Value: CodedRepresentable, Comparable, Sendable {

    /**
     A distance reported in statute miles, as a vulgar fraction (e.g. `"3/4SM"`).

     - Parameter value: distance, in statute miles.
     */
    case statuteMiles(_ value: Ratio)

    /**
     A distance reported in feet.

     - Parameter value: The distance, in feet.
     */
    case feet(_ value: UInt16)

    /**
     A distance reported in meters.

     - Parameter value: The distance, in meters.
     */
    case meters(_ value: UInt16)

    /// The distance expressed as a `Measurement`, which is convertible to
    /// other units.
    public var measurement: Measurement<UnitLength> {
      switch self {
        case .statuteMiles(let value): .init(value: value.doubleValue, unit: .miles)
        case .feet(let value): .init(value: Double(value), unit: .feet)
        case .meters(let value): .init(value: Double(value), unit: .meters)
      }
    }

    /**
     The coded representation of this distance, without any range prefix, e.g.
     `"10SM"`, `"3/4SM"`, `"1 1/2SM"`, `"0600FT"`, or `"0800"` for meters.
     */
    public var codedString: String {
      switch self {
        case .statuteMiles(let value): Self.coded(statuteMiles: value)
        case .feet(let value): "\(unsafe String(format: "%04d", value))FT"
        case .meters(let value): unsafe String(format: "%04d", value)
      }
    }

    /**
     Parses a coded distance, without any range prefix, e.g. `"10SM"`, `"3/4SM"`,
     `"1 1/2SM"`, `"1200FT"`, or `"3000"`.

     - Parameter coded: The coded distance string.
     - Throws: ``Error/invalidVisibility(_:)`` if `coded` is not a valid,
               unqualified distance.
     */
    public init(coded: String) throws(Error) {
      switch try Visibility(coded: coded) {
        case .equal(let value): self = value
        case .greaterThan(let value) where Visibility.unlimitedValues.contains(value): self = value
        default: throw Error.invalidVisibility(coded)
      }
    }

    private static func coded(statuteMiles ratio: Ratio) -> String {
      let whole = ratio.numerator / ratio.denominator
      let remainder = ratio.numerator % ratio.denominator
      let body =
        if remainder == 0 {
          "\(whole)"
        } else if whole == 0 {
          "\(ratio.numerator)/\(ratio.denominator)"
        } else {
          "\(whole) \(remainder)/\(ratio.denominator)"
        }
      return "\(body)SM"
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
      return lhs.measurement == rhs.measurement
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
      return lhs.measurement < rhs.measurement
    }
  }
}
