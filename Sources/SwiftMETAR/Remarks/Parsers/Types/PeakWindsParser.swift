import Foundation
import RegexBuilder

final class PeakWindsParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let directionRef = Reference<UInt16>()
  private let speedRef = Reference<UInt16>()
  private let timeParser = HourMinuteParser()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "PK W"
      Optionally("I")
      "ND "
      Capture(as: directionRef) {
        CodeFragment.direction
      } transform: {
        .init($0)!
      }
      Capture(as: speedRef) {
        Repeat(.ASCIIDigit, 2...3)
      } transform: {
        .init($0)!
      }
      "/"
      timeParser.hourOptionalRx
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks) else { return nil }
    let direction = result[directionRef]
    let speed = result[speedRef]
    let wind = Wind.direction(direction, speed: .knots(speed))
    let originalString = String(remarks[result.range])
    let referenceDate = zuluCal.date(from: date)
    let time = try timeParser.parse(
      match: result,
      referenceDate: referenceDate,
      originalString: originalString
    )

    remarks.removeSubrange(result.range)
    return .peakWinds(wind, time: time)
  }
}
