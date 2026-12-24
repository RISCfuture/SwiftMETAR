import Foundation
import RegexBuilder

final class RunwayCeilingParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let heightRef = Reference<UInt>()
  private let runwayRef = Reference<Substring>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "CIG "
      Capture(as: heightRef) {
        Repeat(.ASCIIDigit, count: 3)
      } transform: {
        .init($0)! * 100
      }
      " RWY"
      Capture(as: runwayRef) { Repeat(.word, 2...3) }
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }
    let height = result[heightRef]
    let runway = result[runwayRef]

    remarks.removeSubrange(result.range)
    return .runwayCeiling(runway: String(runway), height: height)
  }
}
