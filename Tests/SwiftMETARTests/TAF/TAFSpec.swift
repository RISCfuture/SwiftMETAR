import Foundation
import NumberKit
import Testing

@testable import SwiftMETAR

@Suite
struct TAFTests {

  /// The part of a forecast after its period, and the error for a group in it.
  typealias ForbiddenGroup = (forecast: String, error: SwiftMETAR.Error)

  static let forecastsInUSForms: [String] = [
    // NWS
    "TAF COR KJFK 241730Z 2418/2524 VRB15G25KT 1 1/2SM TS -FZRA BR VV004CB",
    "TAF KRWF 241730Z 2418/2524 24010KT P6SM VCSH FEW020 PROB30 2420/2422 1/2SM +SN FG VV002",
    "TAF KSFO 241730Z 2418/2524 24010KT 3SM PY SKC",
    "TAF KCOE 241730Z 2418/2524 AMD NOT SKED TIL 251200",
    "TAF KDFW 241730Z 2418/2524 18010KT P6SM SKC AMD NOT SKED AFT 2506Z",
    "TAF KSFO 241730Z 2418/2524 24010KT P6SM SKC FM242000 24010KT P6SM SKC WS020/18040KT",
    "TAF KCOE 241730Z 2418/2524 24010KT P6SM SKC AMD LTD TO CLD VIS AND WIND 2505/2518",
    "TAF KCOE 241730Z 2418/2524 24010KT P6SM SKC AMD LTD TO CLD VIS AND WIND 2505-2518",
    "TAF KRWF 241730Z 2418/2524 24010KT P6SM SKC AMD NOT SKED 2505Z-2518Z",
    "TAF KRWF 241730Z 2418/2524 24010KT 3SM FZSG SHGS OVC020 PROB30 2420/2422 -FZRASN "
      + "FM250000 24010KT P6SM SKC PROB30 2502/2504 -SHRAGS",
    // Military
    "TAF KBLV 241800Z 2418/2524 24010KT 9999 VA FEW100 VA000200 QNH2992INS",
    "TAF KVOK 241700Z 2417/2523 01006KT 9999 OVC005 WSCONDS QNH2975INS",
    "TAF KBLV 241800Z 2418/2524 24010KT 8000 VCBLSN SCT020 WS015/12038KT 620304 5X0009 "
      + "QNH2992INS TEMPO 2420/2424 2400 -SN BKN010CB PROB40 2502/2504 0800 +SN VV003 "
      + "TX08/2419Z TNM04/2511Z",
    "TAF KFFO 241800Z 2418/2524 24010KT 9999 SKC QNH2992INS TEMPO 2420/2422 21015G25KT 3200 "
      + "-SHRA BKN007 610704 WND 180V250 GST DRCTN 250 BECMG 2500/2502 25010KT QNH2990INS",
    "TAF KNLC 241800Z 2418/2524 24010KT 9999 SKC QNH2992INS TEMPO 2420/2422 1200 BR "
      + "LAST NO AMDS AFT 2500 NEXT 2515 TX09/2423Z TNM02/2416Z COR 1815"
  ]

  static let forbiddenInNWSForecasts: [ForbiddenGroup] = [
    ("24010KT P6SM SKC BECMG 2420/2422 25010KT", .unexpectedGroup("BECMG")),
    ("24010KT P6SM SKC PROB40 2420/2422 3SM BR", .unexpectedGroup("PROB40")),
    ("24010KT P6SM SKC PROB30 TEMPO 2420/2422 3SM BR", .unexpectedGroup("PROB30")),
    (
      "24010KT P6SM SKC PROB30 2420/2422 3SM BR TEMPO 2422/2424 RA PROB30 2500/2502 1SM RA",
      .unexpectedGroup("PROB30")
    ),
    ("24010KT 3SM -FZSG OVC020", .invalidWeather("-FZSG")),
    ("24010KT 3SM -SHGS OVC020", .unexpectedGroup("-SHGS")),
    ("24010KT P6SM SKC TEMPO 2420/2422 9999 -RA", .unexpectedGroup("9999")),
    ("24010KT P6SM SKC TEMPO 2420/2422 VCSH", .unexpectedGroup("VCSH")),
    ("24010KT P6SM SKC TEMPO 2420/2422 WS020/18040KT", .unexpectedGroup("WS020/18040KT")),
    ("24010KT P6SM SKC FM242000 24010KT P6SM NSW", .unexpectedGroup("NSW")),
    ("24010KT P6SM SKC TEMPO 2420/2422", .unexpectedGroup("TEMPO")),
    ("24010KT P6SM CLR", .unexpectedGroup("CLR")),
    ("24010KT P6SM SCT030TCU", .unexpectedGroup("SCT030TCU")),
    ("24010KT P6SM SKC QNH2992INS", .unexpectedGroup("QNH2992INS")),
    ("24010KT P6SM SKC TX10/2420Z", .unexpectedGroup("TX10/2420Z")),
    ("24010KT P6SM SKC RMK NXT FCST BY 00Z", .unexpectedGroup("RMK")),
    ("", .unexpectedGroup("2418/2524")),
    ("CNL", .unexpectedGroup("CNL")),
    ("24010KT CAVOK", .unexpectedGroup("CAVOK")),
    ("24010KT P6SM SKC 620304", .unexpectedGroup("620304")),
    ("24010KT P6SM SKC WSCONDS", .unexpectedGroup("WSCONDS")),
    ("24010KT P6SM SKC NXT FCST BY 00Z", .unexpectedGroup("NXT"))
  ]

