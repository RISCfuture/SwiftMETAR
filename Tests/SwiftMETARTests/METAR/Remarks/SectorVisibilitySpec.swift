import Foundation
import NumberKit
import Testing

@testable import SwiftMETAR

@Suite
struct SectorVisibilityTests {
  @Test
  func `parses a VIS NE 2 1/2 remark`() async throws {
    let string = "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM CLR 18/16 A2992 RMK AO2 VIS NE 2 1/2"
    let observation = try await METAR.from(string: string, as: .faa)

    #expect(
      observation.remarks.map(\.remark).contains(
        .sectorVisibility(direction: .northeast, distance: 5 / 2 as Ratio)
      )
    )
  }

  @Test(arguments: ["11/2", "1/0"])
  func `leaves a fraction that is not less than one as text`(_ distance: String) async throws {
    let string = "METAR CYQR 240521Z 31005KT 6SM BR OVC003 M21/M23 A2994 RMK VIS E \(distance)"
    let observation = try await METAR.from(string: string, as: .canada)

    #expect(observation.remarks.map(\.remark) == [.unknown("VIS E \(distance)")])
  }
}
