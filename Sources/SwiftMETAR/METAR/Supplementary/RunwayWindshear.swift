extension METAR {

  /// Wind shear reported along a runway's take-off or landing path, or along
  /// all runways.
  public enum RunwayWindshear: Equatable, Sendable {

    /// Wind shear affects every runway (`WS ALL RWY`).
    case allRunways

    /// Wind shear affects a single runway (`WS R21`, or `WS RWY21` in Canada).
    /// The associated value is the runway's ID, e.g. `"21"` or `"03L"`.
    case runway(String)
  }
}

extension METAR.RunwayWindshear: CodedRepresentable {
  private static let allRunwaysCode = "WS ALL RWY"

  /// What comes before the runway's ID. The longer prefix contains the shorter.
  private static let runwayPrefixes = ["WS RWY", "WS R"]

  /// The coded representation of this wind shear report: `"WS R21"` or
  /// `"WS ALL RWY"`.
  public var codedString: String { codedString(as: .icao) }

  /**
   Parses a coded runway wind shear group, e.g. `"WS R21"`, `"WS RWY21"`, or
   `"WS ALL RWY"`.

   - Parameter coded: The coded group, which must contain exactly one report.
   - Throws: ``Error/badFormat`` if `coded` is not a single valid group.
   */
  public init(coded: String) throws(Error) {
    if coded == Self.allRunwaysCode {
      self = .allRunways
      return
    }
    guard let prefix = Self.runwayPrefixes.first(where: coded.hasPrefix),
      case let runwayID = coded.dropFirst(prefix.count),
      RunwayDesignator.isValid(runwayID)
    else { throw Error.badFormat }
    self = .runway(String(runwayID))
  }

  /// The coded representation of this report in the spelling of a standard.
  func codedString(as standard: ReportStandard) -> String {
    switch self {
      case .allRunways: Self.allRunwaysCode
      case .runway(let runwayID): standard == .canada ? "WS RWY\(runwayID)" : "WS R\(runwayID)"
    }
  }
}