  static let forbiddenInMilitaryForecasts: [ForbiddenGroup] = [
    ("24010KT 9999 SKC WND 27010KT AFT 2420", .unexpectedGroup("WND")),
    ("24010KT 9999 SKC 62030 QNH2992INS", .invalidIcing("62030")),
    ("24010KT 3200 -RASNPL OVC010 QNH2992INS", .unexpectedGroup("-RASNPL")),
    (
      "24010KT 9999 SKC QNH2992INS TEMPO 2420/2422 9000 TX10/2420Z LAST NO "
        + "AMDS BECMG 2422/2424 25010KT",
      .unexpectedGroup("LAST")
    ),
    (
      "24010KT 9999 SKC QNH2992INS TEMPO 2420/2422 9000 QNH2990INS",
      .unexpectedGroup("QNH2990INS")
    ),
    (
      "24010KT 9999 SKC QNH2992INS TX10/2420 TN02/2510Z",
      .invalidForecastTemperature("TX10/2420")
    ),
    ("24010KT 9999 SKC QNH2992INS FM24201500 25010KT", .invalidPeriod("FM24201500")),
    ("24010KT 9999 SKC QNH2992INS BECMG 2420/2422 P6SM", .unexpectedGroup("P6SM")),
    ("24010KT 9999 SKC QNH1013HPA", .unexpectedGroup("QNH1013HPA")),
    (
      "24010KT 9999 SKC QNH2992INS TEMPO 2420/2422 3000 SN BLSN FEW000 WND",
      .unexpectedGroup("WND")
    ),
    (
      "24010KT 9999 SKC QNH2992INS TEMPO 2420/2422 3000 BR WND 27010KT AFT 2421",
      .unexpectedGroup("WND")
    ),
    ("24010KT 9999 SKC QNH2992INS 510006 620404", .unexpectedGroup("510006")),
    ("24010KT 9999 SKC QNH2992INS WS020/18040KT", .unexpectedGroup("WS020/18040KT")),
    ("24010KT 9999 QNH2992INS BKN010", .unexpectedGroup("BKN010")),
    (
      "24010KT 9999 SKC QNH2992INS BECNG 2420/2422 18010KT 0400 FG VV001 QNH2990INS",
      .unexpectedGroup("2420/2422")
    ),
    (
      "24010KT 9999 SKC QNH2992INS BECMG2420/2422 18010KT",
      .unexpectedGroup("BECMG2420/2422")
    ),
    (
      "24010KT 9999 SKC QNH2992INS TX10/2420Z TEMP0 2420/2422 0400 FG",
      .unexpectedGroup("2420/2422")
    )
  ]

  static let forbiddenInICAOForecasts: [ForbiddenGroup] = [
    ("24010KT 9999 NSC RMK PEQ", .unexpectedGroup("RMK")),
    ("24010KT 9999 NSC TX10/2420Z RMK PEQ", .unexpectedGroup("RMK")),
    ("24010KT 9999 NSC INTER 2420/2422 3000 RA", .unexpectedGroup("INTER")),
    ("24010KT 9999 NSW NSC", .unexpectedGroup("NSW")),
    ("24010KT 9999 VCSH SCT010", .unexpectedGroup("VCSH")),
    ("24010KT 9999 SKC", .unexpectedGroup("SKC")),
    ("24010KT P6SM NSC", .unexpectedGroup("P6SM")),
    ("24010KT 60000 NSC", .unexpectedGroup("60000")),
    ("24010KT 9999 WS020/18040KT", .unexpectedGroup("WS020/18040KT")),
    ("/////KT 9999 NSC", .unexpectedGroup("/////KT")),
    (
      "24010KT 9999 FEW005 SCT010 BKN020 BKN030 OVC040", .unexpectedGroup("OVC040")
    ),
    ("24010KT 9999 NSC PROB50 2420/2422 3000 BR", .invalidPeriod("PROB50")),
    (
      "24010KT 9999 NSC TX10/2420Z TX11/2421Z TX12/2422Z",
      .unexpectedGroup("TX12/2422Z")
    ),
    (
      "24010KT 9999 NSC TEMPO 2420/2422 3000 BR TX10/2420Z",
      .unexpectedGroup("TX10/2420Z")
    ),
    ("24010KT 9999 NSC QNH2992INS", .unexpectedGroup("QNH2992INS")),
    ("24010KT 9999 CLR", .unexpectedGroup("CLR")),
    ("24010KT 9999 NSC TX10/2420Z AMD", .unexpectedGroup("AMD"))
  ]

