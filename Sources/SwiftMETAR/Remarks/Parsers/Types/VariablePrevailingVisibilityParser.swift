import Foundation
import RegexBuilder

final class VariablePrevailingVisibilityParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let lowParser = FractionParser()
  private let highParser = FractionParser()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "VIS "
      lowParser.rx
      "V"
      highParser.rx
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks),
      let low = lowParser.parse(result),
      let high = highParser.parse(result)
    else { return nil }

    remarks.removeSubrange(result.range)
    return .variablePrevailingVisibility(low: low, high: high)
  }
}
