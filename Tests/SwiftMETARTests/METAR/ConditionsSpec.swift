import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct ConditionsTests {
  @Test
  func `parses sky clear`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SKC 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .skyClear)
  }

  @Test
  func `parses sky clear below 12000`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR CLR 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .clear)
  }

  @Test
  func `parses few at 400`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR FEW004 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .few(400))
  }

  @Test
  func `parses scattered towering cumulus at 2300`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SCT023TCU 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .scattered(2300, type: .toweringCumulus))
  }

  @Test
  func `parses broken at 10500`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR BKN105 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .broken(10_500))
  }

  @Test
  func `parses overcast at 25000`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC250 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .overcast(25_000))
  }

  @Test
  func `parses vertical visibility 100`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR VV001 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .indefinite(100))
  }

  @Test
  func `parses few at 1200 and scattered at 4600`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR FEW012 SCT046 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 2)
    #expect(conditions[0] == .few(1200))
    #expect(conditions[1] == .scattered(4600))
  }

  @Test
  func `parses scattered at 3300 and broken at 8500`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SCT033 BKN085 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 2)
    #expect(conditions[0] == .scattered(3300))
    #expect(conditions[1] == .broken(8500))
  }

  @Test
  func `parses scattered at 1800 and overcast cumulonimbus at 3200`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SCT018 OVC032CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 2)
    #expect(conditions[0] == .scattered(1800))
    #expect(conditions[1] == .overcast(3200, type: .cumulonimbus))
  }

  @Test
  func `parses scattered at 900 and 2400 and broken at 4800`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SCT009 SCT024 BKN048 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string, as: .faa).conditions

    #expect(conditions.count == 3)
    #expect(conditions[0] == .scattered(900))
    #expect(conditions[1] == .scattered(2400))
    #expect(conditions[2] == .broken(4800))
  }

  @Test
  func `emits canonical coded strings`() {
    #expect(Condition.clear.codedString == "CLR")
    #expect(Condition.clearBelow(25_000).codedString == "CLR BLO 250")
    #expect(Condition.noCloudDetected.codedString == "NCD")
    #expect(Condition.skyClear.codedString == "SKC")
    #expect(Condition.noSignificantClouds.codedString == "NSC")
    #expect(Condition.cavok.codedString == "CAVOK")
    #expect(Condition.few(2000).codedString == "FEW020")
    #expect(Condition.scattered(2300, type: .toweringCumulus).codedString == "SCT023TCU")
    #expect(Condition.broken(5000, type: .cumulonimbus).codedString == "BKN050CB")
    #expect(Condition.overcast(25_000).codedString == "OVC250")
    #expect(Condition.indefinite(200).codedString == "VV002")
  }

  @Test(arguments: [
    Condition.clear,
    .clearBelow(25_000),
    .noCloudDetected,
    .skyClear,
    .noSignificantClouds,
    .cavok,
    .few(2000),
    .indefinite(400, type: .cumulonimbus),
    .scattered(2300, type: .toweringCumulus),
    .broken(5000, type: .cumulonimbus),
    .overcast(25_000),
    .indefinite(200)
  ])
  func `round trips coded string`(_ condition: Condition) throws {
    #expect(try Condition(coded: condition.codedString) == condition)
  }

  @Test
  func `parses a layer with an unobservable type`() async throws {
    let metar = try await METAR.from(
      string: "METAR LEAG 132300Z AUTO 35004KT 320V020 9999 FEW020/// 13/10 Q1028",
      as: .icao
    )
    #expect(metar.conditions == [.few(2000, type: .notObserved)])

    let multiple = try await METAR.from(
      string: "METAR EDFM 132320Z AUTO 22004KT 190V250 9999 // FEW045/// OVC051/// 08/04 Q1021",
      as: .icao
    )
    #expect(
      multiple.conditions == [.few(4500, type: .notObserved), .overcast(5100, type: .notObserved)]
    )
    #expect(multiple.weather == nil)
  }

  @Test(
    arguments: [
      ("//////", .unknownAmount(nil)),
      ("//////CB", .unknownAmount(nil, type: .cumulonimbus)),
      ("/////////", .unknownAmount(nil, type: .notObserved)),
      ("///015", .unknownAmount(1500)),
      ("///015TCU", .unknownAmount(1500, type: .toweringCumulus)),
      ("///015///", .unknownAmount(1500, type: .notObserved)),
      ("FEW///", .few(nil)),
      ("BKN///TCU", .broken(nil, type: .toweringCumulus)),
      ("OVC//////", .overcast(nil, type: .notObserved))
    ] as [(String, Condition)]
  )
  func `keeps cloud groups lacking an amount or height`(
    _ group: String,
    _ condition: Condition
  ) async throws {
    let metar = try await METAR.from(
      string: "METAR RORS 132300Z AUTO 35018KT 9999 FEW005 \(group) 23/22 Q1014",
      as: .icao
    )
    #expect(metar.conditions == [.few(500), condition])
    #expect(condition.codedString == group)
    #expect(condition.heightMeasurement?.value == (group.contains("015") ? 1500 : nil))
  }

  @Test(
    arguments: [
      ("///", .unknownAmount(nil)), ("///CB", .unknownAmount(nil, type: .cumulonimbus))
    ] as [(String, Condition)]
  )
  func `parses an unobserved layer shortened to three slashes`(
    _ group: String,
    _ condition: Condition
  ) async throws {
    let metar = try await METAR.from(
      string: "METAR RORS 132300Z AUTO 35018KT 9999 // \(group) 23/22 Q1014",
      as: .icao
    )
    #expect(metar.conditions == [condition])
  }

  @Test(
    arguments: [
      ("SKC", .canada, [.skyClear]), ("NCD", .canada, [.noCloudDetected]),
      ("CLR BLO 250", .canada, [.clearBelow(25_000)]),
      ("FEW010 VV020", .canada, [.few(1000), .indefinite(2000)]),
      ("BKN///", .faa, [.broken(nil)]), ("VV///", .icao, [.indefinite(nil)]),
      ("VV002", .faa, [.indefinite(200)]),
      (
        "FEW001 FEW002 FEW003 SCT004 SCT005 BKN006", .faa,
        [.few(100), .few(200), .few(300), .scattered(400), .scattered(500), .broken(600)]
      ),
      (
        "FEW001 SCT002 BKN003 OVC004", .icao,
        [.few(100), .scattered(200), .broken(300), .overcast(400)]
      )
    ] as [(String, ReportStandard, [Condition])]
  )
  func `parses the sky conditions of a standard`(
    _ groups: String,
    _ standard: ReportStandard,
    _ conditions: [Condition]
  ) async throws {
    let report = [
      .faa: "METAR KOKC 011955Z 22015KT 1SM \(groups) 18/16 A2992",
      .icao: "METAR EGLL 011955Z 22015KT 1500 \(groups) 18/16 Q1021",
      .canada: "METAR CYYZ 011955Z 22015KT 1SM \(groups) 18/16 A2992"
    ][standard]!
    let metar = try await METAR.from(
      string: report,
      as: standard
    )
    #expect(metar.conditions == conditions)
  }

  @Test(
    arguments: [
      ("CLR CLR", .faa), ("FEW010 VV020", .faa), ("FEW010 VV020", .icao), ("//////", .canada),
      ("FEW010///", .faa), ("FEW001 FEW002 SCT003 SCT004 BKN005", .icao),
      ("FEW001 FEW002 FEW003 SCT004 SCT005 BKN006 BKN007", .faa)
    ] as [(String, ReportStandard)]
  )
  func `rejects sky conditions outside the standard`(
    _ groups: String,
    _ standard: ReportStandard
  ) async {
    let stationID = standard == .canada ? "CYYZ" : "KOKC"
    let last = String(groups.split(separator: " ").last!)
    await #expect(throws: Error.unexpectedGroup(last)) {
      try await METAR.from(
        string: "METAR \(stationID) 011955Z 22015KT \(groups)",
        as: standard
      )
    }
  }

  @Test
  func `rejects a layer followed by an absence of clouds`() async {
    await #expect(throws: Error.self) {
      try await METAR.from(
        string: "METAR OMAA 240430Z 17004KT 9999 SCT045 NSC 19/06 Q1021",
        as: .icao
      )
    }
  }

  @Test
  func `parses a fully unobserved automated report`() async throws {
    let metar = try await METAR.from(
      string: "METAR EHJR 132325Z AUTO 27021KT //// // ///////// 10/07 Q1017",
      as: .icao
    )
    #expect(metar.visibility == .notRecorded)
    #expect(metar.weather == nil)
    #expect(metar.conditions == [.unknownAmount(nil, type: .notObserved)])
    #expect(metar.temperature == 10)
  }

  @Test
  func `parses unobserved weather followed by an unobserved cloud group`() async throws {
    let metar = try await METAR.from(
      string: "METAR ETNH 132320Z AUTO 25003KT 9999 // ////// 00/00 Q1015",
      as: .icao
    )
    #expect(metar.weather == nil)
    #expect(metar.conditions == [.unknownAmount(nil)])
    #expect(metar.altimeter == .hPa(1015))
  }

  @Test
  func `rejects invalid coded strings`() {
    #expect(throws: Error.self) { try Condition(coded: "XYZ") }
    #expect(throws: Error.self) { try Condition(coded: "") }
    #expect(throws: Error.self) { try Condition(coded: "VV002TCU") }
  }

  @Test
  func `round trips through Codable`() throws {
    let condition = Condition.broken(5000, type: .cumulonimbus)
    let data = try JSONEncoder().encode(condition)

    #expect(String(data: data, encoding: .utf8) == #""BKN050CB""#)
    #expect(try JSONDecoder().decode(Condition.self, from: data) == condition)
  }
}