  static let forbiddenInCanadianForecasts: [ForbiddenGroup] = [
    ("24010KT 9999 SKC", .unexpectedGroup("9999")),
    ("24010KT P6SM SCT030TCU", .unexpectedGroup("SCT030TCU")),
    ("24010KT P6SM SKC NXT FCST", .unexpectedGroup("NXT")),
    ("24010KT P6SM SKC PROB30 TEMPO 2420/2422 3SM BR", .unexpectedGroup("PROB30")),
    ("24010KT CAVOK", .unexpectedGroup("CAVOK")),
    ("24010KT P6SM SCT010 WS020/18040KT", .unexpectedGroup("WS020/18040KT")),
    ("24010KT P6SM FEW005 SCT010 BKN020 OVC030", .unexpectedGroup("OVC030")),
    ("24010KT 3SM RADZ OVC010", .unexpectedGroup("RADZ")),
    ("24010KT 3SM -SHPL OVC010", .unexpectedGroup("-SHPL")),
    ("24010KT 3SM TSPL OVC010CB", .unexpectedGroup("TSPL")),
    ("24010KT 3SM -FZRASN OVC010", .unexpectedGroup("-FZRASN")),
    ("24010KT 7/8SM BR OVC010", .unexpectedGroup("7/8SM")),
    ("24010KT 2 3/4SM BR OVC010", .unexpectedGroup("2")),
    (
      "24010KT P6SM SKC PROB30 2420/2422 3SM BR PROB40 2422/2424 1SM BR",
      .unexpectedGroup("PROB40")
    ),
    ("24010KT P6SM SKC TX10/2420Z", .unexpectedGroup("TX10/2420Z")),
    ("24010KT P6SM SKC FM242000 24010KT P6SM NSW", .unexpectedGroup("NSW"))
  ]

  @Test
  func `parses example 1`() async throws {
    let string = """
      TAF KPIR
          111140Z 1112/1212 13012KT P6SM BKN100 WS020/35035KT
              TEMPO 1112/1114 5SM BR
          FM111500 16015G25KT P6SM SCT040 BKN250
          FM120000 14012KT P6SM BKN080 OVC150
              PROB30 1200/1204 3SM TSRA BKN030CB
          FM120400 14008KT P6SM SCT040 OVC080
              TEMPO 1204/1208 3SM TSRA OVC030CB
      """
    let forecast = try await TAF.from(string: string, as: .faa)

    #expect(forecast.issuance == .routine)
    #expect(forecast.airportID == "KPIR")
    #expect(forecast.originCalendarDate == .this(day: 11, hour: 11, minute: 40))
    #expect(forecast.groups.count == 7)

    let groups: [TAF.Group] = [
      .init(
        standard: .faa,
        text: "1112/1212 13012KT P6SM BKN100 WS020/35035KT",
        period: .range(.init(start: .this(day: 11, hour: 12)!, end: .this(day: 12, hour: 12)!)),
        wind: .direction(130, speed: .knots(12)),
        visibility: .greaterThan(.statuteMiles(6)),
        conditions: [.broken(10_000)],
        windshear: .init(height: 2000, wind: .direction(350, speed: .knots(35)))
      ),
      .init(
        standard: .faa,
        text: "TEMPO 1112/1114 5SM BR",
        period: .temporary(
          .init(start: .this(day: 11, hour: 12)!, end: .this(day: 11, hour: 14)!)
        ),
        visibility: .equal(.statuteMiles(5)),
        weather: [.init(intensity: .moderate, descriptor: nil, phenomena: [.mist])]
      ),
      .init(
        standard: .faa,
        text: "FM111500 16015G25KT P6SM SCT040 BKN250",
        period: .from(.this(day: 11, hour: 15, minute: 0)!),
        wind: .direction(160, speed: .knots(15), gust: .knots(25)),
        visibility: .greaterThan(.statuteMiles(6)),
        conditions: [.scattered(4000), .broken(25_000)]
      ),
      .init(
        standard: .faa,
        text: "FM120000 14012KT P6SM BKN080 OVC150",
        period: .from(.this(day: 12, hour: 0, minute: 0)!),
        wind: .direction(140, speed: .knots(12)),
        visibility: .greaterThan(.statuteMiles(6)),
        conditions: [.broken(8000), .overcast(15_000)]
      ),
      .init(
        standard: .faa,
        text: "PROB30 1200/1204 3SM TSRA BKN030CB",
        period: .probability(
          .thirty,
          period: .init(start: .this(day: 12, hour: 0)!, end: .this(day: 12, hour: 4)!)
        ),
        visibility: .equal(.statuteMiles(3)),
        weather: [.init(intensity: .moderate, descriptor: .thunderstorms, phenomena: [.rain])],
        conditions: [.broken(3000, type: .cumulonimbus)]
      ),
      .init(
        standard: .faa,
        text: "FM120400 14008KT P6SM SCT040 OVC080",
        period: .from(.this(day: 12, hour: 4, minute: 0)!),
        wind: .direction(140, speed: .knots(8)),
        visibility: .greaterThan(.statuteMiles(6)),
        conditions: [.scattered(4000), .overcast(8000)]
      ),
      .init(
        standard: .faa,
        text: "TEMPO 1204/1208 3SM TSRA OVC030CB",
        period: .temporary(.init(start: .this(day: 12, hour: 4)!, end: .this(day: 12, hour: 8)!)),
        visibility: .equal(.statuteMiles(3)),
        weather: [.init(intensity: .moderate, descriptor: .thunderstorms, phenomena: [.rain])],
        conditions: [.overcast(3000, type: .cumulonimbus)]
      )
    ]

    #expect(forecast.groups == groups)
  }

