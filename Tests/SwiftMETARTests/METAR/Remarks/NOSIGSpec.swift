import Foundation
import NumberKit
import Testing

@testable import SwiftMETAR

@Suite
struct NOSIGTests {
  @Test
  func `parses a NOSIG remark`() async throws {
    let string = "KJFK 121951Z 22013KT 10SM FEW250 22/13 A3034 RMK NOSIG"
    let observation = try await METAR.from(string: string, as: .faa)

    #expect(observation.remarks.map(\.remark).contains(.nosig))
    #expect(observation.trends.isEmpty)
  }
}
