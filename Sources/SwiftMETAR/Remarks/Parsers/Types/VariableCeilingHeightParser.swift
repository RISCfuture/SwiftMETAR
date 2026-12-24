import Foundation
import RegexBuilder

final class VariableCeilingHeightParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let lowRef = Reference<UInt>()
  private let highRef = Reference<UInt>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "CIG "
      Capture(as: lowRef) {
        Repeat(.ASCIIDigit, count: 3)
      } transform: {
        .init($0)! * 100
      }
      "V"
      Capture(as: highRef) {
        Repeat(.ASCIIDigit, count: 3)
      } transform: {
        .init($0)! * 100
      }
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }
    let low = result[lowRef]
    let high = result[highRef]

    remarks.removeSubrange(result.range)
    return .variableCeilingHeight(low: low, high: high)
  }
}