  @Test
  func `parses example 2`() async throws {
    let string = """
      TAF AMD KEYW
          131555Z 1316/1412 VRB03KT P6SM VCTS SCT025CB BKN250
              TEMPO 1316/1318 2SM TSRA BKN020CB
          FM131800 VRB03KT P6SM SCT025 BKN250
              TEMPO 1320/1324 1SM TSRA OVC010CB
          FM140000 VRB03KT P6SM VCTS SCT020CB BKN120
              TEMPO 1408/1412 BKN020CB
      """
    let forecast = try await TAF.from(string: string, as: .faa)

    #expect(forecast.issuance == .amended)
    #expect(forecast.airportID == "KEYW")
    #expect(forecast.originCalendarDate == .this(day: 13, hour: 15, minute: 55))
    #expect(forecast.groups.count == 6)

    let groups: [TAF.Group] = [
      .init(
        standard: .faa,
        text: "1316/1412 VRB03KT P6SM VCTS SCT025CB BKN250",
        period: .range(.init(start: .this(day: 13, hour: 16)!, end: .this(day: 14, hour: 12)!)),
        wind: .variable(speed: .knots(3)),
        visibility: .greaterThan(.statuteMiles(6)),
        weather: [.init(intensity: .vicinity, descriptor: nil, phenomena: [.thunderstorm])],
        conditions: [.scattered(2500, type: .cumulonimbus), .broken(25_000)]
      ),
      .init(
        standard: .faa,
        text: "TEMPO 1316/1318 2SM TSRA BKN020CB",
        period: .temporary(
          .init(start: .this(day: 13, hour: 16)!, end: .this(day: 13, hour: 18)!)
        ),
        visibility: .equal(.statuteMiles(2)),
        weather: [.init(intensity: .moderate, descriptor: .thunderstorms, phenomena: [.rain])],
        conditions: [.broken(2000, type: .cumulonimbus)]
      ),
      .init(
        standard: .faa,
        text: "FM131800 VRB03KT P6SM SCT025 BKN250",
        period: .from(.this(day: 13, hour: 18, minute: 0)!),
        wind: .variable(speed: .knots(3)),
        visibility: .greaterThan(.statuteMiles(6)),
        conditions: [.scattered(2500), .broken(25_000)]
      ),
      .init(
        standard: .faa,
        text: "TEMPO 1320/1324 1SM TSRA OVC010CB",
        period: .temporary(
          .init(start: .this(day: 13, hour: 20)!, end: .this(day: 14, hour: 0)!)
        ),
        visibility: .equal(.statuteMiles(1)),
        weather: [.init(intensity: .moderate, descriptor: .thunderstorms, phenomena: [.rain])],
        conditions: [.overcast(1000, type: .cumulonimbus)]
      ),
      .init(
        standard: .faa,
        text: "FM140000 VRB03KT P6SM VCTS SCT020CB BKN120",
        period: .from(.this(day: 14, hour: 0, minute: 0)!),
        wind: .variable(speed: .knots(3)),
        visibility: .greaterThan(.statuteMiles(6)),
        weather: [.init(intensity: .vicinity, descriptor: nil, phenomena: [.thunderstorm])],
        conditions: [.scattered(2000, type: .cumulonimbus), .broken(12_000)]
      ),
      .init(
        standard: .faa,
        text: "TEMPO 1408/1412 BKN020CB",
        period: .temporary(
          .init(start: .this(day: 14, hour: 8)!, end: .this(day: 14, hour: 12)!)
        ),
        conditions: [.broken(2000, type: .cumulonimbus)]
      )
    ]

    #expect(forecast.groups == groups)
  }

