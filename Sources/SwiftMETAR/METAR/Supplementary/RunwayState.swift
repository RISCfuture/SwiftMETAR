public import Foundation

extension METAR {

  /**
   The condition of a runway's surface, in the regional (EUR) runway state
   group still used in Russia and nearby countries, e.g. `R22/690323`.
   */
  public struct RunwayState: Equatable, Sendable {

    /// The ID of the runway (e.g., "21L"), or `nil` if the report applies to
    /// all runways.
    public let runwayID: String?

    /// What the report says about the runway.
    public let condition: Condition

    /// What a runway state report says about the runway.
    public enum Condition: Equatable, Sendable {

      /// The runway is closed due to snow (`SNOCLO`).
      case closedBySnow

      /// Contaminants have been cleared from the runway (`CLRD`).
      case cleared(friction: Friction?)

      /// The runway is contaminated. Parts of the report that were not
      /// observed are `nil`.
      case reported(deposit: Deposit?, extent: Extent?, depth: Depth?, friction: Friction?)
    }

    /// The type of deposit on a runway, per WMO code table 0919.
    public enum Deposit: UInt8, Codable, Sendable {

      /// Clear and dry (code 0).
      case clearAndDry = 0

      /// Damp (code 1).
      case damp = 1

      /// Wet or water patches (code 2).
      case wet = 2

      /// Rime or frost covered (code 3).
      case rimeOrFrost = 3

      /// Dry snow (code 4).
      case drySnow = 4

      /// Wet snow (code 5).
      case wetSnow = 5

      /// Slush (code 6).
      case slush = 6

      /// Ice (code 7).
      case ice = 7

      /// Compacted or rolled snow (code 8).
      case compactedSnow = 8

      /// Frozen ruts or ridges (code 9).
      case frozenRuts = 9
    }

    /// How much of the runway the deposit covers.
    public enum Extent: UInt8, Codable, Sendable {

      /// 10 percent of the runway or less (code 1).
      case upTo10Percent = 1

      /// 11 to 25 percent of the runway (code 2).
      case from11To25Percent = 2

      /// 26 to 50 percent of the runway (code 5).
      case from26To50Percent = 5

      /// 51 to 100 percent of the runway (code 9).
      case from51To100Percent = 9
    }

    /// The depth of the deposit.
    public enum Depth: Equatable, Sendable {

      /// Less than 1 mm (code 00).
      case lessThanOneMillimeter

      /// The depth in millimeters. Reports give 1 through 90 mm in 1 mm steps
      /// (codes 01–90), then 100 through 350 mm in 50 mm steps (codes 92–97).
      case millimeters(UInt16)

      /// 40 cm or more (code 98).
      case fortyCentimetersOrMore

      /// The runway is not operational due to snow, slush, ice, large drifts,
      /// or runway clearance (code 99).
      case notOperational

      /// The depth as a `Measurement`, or `nil` if the report gives no
      /// specific depth.
      public var measurement: Measurement<UnitLength>? {
        switch self {
          case .lessThanOneMillimeter: .init(value: 0, unit: .millimeters)
          case .millimeters(let millimeters): .init(value: Double(millimeters), unit: .millimeters)
          case .fortyCentimetersOrMore, .notOperational: nil
        }
      }
    }

    /// The braking action or friction coefficient.
    public enum Friction: Equatable, Sendable {

      /// A measured friction coefficient, in hundredths (e.g., 37 for 0.37).
      case coefficient(UInt8)

      /// Braking action is poor (code 91).
      case poor

      /// Braking action is medium to poor (code 92).
      case mediumPoor

      /// Braking action is medium (code 93).
      case medium

      /// Braking action is medium to good (code 94).
      case mediumGood

      /// Braking action is good (code 95).
      case good

      /// Braking action is unreliable or cannot be measured (code 99).
      case unreliable
    }
  }
}

extension METAR.RunwayState: CodedRepresentable {
  private static let prefix: Character = "R"
  private static let separator: Character = "/"
  private static let closedKeyword = "SNOCLO"
  private static let clearedKeyword = "CLRD"
  private static let allRunwaysCode = "88"
  private static let reportLength = 6
  private static let fieldLength = 2
  private static let notObserved = "/"
  fileprivate static let maxMillimeterCode: UInt8 = 90
  fileprivate static let firstCentimeterCode: UInt8 = 92
  fileprivate static let lastCentimeterCode: UInt8 = 97
  fileprivate static let centimeterStep: UInt16 = 50
  fileprivate static let firstCentimeterDepth: UInt16 = 100
  fileprivate static let maxCoefficientCode: UInt8 = 90

  /**
   The coded representation of this report, e.g. `"R22/690323"`,
   `"R24L/CLRD62"`, or `"R/SNOCLO"`. A report that applies to all runways is
   written with runway `88`, except for closure by snow.
   */
  public var codedString: String {
    let runway = runwayID ?? (condition == .closedBySnow ? "" : Self.allRunwaysCode)
    return "\(Self.prefix)\(runway)\(Self.separator)\(Self.coded(condition: condition))"
  }

  /**
   Parses a coded runway state group, e.g. `"R22/690323"` or `"R/SNOCLO"`.

   - Parameter coded: The coded group, which must contain exactly one report.
   - Throws: ``Error/badFormat`` if `coded` is not a single valid group.
   */
  public init(coded: String) throws(Error) {
    var parts = coded.split(whereSeparator: \.isWhitespace)
    guard let value = Self.parse(&parts), parts.isEmpty else { throw Error.badFormat }
    self = value
  }

