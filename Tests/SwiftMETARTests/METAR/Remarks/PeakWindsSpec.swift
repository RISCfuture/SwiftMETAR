import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct PeakWindsTests {
  @Test
  func `parses a PK WND 28045/15 remark`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM CLR 18/16 A2992 RMK AO2 PK WND 28045/15"
    let observation = try await METAR.from(string: string, as: .faa)

    let date = Date().this(day: 1, hour: 19, minute: 15)!

    #expect(
      observation.remarks.map(\.remark).contains(
        .peakWinds(.direction(280, speed: .knots(45), gust: nil), time: date)
      )
    )
  }

  @Test
  func `parses a PK WND 28045/1215 remark`() async throws {
    let string =
      "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM CLR 18/16 A2992 RMK AO2 PK WND 28045/1215"
    let observation = try await METAR.from(string: string, as: .faa)

    let date = Date().this(day: 1, hour: 12, minute: 15)!

    #expect(
      observation.remarks.map(\.remark).contains(
        .peakWinds(.direction(280, speed: .knots(45), gust: nil), time: date)
      )
    )
  }

  @Test
  func `parses a peak wind at the start of the hour`() async throws {
    let observation = try await METAR.from(
      string: "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM CLR 18/16 A2992 RMK AO2 PK WND 28045/00",
      as: .faa
    )

    #expect(
      observation.remarks.map(\.remark).contains(
        .peakWinds(
          .direction(280, speed: .knots(45), gust: nil),
          time: Date().this(day: 1, hour: 19)!
        )
      )
    )
  }

  @Test(arguments: [
    ("CWII 240000Z", "26023/2351", "2026-12-23T23:51:00Z"),
    ("CWII 010000Z", "26023/2351", "2026-11-30T23:51:00Z"),
    ("CWII 231715Z", "33035/38", "2026-12-23T16:38:00Z"),
    ("CWII 240000Z", "33035/38", "2026-12-23T23:38:00Z"),
    ("CWII 231715Z", "33035/1715", "2026-12-23T17:15:00Z"),
    ("CWII 240455Z", "14034/0457", "2026-12-24T04:57:00Z")
  ])
  func `resolves a peak wind to the last such time as of the report`(
    _ header: String,
    _ group: String,
    _ expected: String
  ) async throws {
    let observation = try await METAR.from(
      string: "METAR \(header) AUTO 28021KT M10/M12 RMK PK WND \(group)",
      on: try iso8601("2026-12-24T08:00:00Z"),
      as: .canada
    )
    guard case .peakWinds(_, let time)? = observation.remarks.first?.remark else {
      Issue.record("Expected a peak wind, got \(observation.remarks)")
      return
    }
    #expect(time.date == (try iso8601(expected)))
  }
}
