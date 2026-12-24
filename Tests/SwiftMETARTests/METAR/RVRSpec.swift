import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct RVRTests {
  @Test
  func `parses visibilities in feet`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibilities = try await METAR.from(string: string, as: .faa).runwayVisibility

    #expect(visibilities.count == 1)
    #expect(visibilities[0].runwayID == "17L")
    #expect(visibilities[0].visibility == .equal(.feet(2600)))
  }

  @Test
  func `parses visibility ranges`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R01L/0600V1000FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibilities = try await METAR.from(string: string, as: .faa).runwayVisibility

    #expect(visibilities.count == 1)
    #expect(visibilities[0].runwayID == "01L")
    #expect(visibilities[0].visibility == .variable(.equal(.feet(600)), .equal(.feet(1000))))
  }

  @Test
  func `parses less-than visibilities`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R01L/M0600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibilities = try await METAR.from(string: string, as: .faa).runwayVisibility

    #expect(visibilities.count == 1)
    #expect(visibilities[0].runwayID == "01L")
    #expect(visibilities[0].visibility == .lessThan(.feet(600)))
  }

  @Test
  func `parses greater-than visibilities`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R27/P6000FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibilities = try await METAR.from(string: string, as: .faa).runwayVisibility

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
    ("R20/////", RunwayVisibility(runwayID: "20", visibility: .notRecorded)),
    (
      "R17L/P6000FT/U",
      RunwayVisibility(
        runwayID: "17L",
        visibility: .greaterThan(.feet(6000)),
        tendency: .increasing
      )
    )
  ])
  func `parses missing values and tendencies`(_ coded: String, _ expected: RunwayVisibility) throws
  {
    #expect(try RunwayVisibility(coded: coded) == expected)
  }

  @Test(arguments: [
    "R17L/800", "R17L/0800M", "R20/0800MD", "R24/0600V1000", "R17L/2600FTU", "R37/0800",
    "R17L/600V1000FT"
  ])
  func `rejects forms no standard uses`(_ coded: String) {
    #expect(throws: Error.self) { try RunwayVisibility(coded: coded) }
  }

  @Test
  func `rejects more than four runways`() async {
    let groups = ["R01/0600", "R02/0600", "R03/0600", "R04/0600", "R05/0600"]
    await #expect(throws: Error.unexpectedGroup("R05/0600")) {
      try await METAR.from(
        string: "METAR LECO 132300Z 16006KT 0200 \(groups.joined(separator: " ")) FG",
        as: .icao
      )
    }
  }

  @Test
  func `parses ICAO runway visual range in a whole METAR`() async throws {
    let string =
      "METAR LECO 132300Z 16006KT 0200 R21/P2000 R03/0650N FG NSC 06/06 Q1029"
    let metar = try await METAR.from(string: string, as: .icao)

    #expect(
      metar.runwayVisibility == [
        RunwayVisibility(runwayID: "21", visibility: .greaterThan(.meters(2000))),
        RunwayVisibility(runwayID: "03", visibility: .equal(.meters(650)), tendency: .noChange)
      ]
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
      visibility: .variable(.equal(.feet(600)), .equal(.feet(1000))),
      tendency: .decreasing
    ),
    RunwayVisibility(runwayID: "01L", visibility: .lessThan(.feet(600))),
    RunwayVisibility(runwayID: "27", visibility: .greaterThan(.feet(6000))),
    RunwayVisibility(
      runwayID: "06",
      visibility: .variable(.lessThan(.feet(600)), .greaterThan(.feet(1200)))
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
      "R01L/0600V1000FT"
    ),
    (RunwayVisibility(runwayID: "01L", visibility: .lessThan(.feet(600))), "R01L/M0600FT"),
    (RunwayVisibility(runwayID: "27", visibility: .greaterThan(.feet(6000))), "R27/P6000FT"),
    (
      RunwayVisibility(runwayID: "12", visibility: .equal(.meters(1100)), tendency: .increasing),
      "R12/1100U"
    ),
    (RunwayVisibility(runwayID: "14L", visibility: .greaterThan(.meters(2000))), "R14L/P2000"),
    (RunwayVisibility(runwayID: "10", visibility: .lessThan(.meters(50))), "R10/M0050"),
    (
      RunwayVisibility(
        runwayID: "12",
        visibility: .greaterThan(.feet(6000)),
        tendency: .increasing
      ),
      "R12/P6000FT/U"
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
