import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct METARTests {
  // MARK: - report type

  @Test
  func `parses the report type`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let metar = try await METAR.from(string: string, as: .faa)
    #expect(metar.issuance == .routine)
  }

  // MARK: - station identifier

  @Test
  func `parses the station identifier`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let metar = try await METAR.from(string: string, as: .faa)
    #expect(metar.stationID == "KOKC")
  }

  // MARK: - date and time

  @Test
  func `parses the date`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let date = try await METAR.from(string: string, as: .faa).calendarDate

    #expect(date == .this(day: 1, hour: 19, minute: 55))
  }

  @Test
  func `parses the date from a reference date`() async throws {
    let referenceComponents = DateComponents(year: 2005, month: 11)
    let referenceDate = zuluCal.nextDate(
      after: Date(),
      matching: referenceComponents,
      matchingPolicy: .nextTime,
      repeatedTimePolicy: .first,
      direction: .backward
    )!

    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let date = try await METAR.from(string: string, on: referenceDate, as: .faa).calendarDate

    #expect(date == referenceDate.this(day: 1, hour: 19, minute: 55))
  }

  @Test
  func `parses a day that the reference month does not have`() async throws {
    let metar = try await METAR.from(
      string: "METAR KOKC 312353Z 22015G25KT 10SM CLR 18/16 A2992 RMK PK WND 28045/50",
      on: try iso8601("2026-11-01T00:10:00Z"),
      as: .faa
    )
    #expect(metar.date == (try iso8601("2026-10-31T23:53:00Z")))
    #expect(
      metar.remarks.map(\.remark) == [
        .peakWinds(
          .direction(280, speed: .knots(45)),
          time: zuluCal.dateComponents(in: zulu, from: try iso8601("2026-10-31T23:50:00Z"))
        )
      ]
    )
  }

  // MARK: - observer

  @Test
  func `parses automated reports`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let metar = try await METAR.from(string: string, as: .faa)
    #expect(metar.observer == .automated)
  }

  @Test
  func `parses corrected reports`() async throws {
    let string =
      "METAR KOKC 011955Z COR 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let metar = try await METAR.from(string: string, as: .faa)
    #expect(metar.isCorrected)
    #expect(metar.observer == .human)
  }

  @Test
  func `parses a correction placed before an ICAO station`() async throws {
    let metar = try await METAR.from(
      string: "METAR COR EGLL 132320Z AUTO 20006KT 9999 NCD 08/06 Q1021",
      as: .icao
    )
    #expect(metar.stationID == "EGLL")
    #expect(metar.isCorrected)
    #expect(metar.correctionLetter == nil)
    #expect(metar.observer == .automated)
  }

  @Test
  func `parses a lettered Canadian correction`() async throws {
    let metar = try await METAR.from(
      string: "METAR CYYZ 132300Z AUTO CCB 20006KT 9SM CLR 08/06 A3021",
      as: .canada
    )
    #expect(metar.isCorrected)
    #expect(metar.correctionLetter == "B")
    #expect(metar.observer == .automated)
  }

  @Test(
    arguments: [
      ("SPECI KMUO 132304Z COR AUTO 35006KT 9SM OVC027 01/M05 A3024", .faa, "AUTO"),
      ("SPECI KMUO 132304Z AUTO COR 35006KT 9SM OVC027 01/M05 A3024", .faa, "COR"),
      ("METAR COR KMUO 132304Z 35006KT 9SM OVC027 01/M05 A3024", .faa, "COR"),
      ("METAR EGLL 132320Z COR AUTO 20006KT 9999 NCD 08/06 Q1021", .icao, "COR"),
      ("METAR EGLL 132320Z AUTO COR 20006KT 9999 NCD 08/06 Q1021", .icao, "COR"),
      ("METAR CYYZ 132300Z COR 20006KT 9SM CLR 08/06 A3021", .canada, "COR"),
      ("METAR CYYZ 132300Z CCA AUTO 20006KT 9SM CLR 08/06 A3021", .canada, "AUTO")
    ] as [(String, ReportStandard, String)]
  )
  func `rejects a correction where the standard does not put it`(
    _ string: String,
    _ standard: ReportStandard,
    _ group: String
  ) async {
    await #expect(throws: Error.unexpectedGroup(group)) {
      try await METAR.from(string: string, as: standard)
    }
  }

  @Test
  func `restores a correction moved by aviationweather_gov`() async throws {
    let string = "METAR EGLL 132320Z COR AUTO 20006KT 9999 NCD 08/06 Q1021"
    let metar = try await METAR.from(string: string, as: .icao, source: .aviationWeatherCenter)

    #expect(metar.isCorrected)
    #expect(metar.observer == .automated)
    #expect(metar.text == string)
    #expect(metar.codedString == "METAR COR EGLL 132320Z AUTO 20006KT 9999 NCD 08/06 Q1021")
  }

  @Test
  func `does not mark uncorrected reports as corrected`() async throws {
    let metar = try await METAR.from(
      string: "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM OVC010 18/16 A2992",
      as: .faa
    )
    #expect(!metar.isCorrected)
  }

  @Test
  func `parses human observed reports`() async throws {
    let string =
      "METAR KOKC 011955Z 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let metar = try await METAR.from(string: string, as: .faa)
    #expect(metar.observer == .human)
  }

  // MARK: - missing reports

  @Test
  func `parses a missing ICAO report`() async throws {
    let string = "METAR COR EGLL 132320Z NIL"
    let metar = try await METAR.from(string: string, as: .icao)

    #expect(metar.isMissing)
    #expect(metar.isCorrected)
    #expect(metar.weather == nil)
    #expect(metar.codedString == string)
  }

  @Test
  func `rejects a missing report where it is not part of the standard`() async {
    await #expect(throws: Error.unexpectedGroup("NIL")) {
      try await METAR.from(string: "METAR KOKC 011955Z NIL", as: .faa)
    }
    await #expect(throws: Error.unexpectedGroup("20006KT")) {
      try await METAR.from(string: "METAR EGLL 132320Z NIL 20006KT", as: .icao)
    }
  }

  // MARK: - strictness

  @Test(arguments: [
    "KOKC 011955Z 22015KT 10SM CLR 18/16 A2992",
    "METAR KOKC 011955Z 22015KT 10SM CLR 18/16 A2992=",
    "  METAR KOKC\t011955Z 22015KT\r\n      10SM CLR 18/16 A2992 =\n"
  ])
  func `ignores how a report was transmitted`(_ string: String) async throws {
    let metar = try await METAR.from(string: string, as: .faa)
    #expect(metar.codedString == "METAR KOKC 011955Z 22015KT 10SM CLR 18/16 A2992")
  }

  @Test(
    arguments: [
      (
        .faa,
        [
          "9999", "CAVOK", "NSC", "NCD", "Q1013", "RERA", "WS R21", "NOSIG", "////SM", "M",
          "R/SNOCLO"
        ]
      ),
      (.icao, ["10SM", "SKC", "CLR", "A2992", "WS RWY21", "BLU", "0800NDV", "R26/0800V1200"]),
      (.canada, ["9999", "CAVOK", "NSC", "Q1013", "RERA", "WS R21", "NOSIG", "R26/0800", "NIL"])
    ] as [(ReportStandard, [String])]
  )
  func `rejects groups of other standards`(
    _ standard: ReportStandard,
    _ groups: [String]
  ) async {
    let stationID = standard == .canada ? "CYYZ" : "KOKC"
    for group in groups {
      await expectForbiddenGroup(in: "METAR \(stationID) 011955Z 22015KT \(group)", as: standard)
    }
  }

  @Test(
    arguments: [
      ("METAR KOKC 321955Z 22015KT", .invalidDate("321955Z")),
      ("METAR KOKC 011955 22015KT", .invalidDate("011955")),
      ("METAR KOKC 011955Z 2215KT 10SM", .invalidWinds("2215KT")),
      ("METAR KOKC 011955Z 22015KT 1/3SM CLR", .invalidVisibility("1/3SM")),
      ("METAR KOKC 011955Z 22015KT 10SM -FG CLR", .invalidWeather("-FG")),
      ("METAR KOKC 011955Z 22015KT 10SM FEW20", .invalidConditions("FEW20")),
      ("METAR KOKC 011955Z 22015KT 10SM CLR 8/6", .invalidTempDewpoint("8/6")),
      ("METAR KOKC 011955Z 22015KT 10SM CLR 08/06 A299", .invalidAltimeter("A299")),
      ("METAR KOKC 011955Z 22015KT 10SM CLR 08/06 A2992 AO2", .unexpectedGroup("AO2")),
      ("METAR KOKC 011955Z 22015KT CLR 10SM", .unexpectedGroup("10SM")),
      ("METAR KOKC 011955Z 22015KT 10SM CLR 08/06 A2992 ==", .unexpectedGroup("=")),
      ("METAR", .badFormat)
    ] as [(String, Error)]
  )
  func `names the first group that does not fit`(_ string: String, _ error: Error) async {
    await #expect(throws: error) { try await METAR.from(string: string, as: .faa) }
  }

  @Test(
    arguments: [
      ("METAR KOKC 011955Z COR 22015KT 10SM VV002 18/16 A2992", .faa),
      ("METAR COR EGLL 011950Z 22015KT 9999 NSC 18/16 Q1021", .icao),
      ("METAR CYYZ 011900Z CCA 22015KT 15SM CLR 18/16 A2992", .canada)
    ] as [(String, ReportStandard)]
  )
  func `accepts a report only under its own standard`(
    _ string: String,
    _ standard: ReportStandard
  ) async throws {
    #expect(try await METAR.from(string: string, as: standard).codedString == string)
    for other in ReportStandard.allCases where other != standard {
      await #expect(throws: Error.self, "under \(other)") {
        try await METAR.from(string: string, as: other)
      }
    }
  }

  @Test(
    arguments: [
      ("SPECI EGLL 132320Z COR AUTO 20006KT 9999 NCD 08/06 Q1021", .icao),
      ("EGLL 132320Z COR 20006KT 9999 NCD 08/06 Q1021", .icao),
      ("METAR COR EGLL 132320Z AUTO 20006KT 9999 NCD 08/06 Q1021", .icao),
      ("METAR KOKC 132320Z COR 20006KT 10SM CLR 08/06 A2992", .faa)
    ] as [(String, ReportStandard)]
  )
  func `accepts a correction from aviationweather_gov`(
    _ string: String,
    _ standard: ReportStandard
  ) async throws {
    let metar = try await METAR.from(string: string, as: standard, source: .aviationWeatherCenter)
    #expect(metar.isCorrected)
  }

  @Test(
    arguments: [
      ("METAR KOKC 132320Z COR AUTO 20006KT 10SM CLR 08/06 A2992", .faa, "AUTO"),
      ("METAR CYYZ 132300Z COR AUTO 20006KT 9SM CLR 08/06 A3021", .canada, "COR")
    ] as [(String, ReportStandard, String)]
  )
  func `moves no correction for standards other than ICAO`(
    _ string: String,
    _ standard: ReportStandard,
    _ group: String
  ) async {
    await #expect(throws: Error.unexpectedGroup(group)) {
      try await METAR.from(string: string, as: standard, source: .aviationWeatherCenter)
    }
  }

  @Test(arguments: [
    "METAR COR EGLL 240720Z AUTO 23011KT 9999 NCD 09/07 Q1022 NOSIG=",
    "METAR COR EGSH 030850Z 07018KT 9999 SCT030 BKN035 03/M03 Q1020 TEMPO 07020G30KT=",
    "METAR EGEO 240720Z NIL="
  ])
  func `parses UK reports as their bulletins carry them`(_ string: String) async throws {
    let metar = try await METAR.from(string: string, as: .icao)
    #expect(metar.codedString + "=" == string)
  }

  @Test(arguments: [
    "METAR KOKC 011955Z AUTO 22015G25KT 180V250 1 1/2SM R17L/2600V3000FT +TSRA BR BKN/// "
      + "OVC010CB 18/16 A2992 RMK AO2 PK WND 28045/15 TSB25 SLP132 T01820159",
    "METAR COR EGLL 011950Z AUTO 240P99GP99KT 210V270 1200 0750SW R27L/P2000U -SHRA //////CB "
      + "M01/// Q1021 RESN WS ALL RWY WM01/H75 R27L/CLRD62 TEMPO FM2000 TL2100 0800 FG VV///",
    "METAR CYYZ 011900Z AUTO CCA 35020G30KT 1 1/2SM R05/2600V5000FT/D -SN VV010 M05/M07 A2992 "
      + "WS RWY24L RMK SF2 SLP150"
  ])
  func `survives truncated and damaged input`(_ report: String) {
    for string in damaged(report) {
      for standard in ReportStandard.allCases {
        _ = try? METARParser.parseSynchronously(
          string,
          as: standard,
          source: .aviationWeatherCenter
        )
      }
    }
  }

  // MARK: - remarks

  @Test
  func `decodes Canadian remarks`() async throws {
    let metar = try await METAR.from(
      string: "SPECI CYYZ 132300Z 31021KT 9SM SCT011 08/06 A3021 RMK SLP132",
      as: .canada
    )
    #expect(metar.issuance == .special)
    #expect(metar.remarks.map(\.remark) == [.seaLevelPressure(1013.2)])
  }

  @Test(
    arguments: [
      ("9999 NSC 18/16 Q1021", .wind), ("22015KT NSC 18/16 Q1021", .visibility),
      ("22015KT 9999 18/16 Q1021", .clouds), ("22015KT 9999 SCT020 /// Q1021", .temperature),
      ("22015KT CAVOK Q1021", .temperature), ("22015KT CAVOK 18/16", .altimeter),
      ("22015KT CAVOK 18/16 NOSIG RMK QFE1010", .altimeter), ("", .wind)
    ] as [(String, SwiftMETAR.Error.RequiredGroup)]
  )
  func `requires the main elements of an ICAO report`(
    _ body: String,
    _ group: SwiftMETAR.Error.RequiredGroup
  ) async {
    await #expect(throws: SwiftMETAR.Error.missingGroup(group)) {
      try await METAR.from(string: "METAR EGLL 011950Z \(body)", as: .icao)
    }
  }

  @Test
  func `accepts slashes for every element of an ICAO report`() async throws {
    let string = "METAR EGLL 011950Z AUTO /////KT //// // ////// ///// Q////"
    let metar = try await METAR.from(string: string, as: .icao)
    #expect(metar.temperature == nil)
    #expect(metar.altimeter == nil)
    #expect(metar.codedString == string)
  }

  @Test
  func `parses empty remarks`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992"
    let observation = try await METAR.from(string: string, as: .faa)
    #expect(observation.remarks.isEmpty)
  }

  @Test(arguments: [
    "PK WND 28045/99", "PK WND 99045/15", "TSB2561", "NEXT 3299", "FN99999999999999999999",
    "SNINCR 99999999999999999999/1"
  ])
  func `keeps a remark with an impossible value as text`(_ remark: String) async throws {
    let metar = try await METAR.from(
      string: "METAR KOKC 011955Z 22015KT 10SM CLR 18/16 A2992 RMK AO2 \(remark)",
      as: .faa
    )
    #expect(
      metar.remarks.map(\.remark) == [
        .observationType(.automatedWithPrecipitation, augmented: false), .unknown(remark)
      ]
    )
    #expect(metar.remarksString == "AO2 \(remark)")
  }

  @Test
  func `keeps ICAO remarks as they are`() async throws {
    let metar = try await METAR.from(
      string: "METAR LTCG 132320Z 31021KT 9999 SCT011 08/06 Q1021 RMK RWY29 28024KT SLP132",
      as: .icao
    )
    #expect(metar.remarks.map(\.remark) == [.unknown("RWY29 28024KT SLP132")])
    #expect(metar.remarksString == "RWY29 28024KT SLP132")
  }
}
