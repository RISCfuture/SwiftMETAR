import METARFormatting
import SwiftMETAR
import Testing

@Suite
struct RunwayStateFormatTests {
  @Test
  func `says when the condition of a runway was not observed`() throws {
    let state = try METAR.RunwayState(coded: "R24///////")
    #expect(
      METAR.RunwayState.FormatStyle.runwayState.format(state).hasSuffix(": condition not observed")
    )
  }
}
