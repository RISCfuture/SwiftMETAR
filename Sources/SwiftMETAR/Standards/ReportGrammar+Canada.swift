import RegexBuilder

extension ReportGrammar {

  /// _Manual of Surface Weather Observation Standards_ (MANOBS), and _Manual of
  /// Standards and Procedures for Aviation Forecasts_ (MANAIR).
  static let canada = Self(metar: .canada, taf: .canada)
}

extension METARGrammar {
  fileprivate static let canada = Self(
    // MANOBS 11.2.2.2: Canadian indicators begin with C.
    stationID: .init(#/C[A-Z]{3}/#),
    // MANOBS 11.2.2.5: CCA for the first correction, then CCB, and so on.
    correction: .lettered,
    allowsMissing: false,
    requiresEveryElement: false,
    wind: .init(words: 1...2, CodeFragment.windInKnots),
    allowsCAVOK: false,
    // MANOBS 4.5.1: statute miles, in fractions down to an eighth.
    visibility: .init(
      words: 1...2,
      Regex {
        ChoiceOf {
          Regex {
            Optionally { CodeFragment.wholeMilesBeforeFraction }
            CodeFragment.fractionOfMile
          }
          CodeFragment.wholeMiles
        }
        "SM"
      }
    ),
    // MANOBS table 4-1: whole miles up to 15, and multiples of 5 beyond.
    reportsVisibilityBeyondTenMiles: true,
    minimumVisibility: nil,
    // MANOBS 11.2.2.10: feet, with the tendency after a second slash.
    runwayVisibility: .init(
      Regex {
        "R"
        CodeFragment.runway
        "/"
        CodeFragment.runwayVisualRangeInFeet
        Optionally { #/\/[UDN]/# }
      }
    ),
    maxRunwayVisibilities: nil,
    weather: .canada,
    sky: .init(
      // MANOBS 12.2.4.1: automated stations report a clear sky as CLR, NCD, or
      // CLR BLO 250.
      absence: .init(words: 1...3, #/SKC|CLR(?: BLO 250)?|NCD/#),
      layer: .init(#/(?:FEW|SCT|BKN|OVC)[0-9]{3}(?:CB|TCU)?/#),
      maxLayers: nil,
      // MANOBS 11.2.1: layers and a vertical visibility can both be reported.
      verticalVisibility: .init(#/VV[0-9]{3}/#),
      allowsLayersWithVerticalVisibility: true
    ),
    // A station whose dew point is missing leaves the slash.
    temperatures: .init(
      Regex {
        CodeFragment.temperature
        "/"
        Optionally { CodeFragment.temperature }
      }
    ),
    altimeter: .init(#/A[0-9]{4}/#),
    recentWeather: nil,
    // MANOBS 11.2.2.18.
    runwayWindshear: .init(
      words: 2...3,
      Regex {
        "WS "
        ChoiceOf {
          Regex {
            "RWY"
            CodeFragment.runway
          }
          "ALL RWY"
        }
      }
    ),
    seaSurface: nil,
    runwayState: nil,
    trend: nil,
    decodesRemarks: true
  )
}

extension TAFGrammar {

  /// MANAIR 2.5.2 through 2.6.17.
  fileprivate static let canada = Self(
    stationID: METARGrammar.canada.stationID,
    // MANAIR 2.6.2: AMD is the only modifier.
    allowsCorrection: false,
    allowsCancellation: true,
    forms: [
      .init(
        wind: .init(CodeFragment.windInKnots),
        sky: .init(
          allowsCAVOK: false,
          visibility: .init(words: 1...2, forecastMiles),
          weather: .canadianForecast,
          clouds: .init(
            absence: .init(#/SKC/#),
            layer: .init(#/(?:FEW|SCT|BKN|OVC)[0-9]{3}(?:CB)?/#),
            // MANAIR 2.6.13.1: no more than three layers, except for cumulonimbus.
            maxLayers: 3,
            verticalVisibility: .init(#/VV[0-9]{3}/#),
            allowsLayersWithVerticalVisibility: false,
            allowsAdditionalCumulonimbus: true
          )
        ),
        // MANAIR 2.6.12: after TEMPO or BECMG.
        noSignificantWeather: [.temporary, .becoming],
        vicinityWeather: .all,
        // MANAIR 2.5.2: directly after the wind.
        windshear: .init(
          pattern: .init(CodeFragment.windshear),
          kinds: .all,
          followsWind: true
        ),
        military: nil,
        // MANAIR 2.6.14: PROB does not modify TEMPO.
        changes: [.from, .becoming, .temporary, .probability],
        probabilities: [.thirty, .forty],
        // MANAIR 2.6.14: one PROB group in each self-contained part period.
        maxProbabilitiesPerPart: 1,
        temperatures: nil,
        amendmentNote: nil
      )
    ],
    allowsRemarks: true
  )

  /// MANAIR 2.6.10: eighths up to 3/4, quarters up to 2 1/2, whole miles up to 6, and
  /// P6SM for more.
  private static var forecastMiles: Regex<Substring> {
    #/(?:P6|[0-6]|[135]/8|1/2|[13]/4|1 (?:1/2|[13]/4)|2 1/[24])SM/#
  }
}

extension WeatherGrammar {

  /// MANOBS chapter 6 and table 11-1.
  fileprivate static let canada = Self(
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
      .blowing: .init(ungraded: [.dust, .sand, .snow]),
      .showering: .init(precipitation: convective),
      .thunderstorms: .init(precipitation: convective),
      // MANOBS 6.6.2.3: freezing precipitation is always a group of its own.
      .freezing: .init(ungraded: [.fog], alone: [.drizzle, .rain, .unknownPrecipitation])
    ],
    // MANOBS 6.6.2.5: ice crystals have no intensity.
    graded: [
      .drizzle, .rain, .snow, .snowGrains, .icePellets, .hail, .snowPellets, .unknownPrecipitation
    ],
    heavySolitary: [.dustWhirls, .funnelCloud, .sandstorm, .dustStorm],
    // MANOBS 6.7.11, and 12.2 for thunderstorms.
    vicinity: ["TS", "SH", "FG", "BLSN", "BLDU", "BLSA", "PO", "DS", "SS", "VA"],
    maxGroups: nil
  )

  /// MANAIR 2.6.11.2, which allows drizzle and ice crystals only on their own, and sand
  /// only as blowing or drifting. By 2.6.11.1, dust whirls have no intensity, and there
  /// are no showers or thunderstorms of ice pellets alone.
  fileprivate static let canadianForecast = {
    var weather = canada
    weather.precipitation.subtract([.drizzle, .iceCrystals, .unknownPrecipitation])
    weather.graded.remove(.unknownPrecipitation)
    weather.heavySolitary.remove(.dustWhirls)
    weather.solitary.formUnion([.drizzle, .iceCrystals])
    weather.solitary.remove(.sand)
    let showery = convective.subtracting([.icePellets, .unknownPrecipitation])
    weather.descriptors[.showering] = .init(precipitation: showery)
    weather.descriptors[.thunderstorms] = .init(precipitation: showery)
    weather.descriptors[.freezing] = .init(ungraded: [.fog], alone: [.drizzle, .rain])
    weather.vicinity.insert("FC")
    weather.maxGroups = 3
    return weather
  }()

  private static let convective: Set<Weather.Phenomenon> = [
    .rain, .snow, .icePellets, .snowPellets, .hail, .unknownPrecipitation
  ]
}
