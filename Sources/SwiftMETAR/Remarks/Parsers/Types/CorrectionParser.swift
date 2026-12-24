import Foundation
import RegexBuilder

final class CorrectionParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let hourRef = Reference<UInt8>()
  private let minuteRef = Reference<UInt8>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "COR "
      Capture(as: hourRef) {
        Repeat(.ASCIIDigit, count: 2)
      } transform: {
        .init($0)!
      }
      Capture(as: minuteRef) {
        Repeat(.ASCIIDigit, count: 2)
      } transform: {
        .init($0)!
      }
      Anchor.wordBoundary
    }
  )

  /// Parses the time of a correction, which is after that of the report.
  func parse(remarks: inout String, date: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }
    let components = DateComponents(
      timeZone: zulu,
      hour: Int(result[hourRef]),
      minute: Int(result[minuteRef])
    )
    guard let reportedAt = date.date,
      let time = applyComponents(components, within: .day, ofDate: reportedAt)?.date,
      let correctedAt = time < reportedAt
        ? zuluCal.date(byAdding: .day, value: 1, to: time) : time
    else { return nil }

    remarks.removeSubrange(result.range)
    return .correction(time: zuluCal.dateComponents(in: zulu, from: correctedAt))
  }
}
