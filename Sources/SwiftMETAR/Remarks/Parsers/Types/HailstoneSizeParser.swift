import Foundation
import RegexBuilder

final class HailstoneSizeParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.urgent

  private let sizeParser = FractionParser()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "GR "
      sizeParser.rx
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks),
      let size = sizeParser.parse(result)
    else { return nil }

    remarks.removeSubrange(result.range)
    return .hailstoneSize(size)
  }
}
