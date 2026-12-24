/// A visibility seen in one direction, reported by ICAO stations when it is much
/// lower than the prevailing visibility (`2000N`).
public struct DirectionalVisibility: Equatable, Sendable {

  /// The visibility.
  public let visibility: Visibility

  /// The direction it was seen in, or `nil` if none was reported.
  public let direction: Direction?

  /// One of the eight points of the compass.
  public enum Direction: String, Codable, CaseIterable, Sendable {

    /// North.
    case north = "N"

    /// Northeast.
    case northeast = "NE"

    /// East.
    case east = "E"

    /// Southeast.
    case southeast = "SE"

    /// South.
    case south = "S"

    /// Southwest.
    case southwest = "SW"

    /// West.
    case west = "W"

    /// Northwest.
    case northwest = "NW"
  }
}

extension DirectionalVisibility: CodedRepresentable {
  private static let distanceLength = 4

  /// The coded representation of this visibility, e.g. `"2000N"` or `"0750"`.
  public var codedString: String { "\(visibility.codedString)\(direction?.rawValue ?? "")" }

  /**
   Parses a coded visibility and direction, e.g. `"2000N"` or `"0750"`.

   - Parameter coded: The coded string.
   - Throws: ``Error/invalidVisibility(_:)`` if `coded` is not valid.
   */
  public init(coded: String) throws(Error) {
    let distance = coded.prefix(Self.distanceLength)
    let direction = coded.dropFirst(Self.distanceLength)
    guard distance.count == Self.distanceLength, distance.isASCIIDigits,
      direction.isEmpty || Direction(rawValue: String(direction)) != nil
    else { throw Error.invalidVisibility(coded) }

    self.visibility = try Visibility(coded: String(distance))
    self.direction = Direction(rawValue: String(direction))
  }
}
