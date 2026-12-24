import Foundation

/// Parses runway visual range groups in the forms of every standard.
enum RVRParser {
  private static let notRecorded = Visibility.notRecorded.codedString

  /// Values in metres have no unit, and the tendency directly after them.
  private static let metersRx = LockedRegex(
    #/R(?<runway>(?:0[1-9]|[12][0-9]|3[0-6])[LCR]?)\/(?<visibility>[MP]?[0-9]{4}|\/{4})(?<tendency>[UDN])?/#
  )

  /// Values in feet can be a range, and have a slash before the tendency.
  private static let feetRx = LockedRegex(
    #/R(?<runway>(?:0[1-9]|[12][0-9]|3[0-6])[LCR]?)\/(?<visibility>(?:[MP]?[0-9]{4}V)?[MP]?[0-9]{4}FT)(?:\/(?<tendency>[UDN]))?/#
  )

  static func parse(_ group: String) throws(Error) -> RunwayVisibility? {
    if let match = try metersRx.wholeMatch(in: group) {
      guard match.visibility != notRecorded || match.tendency == nil else { return nil }
      return .init(
        runwayID: String(match.runway),
        visibility: try Visibility(coded: String(match.visibility)),
        tendency: tendency(match.tendency)
      )
    }
    if let match = try feetRx.wholeMatch(in: group) {
      return .init(
        runwayID: String(match.runway),
        visibility: try Visibility(coded: String(match.visibility)),
        tendency: tendency(match.tendency)
      )
    }
    return nil
  }

  private static func tendency(_ code: Substring?) -> RunwayVisibility.Tendency? {
    code.flatMap { .init(rawValue: String($0)) }
  }
}
