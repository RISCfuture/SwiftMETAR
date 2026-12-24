import Foundation
import RegexBuilder

final class RunwayVisibilityParser: RemarkParser, @unchecked Sendable {
  var urgency = Remark.Urgency.routine

  private let visibilityParser = FractionParser()
  private let runwayRef = Reference<Substring>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "VIS "
      visibilityParser.rx
      " RWY"
      Capture(as: runwayRef) { Repeat(.word, 2...3) }
      Anchor.wordBoundary
    }
  )

  func parse(remarks: inout String, date _: DateComponents) throws(Error) -> Remark? {
    guard let result = try rx.firstMatch(in: remarks),
      let distance = visibilityParser.parse(result)
    else { return nil }
    let runway = result[runwayRef]

    remarks.removeSubrange(result.range)
    return .runwayVisibility(runway: String(runway), distance: distance)
  }
}
