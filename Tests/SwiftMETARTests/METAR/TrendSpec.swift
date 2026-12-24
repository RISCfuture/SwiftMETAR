import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct TrendTests {
  private static let referenceDate = zuluCal.date(
    from: .init(year: 2026, month: 12, day: 13)
  )!

  private func trends(_ string: String) async throws -> [METAR.Trend] {
    try await METAR.from(string: string, on: Self.referenceDate, as: .icao).trends
  }

  private func forecast(_ trend: METAR.Trend) throws -> METAR.Trend.Forecast {
    switch trend {
      case .becoming(let forecast), .temporary(let forecast): forecast
      case .noSignificantChange: throw Failure.noForecast
    }
  }

  /// Day, hour, and minute of a resolved time, for comparison.
  private func clock(_ time: DateComponents?) -> [Int]? {
    time.map { [$0.day!, $0.hour!, $0.minute!] }
  }

  @Test
  func `parses NOSIG as a trend instead of a remark`() async throws {
    let metar = try await METAR.from(
      string: "METAR LFKB 132330Z AUTO 21006KT 190V250 CAVOK 10/05 Q1018 NOSIG",
      as: .icao
    )

    #expect(metar.trends == [.noSignificantChange])
    #expect(!metar.remarks.map(\.remark).contains(.nosig))
  }

  @Test
  func `parses a temporary change with weather and clouds`() async throws {
    let string =
      "METAR LFBP 132330Z AUTO 17004KT 9999 BKN035 BKN048 OVC054 10/10 Q1029 TEMPO 4500 -SHRA BKN008 SCT020TCU"
    let trend = try #require(try await trends(string).first)

    guard case .temporary(let forecast) = trend else {
      Issue.record("Expected a TEMPO trend, got \(trend)")
      return
    }
    #expect(forecast.visibility == .equal(.meters(4500)))
    #expect(
      forecast.weather == [
        .init(intensity: .light, descriptor: .showering, phenomena: [.rain])
      ]
    )
    #expect(
      forecast.conditions == [.broken(800, type: nil), .scattered(2000, type: .toweringCumulus)]
    )
    #expect(forecast.wind == nil)
  }

  @Test
  func `parses consecutive change groups`() async throws {
    let string =
      "METAR LFBM 132330Z AUTO 21002KT 0800 FG FEW004 08/08 Q1029 TEMPO 0500 FG BECMG BKN003"
    let trends = try await trends(string)

    #expect(trends.count == 2)
    let tempo = try forecast(trends[0])
    #expect(tempo.visibility == .equal(.meters(500)))
    #expect(tempo.weather?.first?.phenomena == [.fog])
    #expect(tempo.conditions.isEmpty)

    let becoming = try forecast(trends[1])
    #expect(becoming.weather == nil)
    #expect(becoming.conditions == [.broken(300, type: nil)])
  }

  @Test
  func `parses winds in a change group`() async throws {
    let string = "METAR LFMI 132330Z AUTO 28012KT CAVOK 09/06 Q1023 BECMG 33020G30KT"
    let trend = try #require(try await trends(string).first)

    #expect(try forecast(trend).wind == .direction(330, speed: .knots(20), gust: .knots(30)))
  }

  @Test
  func `reports CAVOK in a change group`() async throws {
    let string = "METAR LFPG 132330Z 21006KT 9999 FEW020 10/05 Q1018 BECMG AT0100 24010KT CAVOK"
    let forecast = try forecast(try #require(try await trends(string).first))

    #expect(clock(forecast.at) == [14, 1, 0])
    #expect(forecast.conditions == [.cavok])
    #expect(forecast.visibility == .greaterThan(.meters(9999)))
    #expect(forecast.weather?.isEmpty == true)
  }

  @Test
  func `resolves change times onto the observation day`() async throws {
    let string =
      "METAR LTCG 132320Z 31021KT 9999 -SHRA SCT011 BKN025 08/06 Q1021 TEMPO FM0000 3500 SHRA BR BKN006 BKN025 RMK RWY29 28024KT"
    let metar = try await METAR.from(string: string, on: Self.referenceDate, as: .icao)

    let forecast = try forecast(try #require(metar.trends.first))
    #expect(clock(forecast.from) == [14, 0, 0])
    #expect(metar.remarksString == "RWY29 28024KT")
  }

  @Test
  func `resolves a time earlier than the observation to the next day`() async throws {
    let string =
      "METAR ZSFZ 132300Z 28003MPS 250V310 4000 BR FEW001 BKN008 17/16 Q1019 BECMG TL0010 BKN015"
    let forecast = try forecast(try #require(try await trends(string).first))

    #expect(clock(forecast.until) == [14, 0, 10])
  }

  @Test
  func `treats 2400 as the next day and NSW as no weather`() async throws {
    let string =
      "METAR LTCB 132250Z 21001KT 4500 -SHRA BR BKN009 BKN025 06/06 Q1022 BECMG TL2400 9999 NSW"
    let forecast = try forecast(try #require(try await trends(string).first))

    #expect(clock(forecast.until) == [14, 0, 0])
    #expect(forecast.weather?.isEmpty == true)
    #expect(METAR.Trend.becoming(forecast).codedString == "BECMG TL2400 9999 NSW")
  }

  @Test(
    arguments: [
      ("BECMG", .unexpectedGroup("BECMG")),
      ("TEMPO NOSIG", .unexpectedGroup("NOSIG")),
      ("NOSIG BECMG BKN003", .unexpectedGroup("BECMG")),
      ("BECMG BKN003 NOSIG", .unexpectedGroup("NOSIG")),
      ("BECMG AT0100 TL0200 BKN003", .unexpectedGroup("TL0200")),
      ("BECMG BKN003 0500", .unexpectedGroup("0500")),
      ("BECMG TL0000 BKN003", .unexpectedGroup("TL0000")),
      ("TEMPO VRB05KT", .unexpectedGroup("VRB05KT")),
      ("NOSIG BLU", .unexpectedGroup("BLU"))
    ] as [(String, Error)]
  )
  func `rejects incomplete and misplaced trends`(_ trend: String, _ error: Error) async {
    await #expect(throws: error) {
      try await METAR.from(string: "METAR EGXX 132320Z 9999 08/06 Q1021 \(trend)", as: .icao)
    }
  }

  private enum Failure: Swift.Error {
    case noForecast
  }
}
