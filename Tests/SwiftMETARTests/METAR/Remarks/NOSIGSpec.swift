import Foundation
import NumberKit
import Testing

@testable import SwiftMETAR

@Suite
struct NOSIGTests {
  @Test
  func `parses a NOSIG remark`() async throws {
    let string = "KJFK 121951Z 22013KT 10SM FEW250 22/13 A3034 RMK NOSIG"
    let observation = try await METAR.from(string: string)

    #expect(observation.remarks.map(\.remark).contains(.nosig))
    #expect(observation.trends.isEmpty)
  }

  @Test
  func `parses a body NOSIG as a trend in lenient mode`() async throws {
    let string = "LOWK 031520Z AUTO VRB01KT 9999 NCD 05/02 Q1005 NOSIG"
    let observation = try await METAR.from(string: string, lenientRemarks: true)

    #expect(observation.trends == [.noSignificantChange])
    #expect(!observation.remarks.map(\.remark).contains(.nosig))
  }
}
