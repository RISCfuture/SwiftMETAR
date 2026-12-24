import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct WindChangeTests {
  @Test
  func `parses a WND VRB06KT AFT 2707 remark`() async throws {
    let string = """
      TAF KLUF
          261200Z 2612/2718 VRB06KT 9999 SKC QNH2974INS
          BECMG 2621/2622 24012G18KT 9999 FEW300 QNH2978INS WND VRB06KT AFT 2707
          TX39/2621Z TN24/2612Z
      """
    let forecast = try await TAF.from(string: string, as: .faa)

    #expect(
      forecast.groups[1].remarks.map(\.remark).contains(
        .windChange(wind: .variable(speed: .knots(6)), after: Date().this(day: 27, hour: 7)!)
      )
    )
  }

  @Test
  func `parses a WND 14006KT AFT 2701 remark`() async throws {
    let string = """
      TAF KSKF
          261800Z 2618/2800 19008KT 9999 SKC QNH2988INS WND 14006KT AFT 2701
          BECMG 2711/2712 VRB03KT 9999 SCT015 QNH3001INS
          BECMG 2714/2715 18007KT 9999 FEW030 QNH2988INS
          TX35/2622Z TN21/2712Z
      """
    let forecast = try await TAF.from(string: string, as: .faa)

    #expect(
      forecast.groups[0].remarks.map(\.remark).contains(
        .windChange(
          wind: .direction(140, speed: .knots(6)),
          after: Date().this(day: 27, hour: 1)!
        )
      )
    )
  }

  @Test
  func `resolves a change in the month after the TAF is issued`() async throws {
    let forecast = try await TAF.from(
      string: "TAF KSKF 311800Z 3118/0124 19008KT 9999 SKC QNH2988INS WND 14006KT AFT 0101",
      on: try iso8601("2026-12-31T18:00:00Z"),
      as: .faa
    )
    guard case .windChange(_, let after) = forecast.groups[0].remarks.first?.remark else {
      Issue.record("Expected a wind change remark")
      return
    }
    #expect(after.date == (try iso8601("2027-01-01T01:00:00Z")))
  }
}
