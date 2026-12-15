import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct TemperaturesTests {
  @Test
  func `preserves temperatures before a temporary group`() async throws {
    let change = "TEMPO 1506/1512 02008KT SCT020 BKN100"
    let forecast = try await TAF.from(
      string: "TAF RPLC 150500Z 1506/1612 09008KT 9999 SCT020 TX33/1506Z TN24/1521Z\n" + change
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
      coded: "TAF RPLC 150500Z 1506/1612 09008KT 9999 SCT020 TX33/1506Z "
        + "BECMG 1512/1514 02008KT TN24/1521Z"
    )
    #expect(forecast.temperatures.map(\.value) == [33, 24])
    #expect(forecast.groups.last?.period.codedString == "BECMG 1512/1514")
  }

  @Test(arguments: ["TEMPO", "BECMG", "PROB30"], ["", "TX33/1506Z "])
  func `rejects a change marker that ends the forecast`(_ marker: String, _ temperature: String)
    throws
  {
    #expect(throws: SwiftMETAR.Error.invalidPeriod(marker)) {
      try TAF(coded: "TAF RPLC 150500Z 1506/1612 09008KT 9999 SCT020 " + temperature + marker)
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
          TX33/2522Z TN16/2514Z T18/2517Z
      """
    let forecast = try await TAF.from(string: string)
    #expect(
      forecast.temperatures == [
        .init(type: .maximum, value: 33, time: Date().this(day: 25, hour: 22)!),
        .init(type: .minimum, value: 16, time: Date().this(day: 25, hour: 14)!),
        .init(type: nil, value: 18, time: Date().this(day: 25, hour: 17)!),
      ]
    )
  }
}
