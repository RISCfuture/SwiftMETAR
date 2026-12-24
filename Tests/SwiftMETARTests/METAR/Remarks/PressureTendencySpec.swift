import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct PressureTendencyTests {
  @Test(
    arguments: [
      ("52032", .steadyUp, 3.2),
      ("57032", .steadyDown, -3.2),
      ("50006", .inflectedDown, 0.6),
      ("55011", .inflectedUp, -1.1)
    ] as [(String, Remark.PressureCharacter, Float)]
  )
  func `parses a rise or fall in pressure`(
    _ group: String,
    _ character: Remark.PressureCharacter,
    _ change: Float
  ) async throws {
    let string = "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM CLR 18/16 A2992 RMK AO2 \(group)"
    let observation = try await METAR.from(string: string, as: .faa)

    #expect(
      observation.remarks.map(\.remark).contains(
        .pressureTendency(character: character, change: change)
      )
    )
  }
}
