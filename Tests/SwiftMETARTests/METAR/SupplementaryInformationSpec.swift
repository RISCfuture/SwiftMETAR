import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct SupplementaryInformationTests {
  @Test
  func `parses recent weather`() async throws {
    let metar = try await METAR.from(
      string: "METAR LFBU 132330Z AUTO VRB02KT 3300 -RA BR SCT002 SCT006 BKN009 11/10 Q1027 RERA",
      as: .icao
    )

    #expect(
      metar.recentWeather == [.init(intensity: .moderate, descriptor: nil, phenomena: [.rain])]
    )
  }

  @Test
  func `parses recent weather with a descriptor`() async throws {
    let metar = try await METAR.from(
      string: "METAR EGLL 132320Z 20006KT 9999 NCD 08/06 Q1021 RETSRA REFZUP",
      as: .icao
    )

    #expect(metar.recentWeather?.map(\.descriptor) == [.thunderstorms, .freezing])
    #expect(metar.recentWeather?.last?.phenomena == [.unknownPrecipitation])
  }

  @Test
  func `parses unobservable recent weather and sea surface`() async throws {
    let string = "METAR EHJR 132325Z AUTO 27021KT 9999 NCD 10/07 Q1017 RE// W11/H19"
    let metar = try await METAR.from(string: string, as: .icao)

    #expect(metar.recentWeather == nil)
    #expect(
      metar.seaSurface
        == .init(temperature: 11, stateOfSea: nil, significantWaveHeight: 19)
    )
  }

  @Test
  func `parses runway wind shear`() async throws {
    let string =
      "METAR LECO 132300Z 16006KT 0200 FG NSC 06/06 Q1029 WS R21 WS R03 NOSIG"
    let metar = try await METAR.from(string: string, as: .icao)

    #expect(metar.runwayWindshear == [.runway("21"), .runway("03")])
    #expect(metar.trends == [.noSignificantChange])
  }

  @Test
  func `parses wind shear on all runways`() async throws {
    let metar = try await METAR.from(
      string: "METAR LECO 132300Z 16006KT 9999 NSC 06/06 Q1029 WS ALL RWY",
      as: .icao
    )

    #expect(metar.runwayWindshear == [.allRunways])
  }

  @Test
  func `parses Canadian runway wind shear`() async throws {
    let string = "METAR CYYZ 132300Z 16006KT 15SM CLR 06/06 A2992 WS RWY24L"
    let metar = try await METAR.from(string: string, as: .canada)

    #expect(metar.runwayWindshear == [.runway("24L")])
    #expect(metar.codedString == string)
  }

  @Test(arguments: [
    "RERA RESN REGR RESG", "REBR", "RE-RA", "RESHPL", "REUPRA", "WS R21 RERA", "W12///", "R33//////"
  ])
  func `rejects malformed or misplaced supplementary groups`(_ groups: String) async {
    await expectForbiddenGroup(in: "METAR LECO 132300Z 9999 06/06 Q1029 \(groups)", as: .icao)
  }

  @Test(
    arguments: [
      ("W15/S2", 15, METAR.SeaSurface.StateOfSea.smooth, nil),
      ("WM01/S3", -1, .slight, nil),
      ("W12/H75", 12, nil, 75),
      ("W///S4", nil, .moderate, nil),
      ("W12/S/", 12, nil, nil)
    ] as [(String, Int8?, METAR.SeaSurface.StateOfSea?, UInt16?)]
  )
  func `parses sea surface groups`(
    _ group: String,
    _ temperature: Int8?,
    _ state: METAR.SeaSurface.StateOfSea?,
    _ height: UInt16?
  ) async throws {
    let metar = try await METAR.from(
      string: "METAR EHMG 132325Z AUTO VRB15KT 9999 NCD 10/07 Q1017 \(group)",
      as: .icao
    )

    #expect(
      metar.seaSurface
        == .init(temperature: temperature, stateOfSea: state, significantWaveHeight: height)
    )
  }

  @Test
  func `tells an unobserved wave height from an unobserved state of sea`() throws {
    for group in ["W17/H///", "W17/S/"] {
      #expect(try METAR.SeaSurface(coded: group).codedString == group)
    }
  }

  @Test
  func `tells a sea-surface temperature just below zero from zero`() throws {
    let seaSurface = try METAR.SeaSurface(coded: "WM00/S3")

    #expect(seaSurface.temperature == 0)
    #expect(seaSurface.isTemperatureMinusZero)
    #expect(seaSurface.codedString == "WM00/S3")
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
    let metar = try await METAR.from(string: string, as: .icao)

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
      ("R24/CLRD00", "24", .cleared(friction: .coefficient(0))),
      ("R/SNOCLO", nil, .closedBySnow),
      ("R88/CLRD95", nil, .cleared(friction: .good)),
      ("R33///////", "33", .reported(deposit: nil, extent: nil, depth: nil, friction: nil)),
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
    #expect(state.codedString == group)
  }

  @Test(arguments: ["R17/00//95", "R22/699192", "R22/690396", "R22/CLRD98"])
  func `rejects runway states with undefined codes`(_ group: String) async {
    #expect(throws: Error.badFormat) { try METAR.RunwayState(coded: group) }
    await #expect(throws: Error.unexpectedGroup(group)) {
      try await METAR.from(string: "METAR EEKE 030850Z CAVOK 03/M03 Q1025 \(group)", as: .icao)
    }
  }
}
