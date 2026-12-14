import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct ConditionsTests {
  @Test
  func `parses sky clear`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SKC 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .skyClear)
  }

  @Test
  func `parses sky clear below 12000`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR CLR 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .clear)
  }

  @Test
  func `parses few at 400`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR FEW004 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .few(400))
  }

  @Test
  func `parses scattered towering cumulus at 2300`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SCT023TCU 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .scattered(2300, type: .toweringCumulus))
  }

  @Test
  func `parses broken at 10500`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR BKN105 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .broken(10_500))
  }

  @Test
  func `parses overcast at 25000`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR OVC250 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .overcast(25_000))
  }

  @Test
  func `parses vertical visibility 100`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR VV001 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 1)
    #expect(conditions[0] == .indefinite(100))
  }

  @Test
  func `parses few at 1200 and scattered at 4600`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR FEW012 SCT046 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 2)
    #expect(conditions[0] == .few(1200))
    #expect(conditions[1] == .scattered(4600))
  }

  @Test
  func `parses scattered at 3300 and broken at 8500`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SCT033 BKN085 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 2)
    #expect(conditions[0] == .scattered(3300))
    #expect(conditions[1] == .broken(8500))
  }

  @Test
  func `parses scattered at 1800 and overcast cumulonimbus at 3200`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SCT018 OVC032CB 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 2)
    #expect(conditions[0] == .scattered(1800))
    #expect(conditions[1] == .overcast(3200, type: .cumulonimbus))
  }

  @Test
  func `parses scattered at 900 and 2400 and broken at 4800`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 180V250 3/4SM R17L/2600FT +TSRA BR SCT009 SCT024 BKN048 18/16 A2992 RMK AO2 TSB25 TS OHD MOV E SLP132"
    let conditions = try await METAR.from(string: string).conditions

    #expect(conditions.count == 3)
    #expect(conditions[0] == .scattered(900))
    #expect(conditions[1] == .scattered(2400))
    #expect(conditions[2] == .broken(4800))
  }

  @Test
  func `emits canonical coded strings`() {
    #expect(Condition.clear.codedString == "CLR")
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
    .skyClear,
    .noSignificantClouds,
    .cavok,
    .few(2000),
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
      string: "METAR LEAG 132300Z AUTO 35004KT 320V020 9999 FEW020/// 13/10 Q1028"
    )
    #expect(metar.conditions == [.few(2000, type: nil)])

    let multiple = try await METAR.from(
      string: "METAR EDFM 132320Z AUTO 22004KT 190V250 9999 // FEW045/// OVC051/// 08/04 Q1021"
    )
    #expect(multiple.conditions == [.few(4500, type: nil), .overcast(5100, type: nil)])
    #expect(multiple.weather?.isEmpty == true)
  }

  @Test(
    arguments: [
      "//////", "//////CB", "//////TCU", "/////////", "///015", "///015CB", "///015///", "FEW///",
      "BKN///TCU", "OVC//////", "VV///", "///CB"
    ]
  )
  func `omits cloud groups lacking an amount or height`(_ group: String) async throws {
    let metar = try await METAR.from(
      string: "METAR RORS 132300Z AUTO 35018KT 9999 FEW005 \(group) 23/22 Q1014"
    )
    #expect(metar.conditions == [.few(500)])
  }

  @Test
  func `parses a report whose only cloud group is unobserved`() async throws {
    let metar = try await METAR.from(
      string: "METAR RORS 132300Z AUTO 35018KT 9999 //////TCU 23/22 Q1014"
    )
    #expect(metar.conditions.isEmpty)
    #expect(metar.temperature == 23)
  }

  @Test
  func `parses a fully unobserved automated report`() async throws {
    let metar = try await METAR.from(
      string: "METAR EHJR 132325Z AUTO 27021KT //// // ///////// 10/07 Q1017"
    )
    #expect(metar.visibility == nil)
    #expect(metar.weather?.isEmpty == true)
    #expect(metar.conditions.isEmpty)
    #expect(metar.temperature == 10)
  }

  @Test
  func `parses unobserved weather followed by an unobserved cloud group`() async throws {
    let metar = try await METAR.from(
      string: "METAR ETNH 132320Z AUTO 25003KT 9999 // ////// 00/00 Q1015"
    )
    #expect(metar.weather?.isEmpty == true)
    #expect(metar.conditions.isEmpty)
    #expect(metar.altimeter == .hPa(1015))
  }

  @Test
  func `rejects invalid coded strings`() {
    #expect(throws: Error.self) { try Condition(coded: "XYZ") }
    #expect(throws: Error.self) { try Condition(coded: "") }
    #expect(throws: Error.self) { try Condition(coded: "VV002CB") }
  }

  @Test
  func `round trips through Codable`() throws {
    let condition = Condition.broken(5000, type: .cumulonimbus)
    let data = try JSONEncoder().encode(condition)

    #expect(String(data: data, encoding: .utf8) == #""BKN050CB""#)
    #expect(try JSONDecoder().decode(Condition.self, from: data) == condition)
  }
}
