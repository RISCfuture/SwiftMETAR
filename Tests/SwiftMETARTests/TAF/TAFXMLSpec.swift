import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct TAFXMLTests {
  private func parse(
    _ entries: [[String: String]],
    as standard: ReportStandard
  ) async -> [XMLParseResult<TAF>] {
    await TAF.from(xml: cacheXML("TAF", entries: entries), as: standard)
      .reduce(into: []) { $0.append($1) }
  }

  @Test
  func `parses the raw text of each entry`() async throws {
    let text =
      "TAF KORD 312330Z 0100/0206 13012KT P6SM BKN100 WS020/35035KT TEMPO 0102/0104 3SM TSRA "
      + "BKN020CB AMD NOT SKED"
    let results = await parse(
      [
        [
          "raw_text": text, "station_id": "KORD", "issue_time": "2023-12-31T23:30:00Z",
          "remarks": "AMD"
        ]
      ],
      as: .faa
    )
    let forecast = try #require(results.first).get()

    #expect(forecast.text == text)
    #expect(forecast.codedString == text)
    #expect(forecast.originDate == (try Date("2023-12-31T23:30:00Z", strategy: .iso8601)))
    #expect(forecast.covers(try Date("2024-01-01T12:00:00Z", strategy: .iso8601)))
  }

  @Test
  func `fails an entry it cannot parse and goes on`() async throws {
    let issueTime = "2024-01-02T11:30:00Z"
    let text = "TAF SBBI 021130Z 0212/0312 33006KT CAVOK RMK PEQ"
    let results = await parse(
      [
        ["issue_time": issueTime],
        ["raw_text": text, "issue_time": issueTime],
        ["raw_text": "TAF EGLL 021130Z NIL", "issue_time": issueTime]
      ],
      as: .icao
    )

    try #require(results.count == 3)
    #expect(throws: SwiftMETAR.Error.badFormat) { try results[0].get() }
    #expect(throws: SwiftMETAR.Error.unexpectedGroup("RMK")) { try results[1].get() }
    if case .failure(_, let rawText) = results[1] { #expect(rawText == text) }
    #expect(try results[2].get().status == .missing)
  }
}
