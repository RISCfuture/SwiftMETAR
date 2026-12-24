import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct WindTests {
  @Test
  func `parses winds less than 10 knots`() async throws {
    let string =
      #"METAR KOKC 011955Z AUTO 05008KT 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"#
    let wind = try await METAR.from(string: string, as: .faa).wind
    #expect(wind == .direction(50, speed: .knots(8)))
  }

  @Test
  func `parses winds less than 100 knots`() async throws {
    let string =
      #"METAR KOKC 011955Z AUTO 15014KT 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"#
    let wind = try await METAR.from(string: string, as: .faa).wind
    #expect(wind == .direction(150, speed: .knots(14)))
  }

  @Test
  func `parses winds greater than or equal to 100 knots`() async throws {
    let string =
      #"METAR KOKC 011955Z AUTO 340112KT 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"#
    let wind = try await METAR.from(string: string, as: .faa).wind
    #expect(wind == .direction(340, speed: .knots(112)))
  }

  @Test
  func `parses wind gusts`() async throws {
    let string =
      #"METAR KOKC 011955Z AUTO 27020G35KT 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"#
    let wind = try await METAR.from(string: string, as: .faa).wind
    #expect(wind == .direction(270, speed: .knots(20), gust: .knots(35)))
  }

  @Test
  func `parses light variable winds`() async throws {
    let string =
      #"METAR KOKC 011955Z AUTO VRB03KT 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"#
    let wind = try await METAR.from(string: string, as: .faa).wind
    #expect(wind == .variable(speed: .knots(3)))
  }

  @Test
  func `parses gusting variable winds`() async throws {
    let wind = try await METAR.from(
      string: "METAR KOKC 011955Z AUTO VRB20G35KT 10SM CLR 18/16 A2992",
      as: .faa
    ).wind
    #expect(wind == .variable(speed: .knots(20), gust: .knots(35)))
    #expect(wind != .variable(speed: .knots(20)))
    #expect(wind != .variable(speed: .knots(15), gust: .knots(35)))
  }

  @Test
  func `parses light variable winds with heading range`() async throws {
    let string =
      #"METAR KOKC 011955Z AUTO VRB03KT 030V150 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"#
    let wind = try await METAR.from(string: string, as: .faa).wind
    #expect(wind == .variable(speed: .knots(3), headingRange: (30, 150)))
  }

  @Test
  func `parses strong variable winds`() async throws {
    let string =
      #"METAR KOKC 011955Z AUTO 21010KT 180V240 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"#
    let wind = try await METAR.from(string: string, as: .faa).wind
    #expect(wind == .directionRange(210, headingRange: (180, 240), speed: .knots(10)))
  }

  @Test
  func `parses calm winds`() async throws {
    let string =
      #"METAR KOKC 011955Z AUTO 00000KT 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"#
    let wind = try await METAR.from(string: string, as: .faa).wind
    #expect(wind == .calm())
  }

  @Test
  func `parses calm winds in meters per second`() async throws {
    let string = "METAR UAAA 231130Z 00000MPS 9000 NSC M12/M16 Q1041 NOSIG"
    let metar = try await METAR.from(string: string, as: .icao)

    #expect(metar.wind == .calm())
    #expect(metar.codedString == string)
  }

  @Test(
    arguments: [
      ("///05KT", .unknownDirection(speed: .knots(5))),
      ("///05G15KT", .unknownDirection(speed: .knots(5), gust: .knots(15))),
      ("240//KT", .unknownSpeed(.heading(240), unit: .knots)),
      ("VRB//MPS", .unknownSpeed(.variable, unit: .metersPerSecond)),
      ("/////KT", .unknownSpeed(nil, unit: .knots)),
      ("240P99KT", .direction(240, speed: .aboveKnots(99))),
      ("24040GP49MPS", .direction(240, speed: .mps(40), gust: .aboveMPS(49)))
    ] as [(String, Wind)]
  )
  func `parses ICAO winds that are missing or beyond measurement`(
    _ group: String,
    _ wind: Wind
  ) async throws {
    let metar = try await METAR.from(
      string: "METAR EHJR 132325Z AUTO \(group) 9999 NCD 10/07 Q1017",
      as: .icao
    )
    #expect(metar.wind == wind)
    #expect(wind.codedString == group)
  }

  @Test(
    arguments: [
      ("/////KT", .faa), ("240P99KT", .faa), ("24005MPS", .faa), ("/////KT", .canada),
      ("24005MPS", .canada), ("240P50KT", .icao), ("37005KT", .icao), ("240012KT", .faa)
    ] as [(String, ReportStandard)]
  )
  func `rejects winds outside the standard`(_ group: String, _ standard: ReportStandard) async {
    let stationID = standard == .canada ? "CYYZ" : "KOKC"
    await expectForbiddenGroup(in: "METAR \(stationID) 011955Z \(group)", as: standard)
  }

  @Test
  func `orders a speed beyond measurement above the maximum`() {
    #expect(Wind.Speed.aboveKnots(99) > .knots(99))
    #expect(Wind.Speed.aboveKnots(99) != .knots(99))
  }

  @Test
  func `emits canonical coded strings`() {
    #expect(Wind.calm().codedString == "00000KT")
    #expect(Wind.calm(unit: .metersPerSecond).codedString == "00000MPS")
    #expect(Wind.direction(50, speed: .knots(8)).codedString == "05008KT")
    #expect(Wind.direction(340, speed: .knots(112)).codedString == "340112KT")
    #expect(Wind.direction(270, speed: .knots(20), gust: .knots(35)).codedString == "27020G35KT")
    #expect(Wind.variable(speed: .knots(3)).codedString == "VRB03KT")
    #expect(
      Wind.variable(speed: .knots(3), headingRange: (30, 150)).codedString == "VRB03KT 030V150"
    )
    #expect(
      Wind.directionRange(210, headingRange: (180, 240), speed: .knots(10)).codedString
        == "21010KT 180V240"
    )
    #expect(Wind.direction(90, speed: .mps(5)).codedString == "09005MPS")
  }

  @Test(arguments: [
    Wind.calm(),
    .direction(50, speed: .knots(8)),
    .direction(340, speed: .knots(112)),
    .direction(270, speed: .knots(20), gust: .knots(35)),
    .variable(speed: .knots(3)),
    .variable(speed: .knots(3), headingRange: (30, 150)),
    .variable(speed: .knots(20), gust: .knots(35)),
    .variable(speed: .knots(20), headingRange: (30, 150), gust: .knots(35)),
    .directionRange(210, headingRange: (180, 240), speed: .knots(10)),
    .direction(90, speed: .mps(5))
  ])
  func `round trips coded string`(_ wind: Wind) throws {
    #expect(try Wind(coded: wind.codedString) == wind)
  }

  @Test(arguments: ["09015KPH", "09015KTS", "09015"])
  func `rejects units no standard uses`(_ coded: String) {
    #expect(throws: Error.invalidWinds(coded)) { try Wind(coded: coded) }
  }

  @Test(arguments: ["240012KT", "24010G005KT", "240P50KT", "21010KT 180V999"])
  func `rejects impossible winds`(_ coded: String) {
    #expect(throws: Error.invalidWinds(coded)) { try Wind(coded: coded) }
  }

  @Test(arguments: ["5KT", "012KT", "1000KT", "P50KT", "KT"])
  func `rejects malformed speeds`(_ coded: String) {
    #expect(throws: Error.self) { try Wind.Speed(coded: coded) }
  }

  @Test
  func `round trips through Codable`() throws {
    let wind = Wind.direction(270, speed: .knots(20), gust: .knots(35))
    let data = try JSONEncoder().encode(wind)

    #expect(String(data: data, encoding: .utf8) == #""27020G35KT""#)
    #expect(try JSONDecoder().decode(Wind.self, from: data) == wind)
  }
}
