extension METAR {

  /// Wind shear reported along a runway's take-off or landing path, or along
  /// all runways.
  public enum RunwayWindshear: Equatable, Sendable {

    /// Wind shear affects every runway (`WS ALL RWY`).
    case allRunways

    /// Wind shear affects a single runway (`WS R21`). The associated value is
    /// the runway's ID, e.g. `"21"` or `"03L"`.
    case runway(String)
  }
}

extension METAR.RunwayWindshear: CodedRepresentable {
  private static let keyword: Substring = "WS"
  private static let allRunwaysWords: [Substring] = ["ALL", "RWY"]

  /// The coded representation of this wind shear report: `"WS R21"` or
  /// `"WS ALL RWY"`.
  public var codedString: String {
    switch self {
      case .allRunways: "WS ALL RWY"
      case .runway(let runwayID): "WS R\(runwayID)"
    }
  }

  /**
   Parses a coded runway wind shear group, e.g. `"WS R21"` or `"WS ALL RWY"`.

   - Parameter coded: The coded group, which must contain exactly one report.
   - Throws: ``Error/badFormat`` if `coded` is not a single valid group.
   */
  public init(coded: String) throws(Error) {
    var parts = coded.split(whereSeparator: \.isWhitespace)
    guard let value = Self.parse(&parts), parts.isEmpty else { throw Error.badFormat }
    self = value
  }

  /// Consumes a wind shear group from the front of `parts`, if there is one.
  static func parse(_ parts: inout [Substring]) -> Self? {
    guard parts.first == keyword else { return nil }

    let operand = parts.dropFirst()
    if operand.starts(with: allRunwaysWords) {
      parts.removeFirst(1 + allRunwaysWords.count)
      return .allRunways
    }

    guard let designator = operand.first, designator.first == "R",
      RunwayDesignator.isValid(designator.dropFirst())
    else { return nil }
    parts.removeFirst(2)
    return .runway(String(designator.dropFirst()))
  }
}