  @Test
  func `parses example 3`() async throws {
    let string = """
      TAF
          KCRP 111730Z 1118/1218 19007KT P6SM SCT030
              TEMPO 1118/1120 BKN040
          FM112000 16011KT P6SM VCTS FEW030CB SCT250
          FM120200 14006KT P6SM FEW025 SCT250
          FM120800 VRB03KT 5SM BR SCT012
          FM121500 17007KT P6SM SCT025
          AMD NOT SKED 1206/1212=
      """
    let forecast = try await TAF.from(string: string, as: .faa)

    #expect(forecast.issuance == .routine)
    #expect(forecast.airportID == "KCRP")
    #expect(forecast.originCalendarDate == .this(day: 11, hour: 17, minute: 30))
    #expect(forecast.groups.count == 6)
    #expect(forecast.remarksString == "AMD NOT SKED 1206/1212")
    #expect(forecast.remarks.map(\.remark) == [.unknown("AMD NOT SKED 1206/1212")])

    let groups: [TAF.Group] = [
      .init(
        standard: .faa,
        text: "1118/1218 19007KT P6SM SCT030",
        period: .range(.init(start: .this(day: 11, hour: 18)!, end: .this(day: 12, hour: 18)!)),
        wind: .direction(190, speed: .knots(7)),
        visibility: .greaterThan(.statuteMiles(6)),
        conditions: [.scattered(3000)]
      ),
      .init(
        standard: .faa,
        text: "TEMPO 1118/1120 BKN040",
        period: .temporary(
          .init(start: .this(day: 11, hour: 18)!, end: .this(day: 11, hour: 20)!)
        ),
        conditions: [.broken(4000)]
      ),
      .init(
        standard: .faa,
        text: "FM112000 16011KT P6SM VCTS FEW030CB SCT250",
        period: .from(.this(day: 11, hour: 20, minute: 0)!),
        wind: .direction(160, speed: .knots(11)),
        visibility: .greaterThan(.statuteMiles(6)),
        weather: [.init(intensity: .vicinity, descriptor: nil, phenomena: [.thunderstorm])],
        conditions: [.few(3000, type: .cumulonimbus), .scattered(25_000)]
      ),
      .init(
        standard: .faa,
        text: "FM120200 14006KT P6SM FEW025 SCT250",
        period: .from(.this(day: 12, hour: 2, minute: 0)!),
        wind: .direction(140, speed: .knots(6)),
        visibility: .greaterThan(.statuteMiles(6)),
        conditions: [.few(2500), .scattered(25_000)]
      ),
      .init(
        standard: .faa,
        text: "FM120800 VRB03KT 5SM BR SCT012",
        period: .from(.this(day: 12, hour: 8, minute: 0)!),
        wind: .variable(speed: .knots(3)),
        visibility: .equal(.statuteMiles(5)),
        weather: [.init(intensity: .moderate, descriptor: nil, phenomena: [.mist])],
        conditions: [.scattered(1200)]
      ),
      .init(
        standard: .faa,
        text: "FM121500 17007KT P6SM SCT025",
        period: .from(.this(day: 12, hour: 15, minute: 0)!),
        wind: .direction(170, speed: .knots(7)),
        visibility: .greaterThan(.statuteMiles(6)),
        conditions: [.scattered(2500)]
      )
    ]

    #expect(forecast.groups == groups)
  }

  // MARK: - during

