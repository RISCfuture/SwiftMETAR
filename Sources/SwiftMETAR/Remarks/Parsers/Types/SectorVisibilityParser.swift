import Foundation
import RegexBuilder

final class SectorVisibilityParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let directionParser = RemarkDirectionParser()
  private let visibilityParser = FractionParser()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "VIS "
      directionParser.rx
      " "
      visibilityParser.rx
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks),
      let direction = directionParser.parse(result),
      let distance = visibilityParser.parse(result)
    else { return nil }

    remarks.removeSubrange(result.range)
    return .sectorVisibility(direction: direction, distance: distance)
  }
}