  private init?(token: Substring) {
    guard token.first == Self.prefix,
      let separatorIndex = token.firstIndex(of: Self.separator)
    else { return nil }

    let runway = token[token.index(after: token.startIndex)..<separatorIndex]
    let report = token[token.index(after: separatorIndex)...]
    guard runway.isEmpty || RunwayDesignator.isValid(runway),
      let condition = Self.parse(report: report)
    else { return nil }

    self.runwayID = runway.isEmpty || runway == Self.allRunwaysCode ? nil : String(runway)
    self.condition = condition
  }

  /// Consumes a runway state group from the front of `parts`, if there is one.
  static func parse(_ parts: inout [Substring]) -> Self? {
    guard let token = parts.first, let value = Self(token: token) else { return nil }
    parts.removeFirst()
    return value
  }

  private static func parse(report: Substring) -> Condition? {
    if report == closedKeyword { return .closedBySnow }
    if report.isUnobserved && report.count == reportLength - 1 {
      return .reported(deposit: nil, extent: nil, depth: nil, friction: nil)
    }
    guard report.count == reportLength else { return nil }

    if report.hasPrefix(clearedKeyword) {
      return parse(report.suffix(fieldLength), Friction.init(code:)).map {
        .cleared(friction: $0)
      }
    }
    return parseReported(report)
  }

  private static func parseReported(_ report: Substring) -> Condition? {
    guard let deposit = parse(report.prefix(1), Deposit.init(rawValue:)),
      let extent = parse(report.dropFirst().prefix(1), Extent.init(rawValue:)),
      let depth = parse(report.dropFirst(2).prefix(fieldLength), Depth.init(code:)),
      let friction = parse(report.suffix(fieldLength), Friction.init(code:))
    else { return nil }
    return .reported(deposit: deposit, extent: extent, depth: depth, friction: friction)
  }

  /// Parses one field of a report. The outer `nil` means the field is
  /// malformed; an inner `nil` means it was not observed.
  private static func parse<Value>(_ field: Substring, _ value: (UInt8) -> Value?) -> Value?? {
    if field.isUnobserved { return .some(.none) }
    guard field.isASCIIDigits, let code = UInt8(field), let value = value(code) else { return nil }
    return .some(.some(value))
  }

  private static func coded(condition: Condition) -> String {
    switch condition {
      case .closedBySnow:
        closedKeyword
      case .cleared(let friction):
        "\(clearedKeyword)\(coded(friction: friction))"
      case let .reported(deposit, extent, depth, friction):
        [
          deposit.map { "\($0.rawValue)" } ?? notObserved,
          extent.map { "\($0.rawValue)" } ?? notObserved,
          coded(depth: depth),
          coded(friction: friction)
        ].joined()
    }
  }

  private static func coded(depth: Depth?) -> String {
    depth.map { twoDigits($0.code) } ?? String(repeating: notObserved, count: fieldLength)
  }

  private static func coded(friction: Friction?) -> String {
    friction.map { twoDigits($0.code) } ?? String(repeating: notObserved, count: fieldLength)
  }

  private static func twoDigits(_ code: UInt8) -> String {
    unsafe String(format: "%02d", code)
  }
}

extension METAR.RunwayState.Depth {
  fileprivate var code: UInt8 {
    switch self {
      case .lessThanOneMillimeter: 0
      case .millimeters(let millimeters)
      where millimeters <= UInt16(METAR.RunwayState.maxMillimeterCode):
        UInt8(millimeters)
      case .millimeters(let millimeters):
        min(
          METAR.RunwayState.firstCentimeterCode
            + UInt8(
              (max(millimeters, METAR.RunwayState.firstCentimeterDepth)
                - METAR.RunwayState.firstCentimeterDepth)
                / METAR.RunwayState.centimeterStep
            ),
          METAR.RunwayState.lastCentimeterCode
        )
      case .fortyCentimetersOrMore: 98
      case .notOperational: 99
    }
  }

  fileprivate init?(code: UInt8) {
    switch code {
      case 0: self = .lessThanOneMillimeter
      case 1...METAR.RunwayState.maxMillimeterCode: self = .millimeters(UInt16(code))
      case METAR.RunwayState.firstCentimeterCode...METAR.RunwayState.lastCentimeterCode:
        self = .millimeters(
          METAR.RunwayState.firstCentimeterDepth + UInt16(
            code - METAR.RunwayState.firstCentimeterCode
          )
            * METAR.RunwayState.centimeterStep
        )
      case 98: self = .fortyCentimetersOrMore
      case 99: self = .notOperational
      default: return nil
    }
  }
}

extension METAR.RunwayState.Friction {
  fileprivate var code: UInt8 {
    switch self {
      case .coefficient(let hundredths):
        min(max(hundredths, 1), METAR.RunwayState.maxCoefficientCode)
      case .poor: 91
      case .mediumPoor: 92
      case .medium: 93
      case .mediumGood: 94
      case .good: 95
      case .unreliable: 99
    }
  }

  fileprivate init?(code: UInt8) {
    switch code {
      case 1...METAR.RunwayState.maxCoefficientCode: self = .coefficient(code)
      case 91: self = .poor
      case 92: self = .mediumPoor
      case 93: self = .medium
      case 94: self = .mediumGood
      case 95: self = .good
      case 99: self = .unreliable
      default: return nil
    }
  }
}