  @Test
  func `returns the conditions active at a time`() async throws {
    let string = """
      TAF KPIR
          111140Z 1112/1212 13012KT P6SM BKN100 WS020/35035KT
              TEMPO 1112/1114 5SM BR
          FM111500 16015G25KT P6SM SCT040 BKN250
          FM120000 14012KT P6SM BKN080 OVC150
              PROB30 1200/1204 3SM TSRA BKN030CB
          FM120400 14008KT P6SM SCT040 OVC080
              TEMPO 1204/1208 3SM TSRA OVC030CB
      """
    let forecast = try await TAF.from(string: string, as: .faa)

    let components = DateComponents.this(day: 12, hour: 2)!
    let date = zuluCal.date(from: components)!
    #expect(
      forecast.during(date)
        == .init(
          standard: .faa,
          period: .from(.this(day: 12, hour: 2)!),
          wind: .direction(140, speed: .knots(12)),
          visibility: .equal(.statuteMiles(3)),
          weather: [
            .init(intensity: .moderate, descriptor: .thunderstorms, phenomena: [.rain])
          ],
          conditions: [.broken(3000, type: .cumulonimbus)]
        )
    )
  }

  @Test
  func `clears earlier weather with NSW and CAVOK`() async throws {
    let forecast = try await TAF.from(
      string: """
        TAF EGLL 111100Z 1112/1212 20010KT 3000 RA BKN010 TEMPO 1114/1116 8000 NSW BECMG 1118/1122 \
        CAVOK PROB30 TEMPO 1120/1122 4000 BR
        """,
      as: .icao
    )
    func forecasted(atHour hour: Int) throws -> TAF.Group {
      let date = try #require(DateComponents.this(day: 11, hour: hour)?.date)
      return try #require(forecast.during(date))
    }

    let noWeather = try forecasted(atHour: 15)
    #expect(noWeather.weather?.isEmpty == true)
    #expect(noWeather.conditions == [.broken(1000)])

    let CAVOK = try forecasted(atHour: 19)
    #expect(CAVOK.weather?.isEmpty == true)
    #expect(CAVOK.visibility == .greaterThan(.meters(9999)))
    #expect(CAVOK.conditions == [.cavok])

    let mist = try forecasted(atHour: 21)
    #expect(mist.visibility == .equal(.meters(4000)))
    #expect(mist.weather == [.init(intensity: .moderate, descriptor: nil, phenomena: [.mist])])
    #expect(mist.conditions == [.noSignificantClouds])
  }

  @Test
  func `keeps the conditions of BECMG until another change replaces them`() async throws {
    let forecast = try await TAF.from(
      string: """
        TAF EGLL 110500Z 1106/1212 20010KT 9999 BKN040 TEMPO 1106/1118 3000 RA BECMG 1108/1110 \
        27015KT 6000 BECMG 1114/1116 8000 FM112000 31005KT CAVOK
        """,
      as: .icao
    )
    func forecasted(atHour hour: Int) throws -> TAF.Group {
      let date = try #require(DateComponents.this(day: 11, hour: hour)?.date)
      return try #require(forecast.during(date))
    }
    let west = Wind.direction(270, speed: .knots(15))

    let changing = try forecasted(atHour: 9)
    #expect(changing.wind == west)
    #expect(changing.visibility == .equal(.meters(6000)))

    let rain = try forecasted(atHour: 12)
    #expect(rain.wind == west)
    #expect(rain.visibility == .equal(.meters(3000)))
    #expect(rain.weather?.count == 1)

    let changedAgain = try forecasted(atHour: 19)
    #expect(changedAgain.wind == west)
    #expect(changedAgain.visibility == .equal(.meters(8000)))
    #expect(changedAgain.weather == nil)
    #expect(changedAgain.conditions == [.broken(4000)])

    let replaced = try forecasted(atHour: 20)
    #expect(replaced.wind == .direction(310, speed: .knots(5)))
    #expect(replaced.conditions == [.cavok])
  }

  @Test
  func `returns nil if the time is outside the forecast period`() async throws {
    let string = """
      TAF KPIR
          111140Z 1112/1212 13012KT P6SM BKN100 WS020/35035KT
              TEMPO 1112/1114 5SM BR
          FM111500 16015G25KT P6SM SCT040 BKN250
          FM120000 14012KT P6SM BKN080 OVC150
              PROB30 1200/1204 3SM TSRA BKN030CB
          FM120400 14008KT P6SM SCT040 OVC080
              TEMPO 1204/1208 3SM TSRA OVC030CB
      """
    let forecast = try await TAF.from(string: string, as: .faa)

    let components = DateComponents.this(day: 10, hour: 2)!
    let date = zuluCal.date(from: components)!

    #expect(forecast.during(date) == nil)
    #expect(!forecast.covers(date))
  }

  @Test
  func `combines military forecasts, starting over at FM`() async throws {
    let forecast = try await TAF.from(
      string: """
        TAF KBLV 111100Z 1112/1218 24010KT 9999 VA FEW100 VA100200 WS015/12038KT 620304 520004 \
        QNH2992INS
            BECMG 1114/1116 610909 QNH2985INS
            FM111800 30008KT 9999 NSW SKC WSCONDS QNH2990INS
            BECMG 1202/1204 31010KT QNH2991INS
        """,
      as: .faa
    )
    func forecasted(atHour hour: Int) throws -> TAF.Group {
      let date = try #require(DateComponents.this(day: 11, hour: hour)?.date)
      return try #require(forecast.during(date))
    }

    let change = try forecasted(atHour: 15)
    #expect(change.volcanicAsh == .init(base: 10_000, top: 20_000))
    #expect(change.icing == [.init(type: .lightMixed, base: 9000, depth: 9000)])
    #expect(change.turbulence.count == 1)
    #expect(change.altimeter == .inHg(2985))
    #expect(change.windshear != nil)

    let changed = try forecasted(atHour: 17)
    #expect(changed.volcanicAsh == .init(base: 10_000, top: 20_000))
    #expect(changed.icing == [.init(type: .lightMixed, base: 9000, depth: 9000)])
    #expect(changed.altimeter == .inHg(2985))
    #expect(changed.windshear == nil)

    let fresh = try forecasted(atHour: 19)
    #expect(fresh.volcanicAsh == nil)
    #expect(fresh.icing.isEmpty)
    #expect(fresh.turbulence.isEmpty)
    #expect(fresh.altimeter == .inHg(2990))
    #expect(fresh.windshearConditions)

    let changing = try #require(DateComponents.this(day: 12, hour: 3)?.date)
    #expect(forecast.during(changing)?.windshearConditions == true)
  }

  @Test(
    arguments: [
      ("TAF KSFO 111730Z NIL", .faa, .missing),
      ("TAF EGLL 111730Z NIL=", .icao, .missing),
      ("TAF CYPQ 111730Z NIL RMK NO OBS", .canada, .missing),
      ("TAF AMD EGLL 111730Z 1118/1218 CNL", .icao, .cancelled),
      ("TAF AMD CYTL 111730Z 1118/1218 CNL RMK NO OBS", .canada, .cancelled)
    ] as [(String, ReportStandard, TAF.Status)]
  )
  func `has no forecast when it is missing or cancelled`(
    _ string: String,
    _ standard: ReportStandard,
    _ status: TAF.Status
  ) async throws {
    let forecast = try await TAF.from(string: string, as: standard)
    let date = try #require(DateComponents.this(day: 12, hour: 0)?.date)

    #expect(forecast.status == status)
    #expect(forecast.groups.isEmpty)
    #expect(!forecast.covers(date))
    #expect(forecast.during(date) == nil)
    #expect(forecast.remarksString == (standard == .canada ? "NO OBS" : nil))
    #expect(forecast.codedString + (string.hasSuffix("=") ? "=" : "") == string)
  }

  // MARK: - Standards

  @Test
  func `parses remarks after an altimeter setting`() async throws {
    let string = """
      TAF KNID 252200Z
          2523/2623 VRB05KT 9999 SCT270 QNH2975INS
          BECMG 2601/2603 21007KT 9999 FEW270 QNH2978INS WND VRB05KT AFT 2614
          TEMPO 2606/2608 3200 -SN BLSN FEW000 OVC006 620065 BLSN FEW000
          BECMG 2620/2622 21020G32KT 9999 BKN250 520009 520909 QNH2977INS LAST NO AMD AFT 2605 \
      NEXT 2615
          TX18/2622Z TNM02/2612Z AMD 2407 FN12345
      """
    let forecast = try await TAF.from(string: string, as: .faa)
    let remarks = forecast.groups.map { $0.remarks.map(\.remark) }

    #expect(
      forecast.groups.map(\.remarksString) == [
        nil, "WND VRB05KT AFT 2614", "BLSN FEW000", "LAST NO AMD AFT 2605 NEXT 2615"
      ]
    )
    #expect(
      remarks[1] == [
        .windChange(wind: .variable(speed: .knots(5)), after: Date().this(day: 26, hour: 14)!)
      ]
    )
    #expect(remarks[3].contains(.last))
    #expect(remarks[3].contains(.noAmendmentsAfter(Date().this(day: 26, hour: 5)!)))
    #expect(remarks[3].contains(.next(Date().this(day: 26, hour: 15)!)))
    #expect(forecast.temperatures.map(\.value) == [18, -2])
    #expect(forecast.remarksString == "AMD 2407 FN12345")
  }

  @Test
  func `keeps the text after temperatures in the middle of a military forecast`() async throws {
    let string =
      "TAF KBLV 241800Z 2418/2524 24010KT 9999 SKC QNH2992INS TX10/2420Z LAST NO AMDS AFT 2502 "
      + "BECMG 2420/2422 25010KT 9999 SKC QNH2990INS"
    let forecast = try await TAF.from(string: string, as: .faa)

    #expect(forecast.temperatures.map(\.value) == [10])
    #expect(forecast.groups.map(\.remarksString) == ["LAST NO AMDS AFT 2502", nil])
    #expect(
      forecast.groups[0].text == "2418/2524 24010KT 9999 SKC QNH2992INS LAST NO AMDS AFT 2502"
    )
  }

  @Test(arguments: forecastsInUSForms)
  func `accepts US forecasts`(_ string: String) async throws {
    let forecast = try await TAF.from(string: string, as: .faa)
    #expect(forecast.standard == .faa)
    #expect(forecast.codedString == string)
  }

  @Test(
    arguments: [
      "TAF AMD EGLL 241700Z 2418/2524 24015G25MPS 8000 -SHRA SCT010 BKN025TCU",
      "TAF COR LFPG 241700Z 2418/2524 240P99KT 0400 FZFG VV/// TX05/2419Z TNM02/2506Z TX07/2523Z "
        + "TNM03/2423Z PROB40 TEMPO 2420/2424 CAVOK FM250600 24010KT 9999 NSW NSC",
      "TAF EGLL 241700Z 2418/2524 VRB03KT CAVOK PROB30 2500/2503 3000 BR BECMG 2503/2505 "
        + "FEW005 SCT010 BKN020CB OVC040"
    ]
  )
  func `accepts ICAO forecasts`(_ string: String) async throws {
    #expect(try await TAF.from(string: string, as: .icao).codedString == string)
  }

  @Test(
    arguments: [
      "TAF AMD CYFB 241140Z 2412/2512 04025G45KT WS015/12060KT 2 1/2SM -SGSN IC BLSN FEW003 "
        + "SCT008 BKN020 OVC040CB RMK NXT FCST BY 241800Z",
      "TAF CYYZ 241740Z 2418/2524 30015G25KT P6SM VCFC SKC TEMPO 2420/2422 3/8SM -FZDZ VV003 "
        + "BECMG 2500/2502 P6SM NSW PROB40 2504/2506 WS010/18040KT FM250815 VRB03KT 0SM FG VV001"
    ]
  )
  func `accepts Canadian forecasts`(_ string: String) async throws {
    #expect(try await TAF.from(string: string, as: .canada).codedString == string)
  }

  @Test(
    arguments: [
      ("TAF COR KSFO 241700Z 2418/2524 24010KT P6SM SKC", .faa),
      ("TAF KBLV 241700Z 2418/2524 24010KT 9999 SKC QNH2992INS", .faa),
      ("TAF EGLL 241700Z 2418/2524 24010KT CAVOK", .icao),
      ("TAF CYYZ 241700Z 2418/2524 24010KT P6SM SKC RMK NXT FCST BY 250000Z", .canada)
    ] as [(String, ReportStandard)]
  )
  func `accepts a forecast only under its own standard`(
    _ string: String,
    _ standard: ReportStandard
  ) async throws {
    #expect(try await TAF.from(string: string, as: standard).codedString == string)
    for other in ReportStandard.allCases where other != standard {
      await #expect(throws: SwiftMETAR.Error.self, "under \(other)") {
        try await TAF.from(string: string, as: other)
      }
    }
  }

  @Test
  func `parses a UK forecast as its bulletin carries it`() async throws {
    let string = """
      TAF EGCC 240455Z 2406/2512 20009KT 9999 FEW045 PROB30 TEMPO 2409/2413 20015G25KT PROB40 \
      TEMPO 2410/2416 8000 -RA BKN014 PROB30 TEMPO 2500/2506 20015G25KT=
      """
    let forecast = try await TAF.from(string: string, as: .icao)
    #expect(forecast.codedString + "=" == string)
  }

  @Test
  func `moves no correction in a forecast from aviationweather_gov`() async {
    await #expect(throws: SwiftMETAR.Error.self) {
      try await TAF.from(
        string: "TAF EGLL 241700Z COR 2418/2524 24010KT CAVOK",
        as: .icao,
        source: .aviationWeatherCenter
      )
    }
  }

  @Test(arguments: [
    "TAF AMD KBLV 241800Z 2418/2524 24010G20KT 8000 VCSH SCT020CB VA000200 WS015/12038KT 620304 "
      + "5X0009 QNH2992INS LAST NEXT 2500 BECMG 2420/2422 9999 NSW SKC QNH2990INS TX08/2419Z",
    "TAF COR KRWF 241730Z 2418/2524 24010KT 1 1/2SM -SHRA VV004CB WS020/18035KT PROB30 "
      + "2420/2422 1/2SM +SN FM242200 VRB03KT P6SM SKC AMD LTD TO CLD VIS AND WIND 2505/2518",
    "TAF AMD EGLL 241700Z 2418/2524 240P99KT 0400 FZFG VV/// TX05/2419Z PROB40 TEMPO "
      + "2420/2424 CAVOK BECMG 2500/2502 9999 NSW NSC FM250600 24010KT CAVOK",
    "TAF AMD CYTL 241730Z 2418/2524 CNL RMK NO OBS",
    "TAF CYYZ 241740Z 2418/2524 30015G25KT WS015/12060KT 2 1/2SM -SN VV003 TEMPO 2420/2422 "
      + "P6SM NSW RMK NXT FCST BY 251800Z",
    "BECMG 2420/2422 24010KT 9999 NSW SKC WSCONDS 620304 520004 QNH2992INS WND 27010KT AFT 2421",
    "PROB40 TEMPO 2420/2424 VRB03G15MPS 0400 R24/P2000 +TSRA BKN010CB",
    "FM242000 24010KT WS010/18040KT 1 1/2SM -SN VV003"
  ])
  func `survives truncated and damaged input`(_ report: String) {
    for string in damaged(report) {
      for standard in ReportStandard.allCases {
        _ = try? TAFParser.parseSynchronously(string, as: standard)
        _ = try? TAFParser.parseGroup(string, as: standard)
      }
    }
  }

  @Test
  func `accepts what is not part of the report`() async throws {
    let string = "\n AMD EGLL 241700Z\r\n  2418/2524 24015KT\t9999 NSC=\n"
    let forecast = try await TAF.from(string: string, as: .icao)
    #expect(forecast.issuance == .amended)
    #expect(forecast.codedString == "TAF AMD EGLL 241700Z 2418/2524 24015KT 9999 NSC")
  }

  @Test(
    arguments: [
      (.faa, forbiddenInNWSForecasts), (.faa, forbiddenInMilitaryForecasts),
      (.icao, forbiddenInICAOForecasts), (.canada, forbiddenInCanadianForecasts)
    ] as [(ReportStandard, [ForbiddenGroup])]
  )
  func `rejects what the standard has no place for`(
    _ standard: ReportStandard,
    _ forecasts: [ForbiddenGroup]
  ) async {
    let stationID = [.faa: "KSFO", .icao: "EGLL", .canada: "CYYZ"][standard]!
    for (forecast, error) in forecasts {
      await #expect(throws: error, "\(forecast)") {
        try await TAF.from(string: "TAF \(stationID) 241700Z 2418/2524 \(forecast)", as: standard)
      }
    }
  }

  @Test(
    arguments: [
      (.faa, "9999 SKC QNH2992INS", .wind),
      (.faa, "24010KT P6SM SKC FM242000 24010KT SKC", .visibility),
      (.icao, "24010KT BKN010", .visibility),
      (.canada, "P6SM SKC", .wind)
    ] as [(ReportStandard, String, SwiftMETAR.Error.RequiredGroup)]
  )
  func `requires a wind and visibility in a complete forecast`(
    _ standard: ReportStandard,
    _ forecast: String,
    _ group: SwiftMETAR.Error.RequiredGroup
  ) async {
    await #expect(throws: SwiftMETAR.Error.missingGroup(group)) {
      try await TAF.from(string: "TAF CYYZ 241700Z 2418/2524 \(forecast)", as: standard)
    }
  }

  @Test(
    arguments: [
      ("TAF COR CYYZ 241700Z 2418/2524 24010KT P6SM SKC", .canada, .unexpectedGroup("COR")),
      ("TAF KNFG 2418/2524 21007KT 9999 SKC QNH2989INS", .faa, .invalidDate("2418/2524")),
      ("TAF EGLL 241700Z 24010KT 9999 NSC", .icao, .invalidPeriod("24010KT")),
      ("TAF", .icao, .badFormat)
    ] as [(String, ReportStandard, SwiftMETAR.Error)]
  )
  func `rejects malformed headers`(
    _ string: String,
    _ standard: ReportStandard,
    _ error: SwiftMETAR.Error
  ) async {
    await #expect(throws: error) { try await TAF.from(string: string, as: standard) }
  }
}

extension TAF.Status {

  /// Cancelled for the period 1118/1218.
  fileprivate static let cancelled = Self.cancelled(
    .init(start: .this(day: 11, hour: 18)!, end: .this(day: 12, hour: 18)!)
  )
}
