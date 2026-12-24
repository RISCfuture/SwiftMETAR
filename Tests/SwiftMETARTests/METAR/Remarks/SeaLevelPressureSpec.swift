import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct SeaLevelPressureTests {
  @Test(
    arguments: [
      ("SLP201", Float(1020.1)),
      ("SLP499", Float(1049.9)),
      ("SLP500", Float(950.0)),
      ("SLP982", Float(998.2))
    ]
  )
  func `parses an SLPppp remark and re-encodes it`(_ coded: String, _ pressure: Float) async throws
  {
    let string = "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM CLR 18/16 A2992 RMK AO2 \(coded)"
    let observation = try await METAR.from(string: string, as: .faa)

    #expect(observation.remarks.map(\.remark).contains(.seaLevelPressure(pressure)))
    #expect(Remark.coded(seaLevelPressure: pressure) == coded)
  }

  @Test
  func `parses an SLPNO remark`() async throws {
    let string = "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM CLR 18/16 A2992 RMK AO2 SLPNO"
    let observation = try await METAR.from(string: string, as: .faa)

    #expect(observation.remarks.map(\.remark).contains(.seaLevelPressure(nil)))
  }
}
