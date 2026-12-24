import Foundation
import NumberKit
import Testing

@testable import SwiftMETAR

@Suite
struct VisibilityTests {
  @Test
  func `parses fractional visibilities less than 1 SM`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibility = try await METAR.from(string: string, as: .faa).visibility
    #expect(visibility == .equal(.statuteMiles(3 / 4 as Ratio)))
  }

  @Test
  func `parses fractional visibilities greater than 1 SM`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 1 1/2SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibility = try await METAR.from(string: string, as: .faa).visibility
    #expect(visibility == .equal(.statuteMiles(3 / 2 as Ratio)))
  }

  @Test
  func `parses whole visibilities greater than 1 SM`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibility = try await METAR.from(string: string, as: .faa).visibility
    #expect(visibility == .equal(.statuteMiles(3 as Ratio)))
  }

  @Test
  func `parses visibilities less than 1/4 SM`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 M1/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibility = try await METAR.from(string: string, as: .faa).visibility
    #expect(visibility == .lessThan(.statuteMiles(1 / 4 as Ratio)))
  }

  @Test
  func `parses visibilities greater than or equal to 10 SM`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 10SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let visibility = try await METAR.from(string: string, as: .faa).visibility
    #expect(visibility == .greaterThan(.statuteMiles(10 as Ratio)))
  }

  @Test(
    arguments: [
      ("3000", .equal(.meters(3000)), nil),
      ("9999", .greaterThan(.meters(9999)), nil),
      ("////", .notRecorded, nil),
      (
        "6000 2000N", .equal(.meters(6000)),
        .init(visibility: .equal(.meters(2000)), direction: .north)
      ),
      ("1200 0750", .equal(.meters(1200)), .init(visibility: .equal(.meters(750)), direction: nil))
    ] as [(String, Visibility, DirectionalVisibility?)]
  )
  func `parses ICAO visibilities in meters`(
    _ groups: String,
    _ visibility: Visibility,
    _ minimum: DirectionalVisibility?
  ) async throws {
    let string = "METAR EGLL 011950Z 22015KT \(groups) BKN010 18/16 Q1013"
    let metar = try await METAR.from(string: string, as: .icao)

    #expect(metar.visibility == visibility)
    #expect(metar.minimumVisibility == minimum)
    #expect(metar.codedString == string)
  }

  @Test
  func `parses 10 miles as exact where greater distances are reported`() async throws {
    let string = "METAR CYDC 231500Z 00000KT 10SM OVC100 M13/M15 A3022"
    let metar = try await METAR.from(string: string, as: .canada)

    #expect(metar.visibility == .equal(.statuteMiles(10)))
    #expect(metar.codedString == string)
  }

  @Test
  func `has no visibility when no group is given`() async throws {
    let metar = try await METAR.from(
      string: "METAR KOKC 011955Z AUTO 22015G25KT R17L/2600FT +TSRA OVC010CB 18/16 A2992",
      as: .faa
    )
    #expect(metar.visibility == nil)
  }

  @Test(
    arguments: [
      ("M1/4SM", .canada), ("1/16SM", .canada), ("////SM", .canada), ("1 5/4SM", .canada),
      ("3/2SM", .canada), ("3/2SM", .faa), ("2/4SM", .faa), ("P6SM", .faa),
      ("3000", .faa), ("M", .faa), ("1/3SM", .faa), ("0450//", .icao), ("800", .icao),
      ("P2000", .icao)
    ] as [(String, ReportStandard)]
  )
  func `rejects visibilities outside the standard`(
    _ group: String,
    _ standard: ReportStandard
  ) async {
    let stationID = standard == .canada ? "CYYZ" : "KOKC"
    await expectForbiddenGroup(in: "METAR \(stationID) 011955Z 22015KT \(group)", as: standard)
  }

  @Test
  func `emits canonical coded strings`() {
    #expect(Visibility.equal(.statuteMiles(3 / 4 as Ratio)).codedString == "3/4SM")
    #expect(Visibility.equal(.statuteMiles(3 / 2 as Ratio)).codedString == "1 1/2SM")
    #expect(Visibility.equal(.statuteMiles(3 as Ratio)).codedString == "3SM")
    #expect(Visibility.lessThan(.statuteMiles(1 / 4 as Ratio)).codedString == "M1/4SM")
    #expect(Visibility.greaterThan(.statuteMiles(6 as Ratio)).codedString == "P6SM")
    #expect(Visibility.greaterThan(.statuteMiles(10 as Ratio)).codedString == "10SM")
    #expect(Visibility.equal(.meters(800)).codedString == "0800")
    #expect(Visibility.greaterThan(.meters(9999)).codedString == "9999")
    #expect(Visibility.equal(.feet(1200)).codedString == "1200FT")
    #expect(Visibility.lessThan(.feet(1000)).codedString == "M1000FT")
    #expect(
      Visibility.variable(.equal(.feet(1000)), .equal(.feet(1400))).codedString
        == "1000FTV1400FT"
    )
    #expect(Visibility.notRecorded.codedString == "////")
  }

  @Test(arguments: [
    Visibility.equal(.statuteMiles(3 / 4 as Ratio)),
    .equal(.statuteMiles(3 / 2 as Ratio)),
    .equal(.statuteMiles(3 as Ratio)),
    .lessThan(.statuteMiles(1 / 4 as Ratio)),
    .greaterThan(.statuteMiles(6 as Ratio)),
    .greaterThan(.statuteMiles(10 as Ratio)),
    .equal(.meters(3000)),
    .equal(.meters(0)),
    .greaterThan(.meters(9999)),
    .equal(.feet(1200)),
    .lessThan(.feet(1000)),
    .variable(.equal(.feet(1000)), .equal(.feet(1400))),
    .notRecorded
  ])
  func `round trips coded string`(_ visibility: Visibility) throws {
    #expect(try Visibility(coded: visibility.codedString) == visibility)
  }

  @Test
  func `reads a runway visual range without its first unit`() throws {
    #expect(
      try Visibility(coded: "M1000VP6000FT")
        == .variable(.lessThan(.feet(1000)), .greaterThan(.feet(6000)))
    )
  }

  @Test(arguments: ["1000V2000", "10SMV1/2SM", "////V////", "1000FTV1200FTV1400FT", "V", "M", ""])
  func `rejects malformed visibilities`(_ coded: String) {
    #expect(throws: Error.invalidVisibility(coded)) { try Visibility(coded: coded) }
  }

  @Test(arguments: [
    Visibility.Value.statuteMiles(3 / 4 as Ratio),
    .statuteMiles(3 / 2 as Ratio),
    .statuteMiles(3 as Ratio),
    .feet(1200),
    .meters(3000),
    .statuteMiles(10 as Ratio),
    .meters(9999)
  ])
  func `round trips a visibility value coded string`(_ value: Visibility.Value) throws {
    #expect(try Visibility.Value(coded: value.codedString) == value)
  }

  @Test
  func `round trips through Codable`() throws {
    let visibility = Visibility.equal(.feet(1200))
    let data = try JSONEncoder().encode(visibility)

    #expect(String(data: data, encoding: .utf8) == #""1200FT""#)
    #expect(try JSONDecoder().decode(Visibility.self, from: data) == visibility)
  }
}
