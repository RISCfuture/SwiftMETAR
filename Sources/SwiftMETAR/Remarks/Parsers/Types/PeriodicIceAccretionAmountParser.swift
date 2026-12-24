import Foundation
import RegexBuilder

final class PeriodicIceAccretionAmountParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let periodRef = Reference<UInt8>()
  private let amountRef = Reference<Float>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "I"
      Capture(as: periodRef) {
        CharacterClass.anyOf("136")
      } transform: {
        .init($0)!
      }
      Capture(as: amountRef) {
        Repeat(.ASCIIDigit, count: 3)
      } transform: {
        .init($0)! / 100.0
      }
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }
    let period = result[periodRef]
    let amount = result[amountRef]

    remarks.removeSubrange(result.range)
    return .periodicIceAccretionAmount(period: period, amount: amount)
  }
}
