import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct METARXMLTests {
  private static let time = "2024-01-01T19:55:00Z"

  private func parse(
    _ entries: [[String: String]],
    as standard: ReportStandard
  ) async -> [XMLParseResult<METAR>] {
    await METAR.from(xml: cacheXML("METAR", entries: entries), as: standard)
      .reduce(into: []) { $0.append($1) }
  }

  @Test
  func `parses the raw text of each entry`() async throws {
    let texts = [
      "METAR KOKC 011955Z AUTO 22015G25KT 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/16 A2992 RMK AO2",
      "SPECI KJFK 311530Z 36010KT 10SM FEW250 25/18 A3001"
    ]
    let results = await parse(
      [
        [
          "raw_text": texts[0], "station_id": "KOKC", "observation_time": Self.time,
          "visibility_statute_mi": "0.75"
        ],
        ["raw_text": texts[1], "observation_time": "2023-12-31T15:30:00.000Z"]
      ],
      as: .faa
    )
    let metars = try results.map { try $0.get() }

    #expect(metars.map(\.text) == texts)
    #expect(metars.map(\.codedString) == texts)
    #expect(metars.map(\.standard) == [.faa, .faa])
    #expect(
      metars.map(\.date) == [
        try Date(Self.time, strategy: .iso8601),
        try Date("2023-12-31T15:30:00Z", strategy: .iso8601)
      ]
    )
  }

  @Test
  func `parses a correction as aviationweather.gov writes it`() async throws {
    let text = "METAR EGLL 011950Z COR AUTO 24010KT 9999 NCD 08/06 Q1021"
    let results = await parse([["raw_text": text, "observation_time": Self.time]], as: .icao)
    let metar = try #require(results.first).get()

    #expect(metar.isCorrected)
    #expect(metar.text == text)
  }

  @Test
  func `parses raw text in CDATA`() async throws {
    let text = "METAR EGLL 011950Z 24010KT CAVOK 08/06 Q1021"
    let results = await parse(
      [["raw_text": "<![CDATA[\(text)]]>", "observation_time": Self.time]],
      as: .icao
    )
    #expect(try results.map { try $0.get().text } == [text])
  }

  @Test
  func `fails after the last whole entry if the XML is cut off`() async throws {
    let text = "METAR EGLL 011950Z 24010KT CAVOK 08/06 Q1021"
    let entry = ["raw_text": text, "observation_time": Self.time]
    let xml = cacheXML("METAR", entries: [entry, entry])
    let end = try #require(xml.range(of: Data("</METAR>".utf8), options: .backwards))
    let results = await METAR.from(xml: xml[..<end.lowerBound], as: .icao)
      .reduce(into: []) { $0.append($1) }

    try #require(results.count == 2)
    #expect(try results[0].get().text == text)
    #expect(throws: (any Swift.Error).self) { try results[1].get() }
    if case .failure(_, let rawText) = results[1] { #expect(rawText == text) }
  }

  @Test(arguments: ["", "Service Unavailable"])
  func `fails input that is not XML`(_ input: String) async {
    let results = await METAR.from(xml: Data(input.utf8), as: .icao)
      .reduce(into: []) { $0.append($1) }

    #expect(results.count == 1)
    #expect(throws: (any Swift.Error).self) { try results.first?.get() }
  }

  @Test(
    arguments: [
      (["observation_time": time], .badFormat),
      (
        ["raw_text": "METAR KOKC 011955Z 22015KT 10SM CLR 18/16 A2992"],
        .invalidDate("")
      ),
      (
        [
          "raw_text": "METAR KOKC 011955Z 22015KT 10SM CLR 18/16 A2992",
          "observation_time": "yesterday"
        ], .invalidDate("yesterday")
      ),
      (
        [
          "raw_text": "METAR EGLL 011950Z 24010KT CAVOK 08/06 Q1021", "observation_time": time
        ], .unexpectedGroup("CAVOK")
      )
    ] as [([String: String], SwiftMETAR.Error)]
  )
  func `fails an entry it cannot parse and goes on`(
    _ entry: [String: String],
    _ error: SwiftMETAR.Error
  ) async throws {
    let valid = [
      "raw_text": "METAR KSFO 011956Z 24010KT 10SM CLR 08/06 A2992", "observation_time": Self.time
    ]
    let results = await parse([entry, valid], as: .faa)

    try #require(results.count == 2)
    #expect(throws: error) { try results[0].get() }
    if case .failure(_, let text) = results[0] { #expect(text == entry["raw_text"]) }
    #expect(try results[1].get().stationID == "KSFO")
  }
}
