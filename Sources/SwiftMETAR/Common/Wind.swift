public import Foundation

/// A report on the condition and strength of the winds.
public enum Wind: CodedRepresentable, Equatable, Sendable {

  /**
   No winds detected, or variable winds with speed under 3 knots. Calm winds are
   equal whatever their unit.

   - Parameter unit: The unit a speed would have been reported in.
   */
  case calm(unit: Speed.Unit = .knots)

  /**
   Wind direction is variable.

   - Parameter speed: The average wind speed.
   - Parameter headingRange: The range of headings the wind is coming from.
   - Parameter gust: The highest wind speed, when wind speed varies
                     significantly.
   */
  case variable(speed: Speed, headingRange: (UInt16, UInt16)? = nil, gust: Speed? = nil)

  /**
   Wind has a definite heading and speed.

   - Parameter heading: The direction the wind is coming from, referenced from
                        true north.
   - Parameter speed: The average wind speed.
   - Parameter gust: The highest wind speed, when wind speed varies
                     significantly.
   */
  case direction(_ heading: UInt16, speed: Speed, gust: Speed? = nil)

  /**
   Wind has a definite heading range and speed.

   - Parameter heading: The average direction the wind is coming from,
                        referenced from true north.
   - Parameter headingRange: The range of headings the wind is coming from.
   - Parameter speed: The average wind speed.
   - Parameter gust: The highest wind speed, when wind speed varies
                     significantly.
   */
  case directionRange(
    _ heading: UInt16,
    headingRange: (UInt16, UInt16),
    speed: Speed,
    gust: Speed? = nil
  )

  /**
   Wind direction could not be observed (`///05KT`).

   - Parameter speed: The average wind speed.
   - Parameter gust: The highest wind speed, when wind speed varies
                     significantly.
   */
  case unknownDirection(speed: Speed, gust: Speed? = nil)

  /**
   Wind speed could not be observed (`240//KT`, `/////KT`).

   - Parameter direction: The direction the wind is coming from, or `nil` if it
                          could not be observed either.
   - Parameter unit: The unit the speed would have been reported in.
   */
  case unknownSpeed(_ direction: Direction?, unit: Speed.Unit)

  private static let unobservedDirection = "///"
  private static let unobservedSpeed = "//"

  /**
   The coded representation of these winds, e.g. `"03015KT"`, `"03015G25KT"`,
   `"VRB02KT"`, `"VRB20G35KT"`, or `"00000KT"` for calm (`"00000MPS"` in meters per
   second). Direction ranges append the variable group as a second token, e.g.
   `"28025G37KT 250V310"`. Whatever could not be observed is emitted as slashes,
   e.g. `"///05KT"` or `"240//KT"`.
   */
  public var codedString: String {
    switch self {
      case .calm(let unit):
        return "00000\(unit.rawValue)"
      case let .variable(speed, headingRange, gust):
        let base =
          "\(Direction.variable.code)\(Self.speedGroup(speed, gust: gust))\(speed.unitCode)"
        guard let headingRange else { return base }
        return "\(base) \(Self.heading(headingRange.0))V\(Self.heading(headingRange.1))"
      case let .direction(heading, speed, gust):
        return "\(Self.heading(heading))\(Self.speedGroup(speed, gust: gust))\(speed.unitCode)"
      case let .directionRange(heading, headingRange, speed, gust):
        let base = "\(Self.heading(heading))\(Self.speedGroup(speed, gust: gust))\(speed.unitCode)"
        return "\(base) \(Self.heading(headingRange.0))V\(Self.heading(headingRange.1))"
      case let .unknownDirection(speed, gust):
        return
          "\(Self.unobservedDirection)\(Self.speedGroup(speed, gust: gust))\(speed.unitCode)"
      case let .unknownSpeed(direction, unit):
        return
          "\(direction?.code ?? Self.unobservedDirection)\(Self.unobservedSpeed)\(unit.rawValue)"
    }
  }

  /**
   Parses coded winds, e.g. `"03015G25KT"` or `"28025KT 250V310"`.

   - Parameter coded: The coded string.
   - Throws: ``Error/invalidWinds(_:)`` if `coded` is not valid.
   */
  public init(coded: String) throws(Error) {
    var parts = coded.split(whereSeparator: \.isWhitespace)
    guard let wind = try WindParser.parse(&parts), parts.isEmpty else {
      throw Error.invalidWinds(coded)
    }
    self = wind
  }

  private static func heading(_ value: UInt16) -> String {
    unsafe String(format: "%03d", value)
  }

  private static func speedGroup(_ speed: Speed, gust: Speed?) -> String {
    guard let gust else { return speed.speedDigits }
    return "\(speed.speedDigits)G\(gust.speedDigits)"
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch lhs {
      case .calm:
        if case .calm = rhs { return true }
        return false
      case let .variable(lhsSpeed, lhsRange, lhsGust):
        guard case let .variable(rhsSpeed, rhsRange, rhsGust) = rhs else { return false }
        return lhsRange?.0 == rhsRange?.0 && lhsRange?.1 == rhsRange?.1 && lhsSpeed == rhsSpeed
          && lhsGust == rhsGust
      case let .direction(lhsHeading, lhsSpeed, lhsGust):
        guard case let .direction(rhsHeading, rhsSpeed, rhsGust) = rhs else { return false }
        return lhsHeading == rhsHeading && lhsSpeed == rhsSpeed && lhsGust == rhsGust
      case let .directionRange(lhsHeading, lhsRange, lhsSpeed, lhsGust):
        guard case let .directionRange(rhsHeading, rhsRange, rhsSpeed, rhsGust) = rhs
        else { return false }
        return lhsHeading == rhsHeading && lhsRange == rhsRange && lhsSpeed == rhsSpeed
          && lhsGust == rhsGust
      case let .unknownDirection(lhsSpeed, lhsGust):
        guard case let .unknownDirection(rhsSpeed, rhsGust) = rhs else { return false }
        return lhsSpeed == rhsSpeed && lhsGust == rhsGust
      case let .unknownSpeed(lhsDirection, lhsUnit):
        guard case let .unknownSpeed(rhsDirection, rhsUnit) = rhs else { return false }
        return lhsDirection == rhsDirection && lhsUnit == rhsUnit
    }
  }

