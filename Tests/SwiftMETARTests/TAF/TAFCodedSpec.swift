import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct TAFCodedTests {

  /// A parsed forecast, re-encoded to a coded string and parsed again, should
  /// preserve its forecast values.
  @Test(
    arguments: [
      (
        "TAF KDVT 311746Z 3118/0118 12007KT P6SM -RA SCT030 OVC050 TEMPO 3118/3119 4SM RA BR "
          + "BKN020 OVC040 FM311900 13008KT P6SM VCSH SCT030 OVC050 FM312200 12009KT P6SM SCT030 "
          + "BKN060 FM010800 23010KT P6SM -SHRA VCTS SCT040 OVC050CB PROB30 0108/0112 4SM -TSRA "
          + "BR OVC040CB", .faa
      ),
      (
        "TAF KBLV 251800Z 2515/2615 14005KT 8000 BR FEW030 QNH2960INS WND 27010KT AFT 2602 "
          + "TN04/2611Z BECMG 2614/2615 29008KT 3200 -RA OVC030 620304 610909 520004 QNH2958INS "
          + "TX14/2521Z LAST NO AMDS AFT 2522 NEXT 2609", .faa
      ),
      (
        "TAF VABB 251700Z 2518/2624 09008KT 4000 HZ NSC TN24/2521Z TX33/2609Z "
          + "BECMG 2600/2600 CAVOK PROB30 TEMPO 2606/2700 -TSRA FEW025CB", .icao
      ),
      (
        "TAF CYFB 251140Z 2512/2612 04025G45KT WS015/12060KT 1/2SM +SN VV003 TEMPO 2514/2518 "
          + "P6SM NSW RMK NXT FCST BY 251800Z", .canada
      )
    ] as [(String, ReportStandard)]
  )
  func `coded string reparses to same values`(
    _ string: String,
    _ standard: ReportStandard
  ) async throws {
    let original = try await TAF.from(string: string, as: standard)
    let reparsed = try await TAF.from(string: original.codedString, as: standard)

    #expect(reparsed.standard == original.standard)
    #expect(reparsed.airportID == original.airportID)
    #expect(reparsed.originDate == original.originDate)
    #expect(reparsed.status == original.status)
    #expect(reparsed.temperatures == original.temperatures)
    #expect(reparsed.remarksString == original.remarksString)
    #expect(withoutText(reparsed.groups) == withoutText(original.groups))
  }

  @Test
  func `encodes and decodes with its standard via Codable`() throws {
    let coded = "TAF KSFO 121720Z 1218/1318 09010KT P6SM FEW020 FM130200 05005KT P6SM SCT040"
    let data = try JSONEncoder().encode(try TAF(coded: coded, as: .faa))
    #expect(
      try JSONDecoder().decode([String: String].self, from: data) == [
        "standard": "faa", "text": coded
      ]
    )

    let decoded = try JSONDecoder().decode(TAF.self, from: data)
    #expect(decoded.standard == .faa)
    #expect(decoded.codedString == coded)
  }

  @Test(arguments: [
    #""TAF EGLL 121720Z 1218/1318 09010KT CAVOK""#,
    #"{"text": "TAF EGLL 121720Z 1218/1318 09010KT CAVOK"}"#,
    #"{"standard": "canada", "text": "TAF EGLL 121720Z 1218/1318 09010KT CAVOK"}"#
  ])
  func `does not decode a forecast that is not valid under its standard`(_ json: String) {
    #expect(throws: DecodingError.self) {
      try JSONDecoder().decode(TAF.self, from: Data(json.utf8))
    }
  }

  @Test(
    arguments: [
      ("1318/1418 05005KT P6SM SCT040 WS020/18040KT", .faa),
      ("FM130200 05005KT P6SM SCT040", .faa),
      ("TEMPO 1318/1320 4SM RA BR BKN020 OVC040", .faa),
      ("BECMG 1318/1320 24010KT 9999 NSW SKC QNH2992INS WND 27010KT AFT 1322", .faa),
      ("TEMPO 1318/1320 540009", .faa),
      ("PROB40 TEMPO 1318/1324 0800 FZFG VV001", .icao),
      ("BECMG 1318/1320 24010KT CAVOK", .icao),
      ("TEMPO 1318/1320 9999 NSW", .icao),
      ("FM131830 24010KT WS010/18040KT P6SM SKC", .canada)
    ] as [(String, ReportStandard)]
  )
  func `decodes and re-encodes a group`(_ coded: String, _ standard: ReportStandard) throws {
    let group = try TAF.Group(coded: coded, as: standard)
    #expect(group.standard == standard)
    #expect(group.codedString == coded)

    let data = try JSONEncoder().encode(group)
    #expect(try JSONDecoder().decode(TAF.Group.self, from: data) == group)
  }

  @Test(
    arguments: [
      ("BECMG 1318/1320 24010KT P6SM SKC", .faa, .unexpectedGroup("BECMG")),
      ("TEMPO 1318/1320 9999 NSW TX10/1312Z", .icao, .unexpectedGroup("TX10/1312Z")),
      ("TEMPO 1318/1320 P6SM NSW RMK NXT", .canada, .unexpectedGroup("RMK")),
      ("", .icao, .badFormat)
    ] as [(String, ReportStandard, SwiftMETAR.Error)]
  )
  func `rejects a group that the standard does not allow`(
    _ coded: String,
    _ standard: ReportStandard,
    _ error: SwiftMETAR.Error
  ) {
    #expect(throws: error) { try TAF.Group(coded: coded, as: standard) }
  }

  @Test
  func `decodes concurrently without crashing`() async throws {
    let forecasts = [
      try TAF(coded: "TAF KSFO 121720Z 1218/1318 09010KT 1 1/2SM -RA VV002CB", as: .faa),
      try TAF(
        coded: "TAF KBLV 121720Z 1218/1318 09010KT 9999 VA SKC VA000100 620304 520004 "
          + "QNH2992INS SN FEW000 TX04/1220Z FN12345",
        as: .faa
      ),
      try TAF(
        coded: "TAF EGLL 121720Z 1218/1318 09010KT CAVOK TX04/1220Z PROB30 TEMPO 1300/1303 "
          + "0400 FG",
        as: .icao
      ),
      try TAF(
        coded: "TAF CYYZ 121740Z 1218/1318 09010KT WS010/18040KT P6SM SKC RMK NXT FCST BY 130000Z",
        as: .canada
      )
    ]
    try await expectConcurrentDecoding(of: forecasts)
    try await expectConcurrentDecoding(of: forecasts.flatMap(\.groups))
  }

  /// The raw text of a group is not part of what it forecasts.
  private func withoutText(_ groups: [TAF.Group]) -> [TAF.Group] {
    groups.map { group in
      var group = group
      group.text = nil
      return group
    }
  }
}
