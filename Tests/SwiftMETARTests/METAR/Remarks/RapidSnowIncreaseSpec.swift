import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct RapidSnowIncreaseTests {
  @Test
  func `parses an SNINCR 2/10 remark`() async throws {
    let string = "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM CLR 18/16 A2992 RMK AO2 SNINCR 2/10"
    let observation = try await METAR.from(string: string, as: .faa)

    #expect(observation.remarks.map(\.remark).contains(.rapidSnowIncrease(2, totalDepth: 10)))
  }
}
