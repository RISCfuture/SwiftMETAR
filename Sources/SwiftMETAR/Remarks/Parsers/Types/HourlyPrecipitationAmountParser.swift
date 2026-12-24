import Foundation
import RegexBuilder

final class HourlyPrecipitationAmountParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let amountRef = Reference<Float>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "P"
      Capture(as: amountRef) {
        Repeat(.ASCIIDigit, count: 4)
      } transform: {
        .init($0)! / 100.0
      }
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }
    let amount = result[amountRef]

    remarks.removeSubrange(result.range)
    return .hourlyPrecipitationAmount(amount)
  }
}
