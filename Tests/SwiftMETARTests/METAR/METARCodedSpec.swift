import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct METARCodedTests {

  /// A parsed observation, re-encoded to a coded string and parsed again, should
  /// preserve its meteorological fields (the coded form is canonical, so the raw
  /// text may differ but the decoded values must not).
  @Test(
    arguments: [
      ("METAR KSFO 121953Z 03015KT 10SM FEW020 SCT200 18/12 A2992 RMK AO2 SLP132", .faa),
      (
        "METAR KOKC 011955Z AUTO 27020G35KT 3/4SM R17L/2600FT +TSRA BR OVC010CB 18/ A2992 "
          + "RMK AO2 TSB25", .faa
      ),
      ("SPECI LFPG 121947Z 25008KT 9999 2000NE BKN015 OVC025 M02/M05 Q1013", .icao),
      ("METAR LFPG 121951Z VRB03KT CAVOK 22/13 Q1001", .icao),
      ("METAR COR EGLL 132320Z AUTO 20006KT 9999 NCD 08/06 Q1021 NOSIG", .icao),
      ("METAR EHJR 132325Z AUTO 27021KT //// // FEW045 ///// Q1017 RE// W10/H///", .icao),
      ("METAR LFBM 132330Z AUTO /////KT 0800 R27/1000U FG FEW004 08/08 Q////", .icao),
      ("METAR LFBP 132330Z AUTO 17004KT 9999 BKN035 10/10 Q1029 TEMPO 4500 -SHRA SCT020TCU", .icao),
      ("METAR LTCB 132250Z 21001KT 4500 -SHRA BR BKN009 06/06 Q1022 BECMG TL2400 9999 NSW", .icao),
      ("METAR LFMI 132330Z AUTO 28012KT CAVOK 09/06 Q1023 BECMG AT0100 33020G30KT CAVOK", .icao),
      ("METAR LFBU 132330Z AUTO VRB02KT 3300 -RA BR SCT002 11/10 Q1027 RERA REFZRA NOSIG", .icao),
      ("METAR LECO 132300Z 16006KT 0200 FG NSC 06/06 Q1029 WS R21 NOSIG", .icao),
      (
        "SPECI USDD 132332Z 31010MPS 7000 -SHSN SCT009CB M09/M12 Q1021 W12/H75 R22/690323 "
          + "R24L/CLRD62 R/SNOCLO TEMPO FM0000 TL0100 0800 FG", .icao
      ),
      (
        "METAR CYYZ 132300Z AUTO CCA 35020G30KT 1 1/2SM R05/2600V5000FT/D -SN BLSN FEW008 "
          + "VV010 M05/M07 A2992 WS RWY24L RMK SF2 SLP150", .canada
      )
    ] as [(String, ReportStandard)]
  )
  func `coded string reparses to same values`(
    _ string: String,
    _ standard: ReportStandard
  ) async throws {
    let original = try await METAR.from(string: string, as: standard)
    let reparsed = try await METAR.from(string: original.codedString, as: standard)

    #expect(reparsed.standard == original.standard)
    #expect(reparsed.stationID == original.stationID)
    #expect(reparsed.isCorrected == original.isCorrected)
    #expect(reparsed.observer == original.observer)
    #expect(reparsed.calendarDate.day == original.calendarDate.day)
    #expect(reparsed.calendarDate.hour == original.calendarDate.hour)
    #expect(reparsed.wind == original.wind)
    #expect(reparsed.visibility == original.visibility)
    #expect(reparsed.minimumVisibility == original.minimumVisibility)
    #expect(reparsed.weather == original.weather)
    #expect(reparsed.conditions == original.conditions)
    #expect(reparsed.runwayVisibility == original.runwayVisibility)
    #expect(reparsed.temperature == original.temperature)
    #expect(reparsed.dewpoint == original.dewpoint)
    #expect(reparsed.altimeter == original.altimeter)
    #expect(reparsed.recentWeather == original.recentWeather)
    #expect(reparsed.runwayWindshear == original.runwayWindshear)
    #expect(reparsed.seaSurface == original.seaSurface)
    #expect(reparsed.runwayStates == original.runwayStates)
    #expect(reparsed.trends == original.trends)
  }

  @Test(
    arguments: [
      ("METAR KSFO 121953Z 03015KT 10SM CLR 18/12 A2992", .faa),
      ("METAR EGLL 132320Z AUTO 20006KT 9999 NCD 08/06 Q1021", .icao),
      ("METAR EHJR 132325Z AUTO 27021KT //// // ///////// 10/07 Q1017", .icao),
      (
        "METAR LFBM 132330Z AUTO 21002KT 0800 FG BKN004/// //////CB 08/08 Q1029 "
          + "TEMPO 0500 FG VV///", .icao
      ),
      ("METAR LFBM 132330Z AUTO 210P99GP99KT 1200 0750 // ////// ///// Q//// RE//", .icao),
      ("METAR CYYZ 132300Z CCC 35020KT 3SM R05/P6000FT/U -SN OVC008 M05/ A2992 WS ALL RWY", .canada)
    ] as [(String, ReportStandard)]
  )
  func `writes a report back as it was coded`(
    _ string: String,
    _ standard: ReportStandard
  ) async throws {
    #expect(try await METAR.from(string: string, as: standard).codedString == string)
  }

  @Test
  func `encodes and decodes with its standard via Codable`() throws {
    let coded = "METAR EGLL 121950Z 03015KT 9999 FEW020 18/12 Q1012"
    let data = try JSONEncoder().encode(try METAR(coded: coded, as: .icao))
    #expect(
      try JSONDecoder().decode([String: String].self, from: data) == [
        "standard": "icao", "text": coded
      ]
    )

    let decoded = try JSONDecoder().decode(METAR.self, from: data)
    #expect(decoded.standard == .icao)
    #expect(decoded.codedString == coded)
  }

  @Test(arguments: [
    #""METAR EGLL 121950Z 03015KT 9999 FEW020 18/12 Q1012""#,
    #"{"text": "METAR EGLL 121950Z 03015KT 9999 FEW020 18/12 Q1012"}"#,
    #"{"standard": "faa", "text": "METAR EGLL 121950Z 03015KT 9999 FEW020 18/12 Q1012"}"#
  ])
  func `does not decode a report that is not valid under its standard`(_ json: String) {
    #expect(throws: DecodingError.self) {
      try JSONDecoder().decode(METAR.self, from: Data(json.utf8))
    }
  }

  /// The synchronous `Codable` decode path parses each coded string with the
  /// shared parsers. Decoding concurrently from many tasks must neither crash
  /// nor corrupt results, guarding against the regex-construction data race the
  /// coded-string representation originally introduced.
  @Test
  func `decodes concurrently without crashing`() async throws {
    let reports = [
      try METAR(coded: "METAR KSFO 121953Z 03015KT 10SM FEW020 18/12 A2992 RMK AO2", as: .faa),
      try METAR(coded: "METAR EGLL 121950Z AUTO 03015KT 9999 NCD 18/12 Q1012 NOSIG", as: .icao),
      try METAR(
        coded: "METAR CYYZ 121900Z CCA 03015KT 1 1/2SM -SN VV010 M05/M07 A2992",
        as: .canada
      )
    ]
    try await expectConcurrentDecoding(of: reports)
  }
}
