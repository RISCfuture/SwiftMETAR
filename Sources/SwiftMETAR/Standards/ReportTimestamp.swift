import Foundation

/// The day and time a report was issued or observed (`240720Z`), which every
/// standard writes the same way.
enum ReportTimestamp {
  private static let parser = warmed(DayHourMinuteParser())
  private static let pattern = GroupPattern(
    #/(?:0[1-9]|[12][0-9]|3[01])(?:[01][0-9]|2[0-3])[0-5][0-9]Z/#
  )

  /// Removes the time from the front of `parts`, resolving it within the month of
  /// `referenceDate`, or the current month if there is none.
  static func take(
    _ parts: inout [Substring],
    referenceDate: Date?
  ) throws(Error) -> DateComponents {
    guard let group = parts.first else { throw .badFormat }
    guard try pattern.matches(group) else { throw .invalidDate(String(group)) }
    return try parser.parse(&parts, referenceDate: referenceDate)
  }
}
