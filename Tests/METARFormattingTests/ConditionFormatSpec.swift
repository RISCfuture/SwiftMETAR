import Foundation
import METARFormatting
import SwiftMETAR
import Testing

@Suite
struct ConditionFormatTests {
  @Test(
    arguments: [
      (.clear, .faa, 12_000), (.clear, .canada, 25_000), (.clearBelow(25_000), .faa, 25_000)
    ] as [(Condition, ReportStandard, Double)]
  )
  func `gives the height a sky is clear below`(
    _ condition: Condition,
    _ standard: ReportStandard,
    _ height: Double
  ) {
    let style = Condition.FormatStyle.condition(standard: standard)
    let height = Measurement(value: height, unit: UnitLength.feet)

    #expect(style.format(condition) == "clear below \(style.heightFormatter.format(height))")
  }

  @Test
  func `names towering cumulus`() {
    let layer = Condition.scattered(3000, type: .toweringCumulus)
    #expect(Condition.FormatStyle.condition.format(layer).hasSuffix("(towering cumulus)"))
  }
}
