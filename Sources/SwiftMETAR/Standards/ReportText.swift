/// Splits a report into groups, setting aside what belongs to its transmission
/// rather than to the report: line breaks, repeated spaces, and the `=` that ends
/// a report in a bulletin.
enum ReportText {
  private static let endOfReport: Character = "="

  static func groups(of report: String) -> [Substring] {
    var groups = report.split(whereSeparator: \.isWhitespace)
    guard let last = groups.last, last.last == endOfReport else { return groups }

    groups.removeLast()
    if last.count > 1 { groups.append(last.dropLast()) }
    return groups
  }
}
