import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct SupplementaryInformationTests {
  @Test
  func `parses recent weather`() async throws {
    let metar = try await METAR.from(
      string: "METAR LFBU 132330Z AUTO VRB02KT 3300 -RA BR SCT002 SCT006 BKN009 11/10 Q1027 RERA"
    )

    #expect(
      metar.recentWeather == [.init(intensity: .moderate, descriptor: nil, phenomena: [.rain])]
    )
  }

  @Test
  func `parses recent weather with a descriptor`() async throws {
    let metar = try await METAR.from(
      string: "METAR EGLL 132320Z 20006KT 9999 NCD 08/06 Q1021 RETSRA REFZUP"
    )

    #expect(metar.recentWeather.map(\.descriptor) == [.thunderstorms, .freezing])
    #expect(metar.recentWeather.last?.phenomena == [.unknownPrecipitation])
  }

  @Test
  func `parses unobservable recent weather and sea surface`() async throws {
    let string = "METAR EHJR 132325Z AUTO 27021KT 10/07 Q1017 RE// W11/H19"
    let metar = try await METAR.from(string: string)

    #expect(metar.recentWeather.isEmpty)
    #expect(
      metar.seaSurface
        == .init(temperature: 11, stateOfSea: nil, significantWaveHeight: 19)
    )
  }

  @Test
  func `parses runway wind shear`() async throws {
    let string =
      "METAR LECO 132300Z 16006KT 0200 FG NSC 06/06 Q1029 WS R21 WS R03 NOSIG"
    let metar = try await METAR.from(string: string)

    #expect(metar.runwayWindshear == [.runway("21"), .runway("03")])
    #expect(metar.trends == [.noSignificantChange])
  }

  @Test
  func `parses wind shear on all runways`() async throws {
    let metar = try await METAR.from(
      string: "METAR LECO 132300Z 16006KT 9999 NSC 06/06 Q1029 WS ALL RWY"
    )

    #expect(metar.runwayWindshear == [.allRunways])
  }

  @Test(
    arguments: [
      ("W15/S2", 15, METAR.SeaSurface.StateOfSea.smooth, nil),
      ("WM01/S3", -1, .slight, nil),
      ("W12/H75", 12, nil, 75),
      ("W///S4", nil, .moderate, nil),
      ("W///H///", nil, nil, nil),
      ("W12///", 12, nil, nil)
    ] as [(String, Int8?, METAR.SeaSurface.StateOfSea?, UInt16?)]
  )
  func `parses sea surface groups`(
    _ group: String,
    _ temperature: Int8?,
    _ state: METAR.SeaSurface.StateOfSea?,
    _ height: UInt16?
  ) async throws {
    let metar = try await METAR.from(
      string: "METAR EHMG 132325Z AUTO VRB15KT 9999 10/07 Q1017 \(group)"
    )

    #expect(
      metar.seaSurface
        == .init(temperature: temperature, stateOfSea: state, significantWaveHeight: height)
    )
  }

  @Test
  func `converts sea surface values to measurements`() throws {
    let seaSurface = try METAR.SeaSurface(coded: "W12/H75")

    #expect(seaSurface.temperatureMeasurement == .init(value: 12, unit: .celsius))
    #expect(seaSurface.significantWaveHeightMeasurement?.converted(to: .meters).value == 7.5)
  }

  @Test
  func `parses a reported runway state`() async throws {
    let string =
      "SPECI USDD 132332Z 31010MPS 7000 -SHSN DRSN SCT009CB M09/M12 Q1021 R22/690323 NOSIG"
    let metar = try await METAR.from(string: string)

    #expect(
      metar.runwayStates == [
        .init(
          runwayID: "22",
          condition: .reported(
            deposit: .slush,
            extent: .from51To100Percent,
            depth: .millimeters(3),
            friction: .coefficient(23)
          )
        )
      ]
    )
  }

  @Test(
    arguments: [
      (
        "R08/811050", "08",
        METAR.RunwayState.Condition.reported(
          deposit: .compactedSnow,
          extent: .upTo10Percent,
          depth: .millimeters(10),
          friction: .coefficient(50)
        )
      ),
      ("R24L/CLRD62", "24L", .cleared(friction: .coefficient(62))),
      ("R/SNOCLO", nil, .closedBySnow),
      ("R88/CLRD95", nil, .cleared(friction: .good)),
      ("R33//////", "33", .reported(deposit: nil, extent: nil, depth: nil, friction: nil)),
      (
        "R10/4/9794", "10",
        .reported(deposit: .drySnow, extent: nil, depth: .millimeters(350), friction: .mediumGood)
      ),
      (
        "R10/9298//", "10",
        .reported(
          deposit: .frozenRuts,
          extent: .from11To25Percent,
          depth: .fortyCentimetersOrMore,
          friction: nil
        )
      )
    ] as [(String, String?, METAR.RunwayState.Condition)]
  )
  func `parses runway state groups`(
    _ group: String,
    _ runwayID: String?,
    _ condition: METAR.RunwayState.Condition
  ) throws {
    let state = try METAR.RunwayState(coded: group)

    #expect(state == .init(runwayID: runwayID, condition: condition))
  }

  @Test
  func `rejects runway states with undefined codes`() {
    #expect(throws: Error.badFormat) { try METAR.RunwayState(coded: "R22/699192") }
  }

  @Test
  func `parses a military color state`() async throws {
    let metar = try await METAR.from(
      string: "METAR EHDL 132325Z AUTO 23006KT 9999 OVC031 07/06 Q1018 BLU"
    )

    #expect(metar.colorState == .init(color: .blue, isBlack: false))
  }

  @Test(arguments: ["BLU+", "BLACK", "BLUE"])
  func `rejects undefined color states`(_ coded: String) {
    #expect(throws: Error.badFormat) { try METAR.ColorState(coded: coded) }
  }

  @Test
  func `rejects trailing groups that are not supplementary information in strict mode`() async {
    await #expect(throws: Error.self) {
      try await METAR.from(string: "METAR EHDL 132325Z AUTO 23006KT 9999 OVC031 07/06 Q1018 XYZ")
    }
  }
}
