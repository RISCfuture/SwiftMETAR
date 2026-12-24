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
  private static let feetUnit = "FT"

  /**
   The coded representation of this runway visual range. Metric values use the
   ICAO form of four zero-padded digits without a unit, e.g. `"R17L/0800"`,
   `"R10/M0050"` (less than), or `"R14L/P2000"` (greater than), followed by the
   tendency letter if there is one, e.g. `"R12/1100U"`, or four slashes if the
   value could not be observed. Values in feet use the US and Canadian form, with
   a unit and a slash before the tendency, e.g. `"R17L/2600FT"` or
   `"R12/P6000FT/U"`.

   A variable range, which is only reported in feet, joins its two bounds with
   `V`, e.g. `"R01L/0600V1000FT"`. Each bound may carry its own `M` (less than) or
   `P` (greater than) prefix, e.g. `"R06/M0600VP6000FT"`.
   */
  public var codedString: String {
    let value = Self.coded(visibility: visibility)
    guard let tendency else { return "R\(runwayID)/\(value)" }
    let separator = value.hasSuffix(Self.feetUnit) ? "/" : ""
    return "R\(runwayID)/\(value)\(separator)\(tendency.rawValue)"
  }

  /**
   Parses a coded runway visual range group, e.g. `"R17L/2600FT"`,
   `"R17L/0800"`, `"R01L/M0600FT"`, `"R12/1100U"`, or a variable range like
   `"R01L/0600V1000FT/U"`. A value without a unit is in meters.

   - Parameter coded: The coded RVR string, which must contain exactly one group.
   - Throws: ``Error/badFormat`` if `coded` is not a single valid RVR group.
   */
  public init(coded: String) throws(Error) {
    guard let visibility = try RVRParser.parse(coded) else { throw Error.badFormat }
    self = visibility
  }

  /// Writes the unit of a range once, after its high bound.
  private static func coded(visibility: Visibility) -> String {
    guard case let .variable(low, high) = visibility else { return visibility.codedString }
    return "\(low.codedString.replacing(feetUnit, with: ""))V\(high.codedString)"
  }
}
