import Foundation
import RegexBuilder

final class PressureTendencyParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let characterRef = Reference<Remark.PressureCharacter>()
  private let amountRef = Reference<Float>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "5"
      Capture(as: characterRef) {
        Remark.PressureCharacter.rx
      } transform: {
        .init(rawValue: String($0))!
      }
      Capture(as: amountRef) {
        Repeat(.ASCIIDigit, count: 3)
      } transform: {
        Float($0)! / 10.0
      }
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }

    let character = result[characterRef]
    let amount = result[amountRef]

    remarks.removeSubrange(result.range)
    return .pressureTendency(
      character: character,
      change: isFall(character) ? 0 - amount : amount
    )
  }

  /// Whether the pressure is lower than, or the same as, at the start of the period
  /// (FMH-1 table 12-7). After an inflection, the second trend has not made up for
  /// the first.
  private func isFall(_ character: Remark.PressureCharacter) -> Bool {
    switch character {
      case .inflectedUp, .deceleratingDown, .steadyDown, .acceleratingDown: true
      case .inflectedDown, .deceleratingUp, .steadyUp, .acceleratingUp, .zero: false
    }
  }
}
