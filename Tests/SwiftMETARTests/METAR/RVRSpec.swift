import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct RVRTests {
  @Test
  func `parses visibilities in feet`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibilities = try await METAR.from(string: string).runwayVisibility

    #expect(visibilities.count == 1)
    #expect(visibilities[0].runwayID == "17L")
    #expect(visibilities[0].visibility == .equal(.feet(2600)))
  }

  @Test
  func `parses visibilities in meters`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/0800M +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibilities = try await METAR.from(string: string).runwayVisibility

    #expect(visibilities.count == 1)
    #expect(visibilities[0].runwayID == "17L")
    #expect(visibilities[0].visibility == .equal(.meters(800)))
  }

  @Test
  func `parses visibility ranges`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R01L/0600V1000FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibilities = try await METAR.from(string: string).runwayVisibility

    #expect(visibilities.count == 1)
    #expect(visibilities[0].runwayID == "01L")
    #expect(visibilities[0].visibility == .variable(.equal(.feet(600)), .equal(.feet(1000))))
  }

  @Test
  func `parses less-than visibilities`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R01L/M0600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibilities = try await METAR.from(string: string).runwayVisibility

    #expect(visibilities.count == 1)
    #expect(visibilities[0].runwayID == "01L")
    #expect(visibilities[0].visibility == .lessThan(.feet(600)))
  }

  @Test
  func `parses greater-than visibilities`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R27/P6000FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibilities = try await METAR.from(string: string).runwayVisibility

    #expect(visibilities.count == 1)
    #expect(visibilities[0].runwayID == "27")
    #expect(visibilities[0].visibility == .greaterThan(.feet(6000)))
  }

  @Test(arguments: [
    ("R26/0800", RunwayVisibility(runwayID: "26", visibility: .equal(.meters(800)))),
    ("R14L/P2000", RunwayVisibility(runwayID: "14L", visibility: .greaterThan(.meters(2000)))),
    ("R10/M0050", RunwayVisibility(runwayID: "10", visibility: .lessThan(.meters(50)))),
    (
      "R12/1100U",
      RunwayVisibility(runwayID: "12", visibility: .equal(.meters(1100)), tendency: .increasing)
    ),
    (
      "R26/0550N",
      RunwayVisibility(runwayID: "26", visibility: .equal(.meters(550)), tendency: .noChange)
    ),
    (
      "R20/0800MD",
      RunwayVisibility(runwayID: "20", visibility: .equal(.meters(800)), tendency: .decreasing)
    ),
    (
      "R17L/2600FTU",
      RunwayVisibility(runwayID: "17L", visibility: .equal(.feet(2600)), tendency: .increasing)
    ),
    (
      "R24/0600V1000U",
      RunwayVisibility(
        runwayID: "24",
        visibility: .variable(.equal(.meters(600)), .equal(.meters(1000))),
        tendency: .increasing
      )
    )
  ])
  func `parses ICAO runway visual range`(_ coded: String, _ expected: RunwayVisibility) throws {
    #expect(try RunwayVisibility(coded: coded) == expected)
  }

  @Test
  func `parses ICAO runway visual range in a whole METAR`() async throws {
    let string =
      "METAR LECO 132300Z 16006KT 0200 R21/P2000 R03/0650N FG NSC 06/06 Q1029"
    let metar = try await METAR.from(string: string)

    #expect(
      metar.runwayVisibility == [
        RunwayVisibility(runwayID: "21", visibility: .greaterThan(.meters(2000))),
        RunwayVisibility(runwayID: "03", visibility: .equal(.meters(650)), tendency: .noChange)
      ]
    )
    #expect(
      try await METAR.from(string: metar.codedString).runwayVisibility == metar.runwayVisibility
    )
  }

  @Test(arguments: [
    RunwayVisibility(runwayID: "17L", visibility: .equal(.feet(2600))),
    RunwayVisibility(runwayID: "17L", visibility: .equal(.meters(800))),
    RunwayVisibility(
      runwayID: "01L",
      visibility: .variable(.equal(.feet(600)), .equal(.feet(1000)))
    ),
    RunwayVisibility(runwayID: "12", visibility: .equal(.meters(1100)), tendency: .increasing),
    RunwayVisibility(
      runwayID: "24",
      visibility: .variable(.equal(.meters(600)), .equal(.meters(1000))),
      tendency: .decreasing
    ),
    RunwayVisibility(runwayID: "01L", visibility: .lessThan(.feet(600))),
    RunwayVisibility(runwayID: "27", visibility: .greaterThan(.feet(6000))),
    RunwayVisibility(
      runwayID: "06",
      visibility: .variable(.lessThan(.meters(600)), .greaterThan(.meters(1200)))
    )
  ])
  func `round trips coded string`(_ value: RunwayVisibility) throws {
    #expect(try RunwayVisibility(coded: value.codedString) == value)
  }

  @Test(arguments: [
    (RunwayVisibility(runwayID: "17L", visibility: .equal(.feet(2600))), "R17L/2600FT"),
    (RunwayVisibility(runwayID: "17L", visibility: .equal(.meters(800))), "R17L/0800"),
    (
      RunwayVisibility(
        runwayID: "01L",
        visibility: .variable(.equal(.feet(600)), .equal(.feet(1000)))
      ),
      "R01L/600V1000FT"
    ),
    (RunwayVisibility(runwayID: "01L", visibility: .lessThan(.feet(600))), "R01L/M600FT"),
    (RunwayVisibility(runwayID: "27", visibility: .greaterThan(.feet(6000))), "R27/P6000FT"),
    (
      RunwayVisibility(runwayID: "12", visibility: .equal(.meters(1100)), tendency: .increasing),
      "R12/1100U"
    ),
    (RunwayVisibility(runwayID: "14L", visibility: .greaterThan(.meters(2000))), "R14L/P2000"),
    (RunwayVisibility(runwayID: "10", visibility: .lessThan(.meters(50))), "R10/M0050"),
    (
      RunwayVisibility(
        runwayID: "24",
        visibility: .variable(.equal(.meters(600)), .equal(.meters(1000)))
      ),
      "R24/0600V1000"
    )
  ])
  func `emits canonical coded strings`(_ value: RunwayVisibility, _ expected: String) {
    #expect(value.codedString == expected)
  }

  @Test
  func `round trips through JSON`() throws {
    let value = RunwayVisibility(
      runwayID: "01L",
      visibility: .variable(.equal(.feet(600)), .equal(.feet(1000)))
    )
    let data = try JSONEncoder().encode(value)
    let decoded = try JSONDecoder().decode(RunwayVisibility.self, from: data)
    #expect(decoded == value)
    #expect(try JSONDecoder().decode(String.self, from: data) == value.codedString)
  }
}
