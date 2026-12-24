import Foundation
import RegexBuilder

final class SeaLevelPressureParser: RemarkParser, @unchecked Sendable {
  private static let highPressureThreshold: UInt = 500
  private static let highPressureHundreds: UInt = 10_000
  private static let lowPressureHundreds: UInt = 9_000

  var urgency = Remark.Urgency.routine

  private let pressureRef = Reference<UInt?>()
  private let noRef = Reference<Bool?>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "SLP"
      ChoiceOf {
        Capture(as: pressureRef) {
          Repeat(.ASCIIDigit, count: 3)
        } transform: {
          .init($0)
        }
        Capture(as: noRef) {
          "NO"
        } transform: { _ in
          true
        }
      }
      Anchor.wordBoundary
    }
  )

  /// Restores the leading digit `SLPppp` omits: 10 when `ppp` is below 500, 9 otherwise.
  private static func tenthsOfHectopascals(coded: UInt) -> UInt {
    coded + (coded < highPressureThreshold ? highPressureHundreds : lowPressureHundreds)
  }

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }

    if let pressure = result[pressureRef] {
      let value = Float(Self.tenthsOfHectopascals(coded: pressure)) / 10
      remarks.removeSubrange(result.range)
      return .seaLevelPressure(value)
    }
    if result[noRef] == true {
      remarks.removeSubrange(result.range)
      return .seaLevelPressure(nil)
    }

    return nil
  }
}
