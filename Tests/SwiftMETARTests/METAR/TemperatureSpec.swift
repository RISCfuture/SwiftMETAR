import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct TemperatureTests {
  @Test
  func `parses a positive number`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let observation = try await METAR.from(string: string, as: .faa)
    #expect(observation.temperature == 18)
    #expect(observation.dewpoint == 16)
  }

  @Test
  func `parses a negative number`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 04/M02 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let observation = try await METAR.from(string: string, as: .faa)
    #expect(observation.temperature == 4)
    #expect(observation.dewpoint == -2)
  }

  @Test
  func `parses a missing dewpoint`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 02/ A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let observation = try await METAR.from(string: string, as: .faa)
    #expect(observation.temperature == 2)
    #expect(observation.dewpoint == nil)
  }

  @Test
  func `parses a missing temperature`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let observation = try await METAR.from(string: string, as: .faa)
    #expect(observation.temperature == nil)
    #expect(observation.dewpoint == nil)
  }

  @Test(
    arguments: [
      ("12///", 12, nil), ("///07", nil, 7), ("/////", nil, nil), ("M00/M01", 0, -1)
    ] as [(String, Int8?, Int8?)]
  )
  func `parses ICAO temperatures with slashes for a missing half`(
    _ group: String,
    _ temperature: Int8?,
    _ dewpoint: Int8?
  ) async throws {
    let metar = try await METAR.from(
      string: "METAR EHJR 132325Z AUTO 27021KT 9999 NCD \(group) Q1017",
      as: .icao
    )
    #expect(metar.temperature == temperature)
    #expect(metar.dewpoint == dewpoint)
  }

  @Test
  func `tells a temperature just below zero from zero`() async throws {
    let string = "METAR CYQT 232215Z 31005KT 3SM BR OVC020 00/M00 A2929"
    let metar = try await METAR.from(string: string, as: .canada)

    #expect(metar.temperature == 0)
    #expect(!metar.isTemperatureMinusZero)
    #expect(metar.dewpoint == 0)
    #expect(metar.isDewpointMinusZero)
    #expect(metar.codedString == string)
  }

  @Test(
    arguments: [("M", .faa), ("/////", .faa), ("12///", .canada), ("12/", .icao)]
      as [(String, ReportStandard)]
  )
  func `rejects a missing value written another standard's way`(
    _ group: String,
    _ standard: ReportStandard
  ) async {
    let stationID = standard == .canada ? "CYYZ" : "KOKC"
    await expectForbiddenGroup(in: "METAR \(stationID) 011955Z 22015KT \(group)", as: standard)
  }
}
