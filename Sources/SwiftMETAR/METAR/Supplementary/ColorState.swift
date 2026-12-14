extension METAR {

  /// The NATO military color state of an aerodrome, which summarizes its
  /// visibility and cloud ceiling.
  public struct ColorState: Equatable, Sendable {

    /// The color code.
    public let color: Color

    /// `true` if the runway is unusable for reasons other than cloud or
    /// visibility (`BLACK` prefix).
    public let isBlack: Bool

    /// Color codes, from best to worst conditions.
    public enum Color: String, Codable, Sendable {

      /// Blue (`BLU`).
      case blue = "BLU"

      /// White (`WHT`).
      case white = "WHT"

      /// Green (`GRN`).
      case green = "GRN"

      /// Yellow 1 (`YLO1`).
      case yellow1 = "YLO1"

      /// Yellow 2 (`YLO2`).
      case yellow2 = "YLO2"

      /// Yellow, reported without a digit (`YLO`).
      case yellow = "YLO"

      /// Amber (`AMB`).
      case amber = "AMB"

      /// Red (`RED`).
      case red = "RED"
    }
  }
}

extension METAR.ColorState: CodedRepresentable {
  private static let blackPrefix = "BLACK"

  /// The coded representation of this color state, e.g. `"BLU"` or
  /// `"BLACKWHT"`.
  public var codedString: String { (isBlack ? Self.blackPrefix : "") + color.rawValue }

  /**
   Parses a coded color state, e.g. `"BLU"` or `"BLACKWHT"`.

   - Parameter coded: The coded color state.
   - Throws: ``Error/badFormat`` if `coded` is not a valid color state.
   */
  public init(coded: String) throws(Error) {
    var parts = coded.split(whereSeparator: \.isWhitespace)
    guard let value = Self.parse(&parts), parts.isEmpty else { throw Error.badFormat }
    self = value
  }

  /// Consumes a color state from the front of `parts`, if there is one.
  static func parse(_ parts: inout [Substring]) -> Self? {
    guard let token = parts.first else { return nil }

    let isBlack = token.hasPrefix(blackPrefix)
    guard let color = Color(rawValue: String(token.dropFirst(isBlack ? blackPrefix.count : 0)))
    else { return nil }

    parts.removeFirst()
    return Self(color: color, isBlack: isBlack)
  }
}
