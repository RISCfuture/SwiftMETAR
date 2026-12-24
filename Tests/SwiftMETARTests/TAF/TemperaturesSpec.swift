import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct TemperaturesTests {
  @Test
  func `preserves temperatures before a temporary group`() async throws {
    let change = "TEMPO 1506/1512 02008KT SCT020 BKN100"
    let forecast = try await TAF.from(
      string: "TAF RPLC 150500Z 1506/1612 09008KT 9999 SCT020 TX33/1506Z TN24/1521Z\n" + change,
      as: .icao
    )

    #expect(forecast.temperatures.map(\.value) == [33, 24])
    #expect(forecast.groups.count == 2)
    let group = try #require(forecast.groups.last)
    #expect(group.period.codedString == "TEMPO 1506/1512")
    #expect(group.text == change)
  }

  @Test
  func `keeps temperatures on both sides of a change group`() throws {
    let forecast = try TAF(
      coded: "TAF KBLV 150500Z 1506/1612 09008KT 9999 SCT020 QNH3007INS TX33/1506Z "
        + "BECMG 1512/1514 02008KT 9999 SKC QNH3007INS TN24/1521Z",
      as: .faa
    )
    #expect(forecast.temperatures.map(\.value) == [33, 24])
    #expect(forecast.groups.last?.period.codedString == "BECMG 1512/1514")
  }

  @Test(arguments: ["TEMPO", "BECMG", "PROB30"], ["", "TX33/1506Z "])
  func `rejects a change marker that ends the forecast`(_ marker: String, _ temperature: String)
    throws
  {
    #expect(throws: SwiftMETAR.Error.invalidPeriod(marker)) {
      try TAF(
        coded: "TAF RPLC 150500Z 1506/1612 09008KT 9999 SCT020 " + temperature + marker,
        as: .icao
      )
    }
  }

  @Test
  func `parses temperatures`() async throws {
    let string = """
      TAF KFHU 251400Z
          2514/2620 25009KT 9999 FEW300 QNH3007INS
          BECMG 2515/2516 35009KT 9999 FEW300 QNH3007INS
          BECMG 2519/2520 32012G18KT 9999 SKC 510005 QNH2998INS
          BECMG 2616/2617 07009KT 9999 SKC QNH3009INS
          BECMG 2618/2619 23010G15KT 9999 SKC 510005 QNH3007INS
          TX33/2522Z TNM06/2514Z
      """
    let forecast = try await TAF.from(string: string, as: .faa)
    #expect(
      forecast.temperatures == [
        .init(type: .maximum, value: 33, time: Date().this(day: 25, hour: 22)!),
        .init(type: .minimum, value: -6, time: Date().this(day: 25, hour: 14)!)
      ]
    )
  }

  @Test
  func `resolves a temperature in the month after the TAF is issued`() throws {
    let forecast = try TAFParser.parseSynchronously(
      "TAF EGLL 311700Z 3118/0124 09008KT CAVOK TX09/0114Z TN02/3124Z TNM01/0106Z",
      on: try iso8601("2026-12-31T17:00:00Z"),
      as: .icao
    )
    #expect(
      forecast.temperatures.map(\.time.date) == [
        try iso8601("2027-01-01T14:00:00Z"),
        try iso8601("2027-01-01T00:00:00Z"),
        try iso8601("2027-01-01T06:00:00Z")
      ]
    )
  }

  @Test
  func `tells a temperature just below zero from zero`() async throws {
    let string = "TAF UUDD 240642Z 2406/2512 16006MPS 3000 BR OVC003 TX00/2412Z TNM00/2503Z"
    let forecast = try await TAF.from(string: string, as: .icao)

    #expect(forecast.temperatures.map(\.value) == [0, 0])
    #expect(forecast.temperatures.map(\.isMinusZero) == [false, true])
    #expect(forecast.codedString == string)
  }
}
