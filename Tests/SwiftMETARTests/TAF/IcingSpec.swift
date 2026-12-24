import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct IcingConditionsTests {
  @Test
  func `parses icing conditions`() async throws {
    let string = """
      TAF KBLV 251800Z
          2515/2615 14005KT 8000 BR FEW030 QNH2960INS
          BECMG 2614/2615 29008KT 3200 -RA OVC030 620304 610909 QNH2958INS
          BECMG 2614/2615 30008KT 9999 SKC QNH2950INS
      """
    let forecast = try await TAF.from(string: string, as: .faa)
    #expect(forecast.groups[0].icing.isEmpty)
    #expect(
      forecast.groups[1].icing == [
        .init(type: .lightRime, base: 3000, depth: 4000),
        .init(type: .lightMixed, base: 9000, depth: 9000)
      ]
    )
    #expect(forecast.groups[2].icing.isEmpty)
  }

  @Test
  func `emits canonical coded strings`() {
    #expect(Icing(type: .lightRime, base: 3000, depth: 4000).codedString == "620304")
    #expect(Icing(type: .lightMixed, base: 9000, depth: 9000).codedString == "610909")
    #expect(Icing(type: .traceNone, base: 0, depth: 0).codedString == "600000")
    #expect(Icing(type: .severeClear, base: 9900, depth: 9000).codedString == "690999")
  }

  @Test(arguments: [
    Icing(type: .lightRime, base: 3000, depth: 4000),
    Icing(type: .lightMixed, base: 9000, depth: 9000),
    Icing(type: .traceNone, base: 0, depth: 0),
    Icing(type: .severeClear, base: 9900, depth: 9000)
  ])
  func `round trips coded string`(_ icing: Icing) throws {
    #expect(try Icing(coded: icing.codedString) == icing)
  }

  @Test
  func `round trips through Codable`() throws {
    let icing = Icing(type: .lightRime, base: 3000, depth: 4000)
    let data = try JSONEncoder().encode(icing)

    #expect(String(data: data, encoding: .utf8) == #""620304""#)
    #expect(try JSONDecoder().decode(Icing.self, from: data) == icing)
  }
}
