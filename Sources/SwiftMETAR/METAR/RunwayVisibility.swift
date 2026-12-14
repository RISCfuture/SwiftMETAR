/// A runway visibility report made by a transmissometer (or human observer).
public struct RunwayVisibility: Equatable, Sendable {

  /// The ID of the runway (e.g., "21L").
  public let runwayID: String

  /// The visibility in the approach direction along that runway.
  public let visibility: Visibility

  /// The past tendency of the visibility, if reported.
  public let tendency: Tendency?

  init(runwayID: String, visibility: Visibility, tendency: Tendency? = nil) {
    self.runwayID = runwayID
    self.visibility = visibility
    self.tendency = tendency
  }
}

extension RunwayVisibility {

  /// The past tendency of a runway visual range.
  public enum Tendency: String, Codable, Sendable {

    /// The visibility has increased (`U`).
    case increasing = "U"

    /// The visibility has decreased (`D`).
    case decreasing = "D"

    /// The visibility has shown no distinct change (`N`).
    case noChange = "N"
  }
}

extension RunwayVisibility: CodedRepresentable {

  private static let metricDigitCount = 4

  /**
   The coded representation of this runway visual range. Metric values use the
   ICAO form of four zero-padded digits without a unit, e.g. `"R17L/0800"`,
   `"R10/M0050"` (less than), or `"R14L/P2000"` (greater than), followed by the
   tendency letter if there is one, e.g. `"R12/1100U"`. Values in feet keep their
   unit, e.g. `"R17L/2600FT"`, `"R01L/M600FT"`, or `"R27/P6000FT"`.

   A variable range joins its two bounds with `V`, with the shared unit (feet
   only) written once after the high bound, e.g. `"R24/0600V1000"` or
   `"R01L/600V1000FT"`. Each bound may carry its own `M` (less than) or `P`
   (greater than) prefix, e.g. `"R06/M0600VP1200"`.
   */
  public var codedString: String {
    "R\(runwayID)/\(Self.coded(visibility: visibility))\(tendency?.rawValue ?? "")"
  }

  /**
   Parses a coded runway visual range group, e.g. `"R17L/2600FT"`,
   `"R17L/0800"`, `"R01L/M0600FT"`, `"R12/1100U"`, or a variable range like
   `"R01L/0600V1000FT"` or `"R24/0600V1000U"`. A value without a unit is in
   meters.

   - Parameter coded: The coded RVR string, which must contain exactly one group.
   - Throws: ``Error/badFormat`` if `coded` is not a single valid RVR group.
   */
  public init(coded: String) throws(Error) {
    var parts = coded.split(whereSeparator: \.isWhitespace)
    let visibilities = try RVRParser().parse(&parts)
    guard visibilities.count == 1, parts.isEmpty else { throw Error.badFormat }
    self = visibilities[0]
  }

  private static func coded(visibility: Visibility) -> String {
    if case let .variable(low, high) = visibility,
      let lowBound = bound(low),
      let highBound = bound(high)
    {
      return
        "\(lowBound.sign)\(lowBound.digits)V\(highBound.sign)\(highBound.digits)\(highBound.unit)"
    }
    if let bound = bound(visibility) {
      return "\(bound.sign)\(bound.digits)\(bound.unit)"
    }
    return visibility.codedString
  }

  private static func bound(
    _ visibility: Visibility
  ) -> (sign: String, digits: String, unit: String)? {
    let sign: String
    let value: Visibility.Value
    switch visibility {
      case .equal(let distance): sign = ""; value = distance
      case .lessThan(let distance): sign = "M"; value = distance
      case .greaterThan(let distance): sign = "P"; value = distance
      default: return nil
    }
    switch value {
      case .feet(let feet): return (sign, "\(feet)", "FT")
      case .meters(let meters): return (sign, paddedMeters(meters), "")
      default: return nil
    }
  }

  private static func paddedMeters(_ meters: some BinaryInteger) -> String {
    let digits = String(meters)
    return String(repeating: "0", count: max(0, metricDigitCount - digits.count)) + digits
  }
}