  /// A wind direction.
  public enum Direction: Equatable, Sendable {

    /// Wind direction is variable (`VRB`).
    case variable

    /**
     Wind has a definite heading.

     - Parameter heading: The direction the wind is coming from, referenced from
                          true north.
     */
    case heading(_ heading: UInt16)

    fileprivate var code: String {
      switch self {
        case .variable: "VRB"
        case .heading(let heading): Wind.heading(heading)
      }
    }
  }

  /// A wind speed.
  public enum Speed: CodedRepresentable, Comparable, Sendable {

    /**
     A wind speed in knots.

     - Parameter quantity: The wind speed in knots.
     */
    case knots(_ quantity: UInt16)

    /**
     A wind speed in meters per second.

     - Parameter quantity: The wind speed in m/s.
     */
    case mps(_ quantity: UInt16)

    /**
     A wind speed above the most that can be reported in knots (`P99KT`).

     - Parameter quantity: The speed that is exceeded, in knots.
     */
    case aboveKnots(_ quantity: UInt16)

    /**
     A wind speed above the most that can be reported in meters per second
     (`P49MPS`).

     - Parameter quantity: The speed that is exceeded, in m/s.
     */
    case aboveMPS(_ quantity: UInt16)

    private static let abovePrefix = "P"

    /// How many digits a speed can have. It only has a third if it needs it.
    private static let lengths = 2...3
    private static let leastWithThreeDigits: UInt16 = 100

    /// The speed expressed as a `Measurement`, which is convertible to
    /// other units. If ``isLowerBound`` is `true`, the wind is faster than this.
    public var measurement: Measurement<UnitSpeed> {
      .init(value: Double(quantity), unit: unit.measurementUnit)
    }

    /// `true` if the wind is faster than ``measurement`` by an unknown amount
    /// (`P99KT`).
    public var isLowerBound: Bool {
      switch self {
        case .knots, .mps: false
        case .aboveKnots, .aboveMPS: true
      }
    }

    /// The unit this speed was reported in.
    public var unit: Unit {
      switch self {
        case .knots, .aboveKnots: .knots
        case .mps, .aboveMPS: .metersPerSecond
      }
    }

    /// The coded unit suffix for this speed, e.g. `"KT"` or `"MPS"`.
    public var unitCode: String { unit.rawValue }

    /// The quantity as coded digits, zero-padded to at least two places
    /// (e.g. `5` → `"05"`), without a unit suffix. A speed above the reportable
    /// maximum begins with `P` (`"P99"`).
    public var speedDigits: String {
      "\(isLowerBound ? Self.abovePrefix : "")\(unsafe String(format: "%02d", quantity))"
    }

    /// The coded representation of this speed, e.g. `"15KT"`.
    public var codedString: String { "\(speedDigits)\(unitCode)" }

    private var quantity: UInt16 {
      switch self {
        case .knots(let quantity), .mps(let quantity), .aboveKnots(let quantity),
          .aboveMPS(let quantity):
          quantity
      }
    }

    /**
     Parses a coded speed, e.g. `"15KT"` or `"P49MPS"`.

     - Parameter coded: The coded string.
     - Throws: ``Error/invalidWinds(_:)`` if `coded` is not valid.
     */
    public init(coded: String) throws(Error) {
      guard let unit = Unit.allCases.first(where: { coded.hasSuffix($0.rawValue) }),
        let speed = Self(digits: coded.dropLast(unit.rawValue.count), unit: unit)
      else { throw Error.invalidWinds(coded) }
      self = speed
    }

    /// Parses the digits of a speed whose unit is known (`05`, `112`, `P99`).
    init?(digits: Substring, unit: Unit) {
      let isLowerBound = digits.hasPrefix(Self.abovePrefix)
      let digits = digits.dropFirst(isLowerBound ? Self.abovePrefix.count : 0)
      guard Self.lengths.contains(digits.count), digits.isASCIIDigits,
        let quantity = UInt16(digits),
        digits.count == Self.lengths.lowerBound || quantity >= Self.leastWithThreeDigits,
        !isLowerBound || quantity == unit.reportableMaximum
      else { return nil }

      self =
        switch unit {
          case .knots: isLowerBound ? .aboveKnots(quantity) : .knots(quantity)
          case .metersPerSecond: isLowerBound ? .aboveMPS(quantity) : .mps(quantity)
        }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
      lhs.measurement == rhs.measurement && lhs.isLowerBound == rhs.isLowerBound
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
      guard lhs.measurement == rhs.measurement else { return lhs.measurement < rhs.measurement }
      return !lhs.isLowerBound && rhs.isLowerBound
    }

    /// A unit that wind speeds are reported in.
    public enum Unit: String, Codable, CaseIterable, Sendable {

      /// Knots (`KT`).
      case knots = "KT"

      /// Meters per second (`MPS`).
      case metersPerSecond = "MPS"

      fileprivate var measurementUnit: UnitSpeed {
        switch self {
          case .knots: .knots
          case .metersPerSecond: .metersPerSecond
        }
      }

      /// The highest speed reported in this unit; `P` marks any above it.
      fileprivate var reportableMaximum: UInt16 {
        switch self {
          case .knots: 99
          case .metersPerSecond: 49
        }
      }
    }
  }
}
