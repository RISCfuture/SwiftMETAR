import Foundation
import RegexBuilder

final class RapidSnowIncreaseParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.caution

  private let increaseRef = Reference<UInt>()
  private let totalRef = Reference<UInt>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "SNINCR "
      TryCapture(as: increaseRef) {
        OneOrMore(.ASCIIDigit)
      } transform: {
        UInt($0)
      }
      "/"
      TryCapture(as: totalRef) {
        OneOrMore(.ASCIIDigit)
      } transform: {
        UInt($0)
      }
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }
    let increase = result[increaseRef]
    let total = result[totalRef]

    remarks.removeSubrange(result.range)
    return .rapidSnowIncrease(increase, totalDepth: total)
  }
}
