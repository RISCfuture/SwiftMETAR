import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct PeriodTests {
  @Test(
    arguments: [
      // Issued on the 31st, and on December 31.
      (
        "TAF KDVT 311746Z 3118/0124 12007KT P6SM SKC TEMPO 3123/0101 4SM BR FM010000 12008KT P6SM "
          + "SKC FM010800 23010KT P6SM SKC PROB30 0108/0112 2SM BR",
        .faa, "2026-12-31T17:46:00Z",
        [
          "2026-12-31T18:00:00Z/2027-01-02T00:00:00Z", "2026-12-31T23:00:00Z/2027-01-01T01:00:00Z",
          "2027-01-01T00:00:00Z", "2027-01-01T08:00:00Z",
          "2027-01-01T08:00:00Z/2027-01-01T12:00:00Z"
        ]
      ),
      // The forecast starts in the month after it was issued.
      (
        "TAF EGLL 312300Z 0100/0206 09008KT CAVOK BECMG 0108/0110 23010KT PROB40 TEMPO 0200/0203 "
          + "4000 BR",
        .icao, "2026-10-31T23:00:00Z",
        [
          "2026-11-01T00:00:00Z/2026-11-02T06:00:00Z", "2026-11-01T08:00:00Z/2026-11-01T10:00:00Z",
          "2026-11-02T00:00:00Z/2026-11-02T03:00:00Z"
        ]
      ),
      // Issued in February, in a common year and a leap year.
      (
        "TAF CYYZ 281740Z 2818/0124 09010KT P6SM SKC TEMPO 2822/2824 3SM BR FM010800 23010KT "
          + "P6SM SKC",
        .canada, "2027-02-28T17:40:00Z",
        [
          "2027-02-28T18:00:00Z/2027-03-02T00:00:00Z", "2027-02-28T22:00:00Z/2027-03-01T00:00:00Z",
          "2027-03-01T08:00:00Z"
        ]
      ),
      (
        "TAF CYYZ 281740Z 2818/2924 09010KT P6SM SKC FM290800 23010KT P6SM SKC",
        .canada, "2028-02-28T17:40:00Z",
        ["2028-02-28T18:00:00Z/2028-03-01T00:00:00Z", "2028-02-29T08:00:00Z"]
      ),
      // Issued at the first minute of a month, for a period that had already begun.
      (
        "TAF AMD KBLV 010000Z 3123/0204 09010KT 9999 SKC QNH2992INS FM010300 23010KT 9999 SKC "
          + "QNH2992INS",
        .faa, "2027-01-01T00:00:00Z",
        ["2026-12-31T23:00:00Z/2027-01-02T04:00:00Z", "2027-01-01T03:00:00Z"]
      )
    ] as [(String, ReportStandard, String, [String])]
  )
  func `resolves dates on both sides of a month boundary`(
    _ string: String,
    _ standard: ReportStandard,
    _ issued: String,
    _ periods: [String]
  ) async throws {
    let issued = try iso8601(issued)
    let xml = cacheXML(
      "TAF",
      entries: [["raw_text": string, "issue_time": issued.formatted(.iso8601)]]
    )
    let forecast = try await TAF.from(string: string, on: issued, as: standard)
    let entries = await TAF.from(xml: xml, as: standard).reduce(into: []) { $0.append($1) }

    #expect(forecast.originDate == issued)
    #expect(try forecast.groups.map { try dates(of: $0.period) } == periods)
    #expect(try entries.first?.get().groups == forecast.groups)
    #expect(forecast.codedString == string)
  }

  @Test(arguments: ["TEMPO 3121/3102", "BECMG 0101/3103"])
  func `rejects a period that ends before it starts, next to a month boundary`(
    _ period: String
  ) async throws {
    let issued = try iso8601("2026-12-31T05:00:00Z")
    await #expect(throws: SwiftMETAR.Error.invalidPeriod(String(period.dropFirst(6)))) {
      try await TAF.from(
        string: "TAF MGPB 310500Z 3106/0106 00000KT CAVOK \(period) 8000",
        on: issued,
        as: .icao
      )
    }
  }

  /// The start of a period, and its end if it has one.
  private func dates(of period: TAF.Group.Period) throws -> String {
    switch period {
      case .from(let start): try #require(start.date).formatted(.iso8601)
      case .range(let period), .temporary(let period, _), .becoming(let period),
        .probability(_, let period):
        "\(period.dateInterval.start.formatted(.iso8601))/\(period.dateInterval.end.formatted(.iso8601))"
    }
  }

  @Test
  func `parses a day of issue that the reference month does not have`() async throws {
    let forecast = try await TAF.from(
      string: "TAF EGLL 312320Z 0100/0206 09008KT CAVOK",
      on: try iso8601("2026-11-01T00:10:00Z"),
      as: .icao
    )
    #expect(forecast.originDate == (try iso8601("2026-10-31T23:20:00Z")))
    #expect(
      try forecast.groups.map { try dates(of: $0.period) }
        == ["2026-11-01T00:00:00Z/2026-11-02T06:00:00Z"]
    )
  }

  @Test(arguments: ["2524/2618", "FM252400", "TEMPO 2524/2602", "PROB30 2524/2602"])
  func `rejects hour 24 at the start of a period`(_ coded: String) {
    #expect(throws: Error.self) { try TAF.Group.Period(coded: coded) }
  }

  @Test(arguments: ["PROB20 2515/2615", "PROB30 TEMPO", "PROB30"])
  func `rejects invalid probabilities`(_ coded: String) {
    #expect(throws: Error.self) { try TAF.Group.Period(coded: coded) }
  }

  @Test
  func `throws an error for a BECMG whose end date precedes its start date`() async throws {
    let string = """
      TAF COR SPJL 241715Z 2418/2518 32018KT 9999 BKN020 TX17/2419Z TN04/2510Z TEMPO 2418/2422 \
      32022G35KT SCT020TCU SCT100 BECMG 2423/2224 23007KT FM250300 VRB02KT 9999 SCT020
      """
    let referenceDate = Calendar.current.date(
      from: .init(year: 2025, month: 8, day: 24, hour: 18, minute: 0, second: 0)
    )

    await #expect {
      try await TAF.from(string: string, on: referenceDate, as: .icao)
    } throws: { error in
      guard let swiftMETARError = error as? SwiftMETAR.Error,
        case .invalidPeriod = swiftMETARError
      else { return false }
      return true
    }
  }

  @Test(arguments: [
    "2515/2615", "FM261500", "TEMPO 2515/2615", "BECMG 2515/2615", "PROB30 2515/2615",
    "PROB30 TEMPO 2515/2615", "PROB40 TEMPO 2515/2524", "2500/2524"
  ])
  func `round trips coded string`(_ coded: String) throws {
    #expect(try TAF.Group.Period(coded: coded).codedString == coded)
  }

  @Test
  func `round trips through Codable`() throws {
    let coded = "PROB30 2515/2615"
    let period = try TAF.Group.Period(coded: coded)
    let data = try JSONEncoder().encode(period)

    #expect(try JSONDecoder().decode(TAF.Group.Period.self, from: data).codedString == coded)
  }
}
