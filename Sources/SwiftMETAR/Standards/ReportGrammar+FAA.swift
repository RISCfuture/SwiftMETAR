import RegexBuilder

extension ReportGrammar {

  /// Federal Meteorological Handbook No. 1 (FMH-1), and the _Aviation Weather
  /// Handbook_, FAA-H-8083-28B. For TAFs, NWS Instruction (NWSI) 10-813, and Air
  /// Force Manual (AFMAN) 15-124.
  static let faa = Self(metar: .faa, taf: .faa)
}

extension METARGrammar {
  fileprivate static let faa = Self(
    // FMH-1 12.6.2: four alphanumeric characters.
    stationID: .init(#/[A-Z][A-Z0-9]{3}/#),
    // FMH-1 12.6.4: the report modifier is AUTO or COR.
    correction: .inPlaceOfAutomated,
    allowsMissing: false,
    requiresEveryElement: false,
    // FMH-1 12.6.5: always in knots.
    wind: .init(words: 1...2, CodeFragment.windInKnots),
    allowsCAVOK: false,
    // FMH-1 12.6.6: statute miles and fractions, with M for “less than” from
    // automated stations.
    visibility: .init(
      words: 1...2,
      Regex {
        ChoiceOf {
          Regex {
            Optionally { CodeFragment.wholeMilesBeforeFraction }
            fraction
          }
          Regex {
            "M"
            fraction
          }
          CodeFragment.wholeMiles
        }
        "SM"
      }
    ),
    reportsVisibilityBeyondTenMiles: false,
    minimumVisibility: nil,
    // FMH-1 12.6.7: feet, for up to four runways.
    runwayVisibility: .init(
      Regex {
        "R"
        CodeFragment.runway
        "/"
        CodeFragment.runwayVisualRangeInFeet
      }
    ),
    maxRunwayVisibilities: 4,
    weather: .faa,
    sky: .init(
      // FMH-1 12.6.9: SKC from observers, CLR from automated stations.
      absence: .init(#/SKC|CLR/#),
      // FMH-1 9.5.2: no more than six layers. FMH-1 9.5.5: `///` for a layer
      // below the station.
      layer: .init(#/(?:FEW|SCT|BKN|OVC)(?:[0-9]{3}|///)(?:CB|TCU)?/#),
      maxLayers: 6,
      // FMH-1 12.6.9: layers, *or* a vertical visibility.
      verticalVisibility: .init(#/VV[0-9]{3}/#),
      allowsLayersWithVerticalVisibility: false
    ),
    // FMH-1 12.6.10: a missing dew point leaves the slash.
    temperatures: .init(
      Regex {
        CodeFragment.temperature
        "/"
        Optionally { CodeFragment.temperature }
      }
    ),
    // FMH-1 12.6.11: inches of mercury.
    altimeter: .init(#/A[0-9]{4}/#),
    recentWeather: nil,
    runwayWindshear: nil,
    seaSurface: nil,
    runwayState: nil,
    trend: nil,
    decodesRemarks: true
  )

  /// FMH-1 table 6-1: halves, quarters, eighths, and sixteenths of a mile.
  private static var fraction: Regex<Substring> {
    Regex {
      ChoiceOf {
        CodeFragment.fractionOfMile
        #/[13579]/16/#
      }
    }
  }
}

extension TAFGrammar {
  fileprivate static let faa = Self(
    stationID: METARGrammar.faa.stationID,
    allowsCorrection: true,
    allowsCancellation: false,
    forms: [.weatherService, .military],
    allowsRemarks: false
  )
}

extension TAFForm {

  /// NWSI 10-813 appendix B, and FAA-H-8083-28B 27.4.
  fileprivate static let weatherService = Self(
    wind: .init(CodeFragment.windInKnots),
    sky: .init(
      allowsCAVOK: false,
      // NWSI 10-813 B2.5: statute miles.
      visibility: .init(words: 1...2, forecastMiles),
      weather: .weatherService,
      clouds: .usForecast
    ),
    // NWSI 10-813 B2.6: NSW is only used in a TEMPO group.
    noSignificantWeather: [.temporary],
    // FAA-H-8083-28B 27.4.2.8: VC is not included in TEMPO or PROB groups.
    vicinityWeather: [.initial, .from],
    // FAA-H-8083-28B 27.4.2.9.4: wind shear is only in the initial period and FM
    // groups.
    windshear: .init(
      pattern: .init(CodeFragment.windshear),
      kinds: [.initial, .from],
      followsWind: false
    ),
    military: nil,
    changes: [.from, .temporary, .probability],
    // FAA-H-8083-28B 27.4.2.10.3: NWS forecasts do not use PROB40.
    probabilities: [.thirty],
    // NWSI 10-813 B2.9.4, and FAA-H-8083-28B 27.4.2.10.3: one PROB30 group in the
    // initial period, and one in each FM group.
    maxProbabilitiesPerPart: 1,
    temperatures: nil,
    // NWSI 10-813 4.13 and D4: when amendments end, resume, or are not made. D4.2
    // gives the end as a day and hour. FAA-H-8083-28B 27.4.4 writes the period in
    // which they are not made with a hyphen.
    amendmentNote: .init(
      words: 3...12,
      #/AMD (?:NOT SKED|LTD TO(?: [A-Z]+)+?)(?: (?:AFT|TIL) [0-9]{6}Z?| AFT [0-9]{4}Z| [0-9]{4}[\/-][0-9]{4}| [0-9]{4}Z-[0-9]{4}Z)?/#
    )
  )

  /// AFMAN 15-124 1.3, and FAA-H-8083-28B 27.4.2.10.4.
  fileprivate static let military = Self(
    wind: .init(CodeFragment.windInKnots),
    sky: .init(
      allowsCAVOK: false,
      // AFMAN 15-124 1.3.5: metres.
      visibility: .init(#/[0-9]{4}/#),
      weather: .military,
      clouds: .usForecast
    ),
    noSignificantWeather: .anyChange,
    vicinityWeather: .all,
    windshear: .init(
      // AFMAN 15-124 1.3.9.2. Its 2009 edition also has WSCONDS, for wind shear
      // without a known height or speed.
      pattern: .init(
        Regex {
          ChoiceOf {
            CodeFragment.windshear
            "WSCONDS"
          }
        }
      ),
      kinds: prevailing,
      followsWind: false
    ),
    military: .init(
      // AFMAN 15-124 1.3.9.1: the base and top, in hundreds of feet.
      volcanicAsh: .init(#/VA[0-9]{6}/#),
      // AFMAN 15-124 1.3.10 and 1.3.11: a type, a base in hundreds of feet, and a
      // depth in thousands of feet.
      icing: .init(#/6[0-9]{5}/#),
      turbulence: .init(#/5[0-9X][0-9]{4}/#),
      // AFMAN 15-124 1.3.12: inches of mercury.
      altimeter: .init(#/QNH[0-9]{4}INS/#),
      altimeterKinds: prevailing,
      // AFMAN 15-124 1.3.7.5.
      surfaceObscuration: .init(#/(?:FEW|SCT|BKN)000/#),
      // AFMAN 15-124 1.3.4.1, 1.3.4.2 and 1.3.13.2: the limits of a variable wind, the
      // direction of a gust, and when the forecast is not amended or the weather is
      // not watched.
      definedRemark: .init(
        words: 2...7,
        #/WND [0-9]{3}V[0-9]{3}|GST DRCTN [0-9]{3}|LAST NO AMDS AFT [0-9]{4} NEXT [0-9]{4}|LIMITED METWATCH [0-9]{4} TIL [0-9]{4}/#
      ),
      // AFMAN 15-124 figure 1.1 puts all of these before the text, and 1.3.13 does
      // not let text take the place of a change group. Winds and times can be in it.
      forecastOnly: .init(
        #/SKC|(?:FEW|SCT|BKN|OVC|VV)[0-9].*|VA[0-9]+|WSCONDS|WS[0-9].*|[56][0-9X][0-9]{4}|QNH.*|[A-Z0-9]*[0-9]{4}\/[0-9]{4}/#
      )
    ),
    changes: [.from, .becoming, .temporary, .probability],
    // FAA-H-8083-28B 27.4.2.10.3: military forecasts may use PROB40.
    probabilities: [.thirty, .forty],
    // FAA-H-8083-28B 27.4.2.10.3: the NWS limit does not apply.
    maxProbabilitiesPerPart: nil,
    temperatures: .init(
      pattern: .init(CodeFragment.temperatureExtreme),
      maxOfEachType: nil,
      followsAnyForecast: true
    ),
    amendmentNote: nil
  )

  /// A visibility in statute miles. `P6SM` is anything beyond six miles.
  private static var forecastMiles: Regex<Substring> {
    Regex {
      ChoiceOf {
        #/P6|[0-6]/#
        Regex {
          Optionally { #/[1-5] /# }
          CodeFragment.fractionOfMile
        }
      }
      "SM"
    }
  }

  /// AFMAN 15-124 1.3.3: TEMPO groups do not have wind shear or an altimeter
  /// setting.
  private static let prevailing: Set<ForecastKind> = [.initial, .from, .becoming]
}

extension SkyGrammar {

  /// NWSI 10-813 B2.7, and AFMAN 15-124 1.3.7: layers, *or* a vertical visibility,
  /// or SKC. Cumulonimbus is the only cloud type, and can be in an obscuration.
  fileprivate static let usForecast = Self(
    absence: .init(#/SKC/#),
    layer: .init(#/(?:FEW|SCT|BKN|OVC)[0-9]{3}(?:CB)?/#),
    maxLayers: nil,
    verticalVisibility: .init(#/VV[0-9]{3}(?:CB)?/#),
    allowsLayersWithVerticalVisibility: false
  )
}

extension WeatherGrammar {

  /// FMH-1 12.6.8 and table 8-5, with the intensities of FAA-H-8083-28B
  /// 24.4.3.8.1, which include unknown precipitation (`-UP`).
  fileprivate static let faa = Self(
    precipitation: [
      .drizzle, .rain, .snow, .snowGrains, .iceCrystals, .icePellets, .hail, .snowPellets,
      .unknownPrecipitation
    ],
    solitary: [
      .mist, .fog, .smoke, .volcanicAsh, .dust, .sand, .haze, .dustWhirls, .squalls, .funnelCloud,
      .sandstorm, .dustStorm, .thunderstorm
    ],
    descriptors: [
      .shallow: .init(ungraded: [.fog]),
      .partial: .init(ungraded: [.fog]),
      .patchy: .init(ungraded: [.fog]),
      .lowDrifting: .init(ungraded: [.dust, .sand, .snow]),
      .blowing: .init(ungraded: [.dust, .sand, .snow, .spray]),
      .showering: .init(precipitation: convective),
      .thunderstorms: .init(precipitation: convective),
      .freezing: .init(ungraded: [.fog], precipitation: [.drizzle, .rain])
    ],
    // FMH-1 8.4.1: ice crystals and hail have no intensity.
    graded: [
      .drizzle, .rain, .snow, .snowGrains, .icePellets, .snowPellets, .unknownPrecipitation
    ],
    // `+FC` is a tornado or waterspout.
    heavySolitary: [.funnelCloud, .sandstorm, .dustStorm],
    vicinity: ["TS", "FG", "SH", "PO", "BLDU", "BLSA", "BLSN", "SS", "DS"],
    // FMH-1 12.6.8: no more than three groups.
    maxGroups: 3
  )

  /// NWSI 10-813 B2.6 and appendix E, which have no unknown precipitation or intensity of
  /// snow pellets, but do have freezing snow grains (`FZSG`) and spray that is not
  /// blowing (`PY`). FAA-H-8083-28B table 27-5 for weather in the vicinity.
  fileprivate static let weatherService = {
    var weather = forecast(vicinity: ["FG", "SH", "TS"])
    weather.graded.remove(.snowPellets)
    weather.descriptors[.freezing]?.ungraded.insert(.snowGrains)
    weather.solitary.insert(.spray)
    return weather
  }()

  /// AFMAN 15-124 1.3.6, which combines two types of precipitation at most.
  fileprivate static let military = {
    var weather = forecast(
      vicinity: ["TS", "SH", "FG", "BLSN", "BLDU", "BLSA", "PO", "SS", "DS"]
    )
    weather.maxPrecipitationTypes = 2
    return weather
  }()

  private static let convective: Set<Weather.Phenomenon> = [
    .rain, .snow, .icePellets, .snowPellets, .hail
  ]

  private static func forecast(vicinity: Set<String>) -> Self {
    var weather = faa
    weather.precipitation.remove(.unknownPrecipitation)
    weather.graded.remove(.unknownPrecipitation)
    weather.vicinity = vicinity
    return weather
  }
}
