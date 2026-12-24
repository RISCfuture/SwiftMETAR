import Foundation
import RegexBuilder

final class SnowDepthParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let depthRef = Reference<UInt>()
  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "4/"
      Capture(as: depthRef) {
        Repeat(.ASCIIDigit, count: 3)
      } transform: {
        .init($0)!
      }
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }
    let depth = result[depthRef]

    remarks.removeSubrange(result.range)
    return .snowDepth(depth)
  }
}
