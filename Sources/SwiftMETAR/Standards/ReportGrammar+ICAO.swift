import RegexBuilder

extension ReportGrammar {

  /// ICAO Doc 10157 (PANS-MET), and WMO-No. 306, FM 15 METAR and FM 51 TAF.
  static let icao = Self(metar: .icao, taf: .icao)
}

extension METARGrammar {
  fileprivate static let icao = Self(
    // PANS-MET table A2-2: an ICAO location indicator.
    stationID: .init(#/[A-Z]{4}/#),
    correction: .beforeStation,
    allowsMissing: true,
    // PANS-MET table A2-2: these are mandatory, and note 12 replaces what is missing
    // with slashes. WMO-No. 306 15.4 does the same for automatic stations.
    requiresEveryElement: true,
    // PANS-MET table A2-2: slashes replace whichever part is missing.
    wind: .init(
      words: 1...2,
      Regex {
        ChoiceOf {
          CodeFragment.direction
          "VRB"
          "///"
        }
        ChoiceOf {
          CodeFragment.windSpeeds
          #///(?:KT|MPS)/#
        }
        Optionally {
          " "
          CodeFragment.directionRange
        }
      }
    ),
    allowsCAVOK: true,
    // WMO-No. 306 15.6: metres.
    visibility: .init(#/[0-9]{4}|\/{4}/#),
    reportsVisibilityBeyondTenMiles: false,
    // WMO-No. 306 15.6.2: the direction is one of eight compass points.
    minimumVisibility: .init(#/[0-9]{4}(?:N|NE|E|SE|S|SW|W|NW)?/#),
    // WMO-No. 306 15.7: metres without a unit, and the past tendency, for up to
    // four runways.
    runwayVisibility: .init(
      Regex {
        "R"
        CodeFragment.runway
        "/"
        #/[MP]?[0-9]{4}[UDN]?|\/{4}/#
      }
    ),
    maxRunwayVisibilities: 4,
    weather: .icaoObserved,
    sky: .init(
      absence: .init(#/NSC|NCD/#),
      // PANS-MET table A2-2: slashes replace the amount, height, or type.
      // WMO-No. 306 15.4: three or six slashes replace a whole cloud group.
      layer: .init(
        #/(?:FEW|SCT|BKN|OVC|\/{3})(?:[0-9]{3}|\/{3})(?:CB|TCU|\/{3})?|\/{3}(?:CB|TCU)?/#
      ),
      // PANS-MET table A2-2, note 14: no more than four layers.
      maxLayers: 4,
      verticalVisibility: .init(#/VV(?:[0-9]{3}|\/{3})/#),
      allowsLayersWithVerticalVisibility: false
    ),
    temperatures: .init(
      Regex {
        temperature
        "/"
        temperature
      }
    ),
    altimeter: .init(#/Q(?:[0-9]{4}|\/{4})/#),
    // WMO-No. 306 15.13.2: these types of present weather, without an intensity, in
    // up to three groups.
    recentWeather: .init(
      #/RE(?:(?:FZ|SH|TS)?(?:DZ|RA|SN|SG|PL|GR|GS|UP){1,3}|TS|BLSN|SS|DS|FC|VA|\/{2})/#
    ),
    // WMO-No. 306 15.13.3.
    runwayWindshear: .init(
      words: 2...3,
      Regex {
        "WS "
        ChoiceOf {
          Regex {
            "R"
            CodeFragment.runway
          }
          "ALL RWY"
        }
      }
    ),
    // WMO-No. 306 15.13.5: the temperature, then a state of sea or a wave height.
    seaSurface: .init(
      Regex {
        "W"
        temperature
        #/\/(?:S[0-9\/]|H(?:[0-9]{1,3}|\/{3}))/#
      }
    ),
    // WMO-No. 306 15.13.6, with 88 for all runways and 99 for a repeated report. The
    // deposit, extent, and depth have code tables 0919, 0519, and 1079.
    runwayState: .init(
      Regex {
        "R"
        ChoiceOf {
          "/SNOCLO"
          Regex {
            ChoiceOf {
              CodeFragment.runway
              "88"
              "99"
            }
            ChoiceOf {
              #/\/[0-9\/][1259\/](?:[0-8][0-9]|9[02-9]|\/{2})/#
              // WMO-No. 306 has only slashes after this, but stations give the friction.
              "/CLRD"
            }
            runwayFriction
          }
        }
      }
    ),
    trend: .icao,
    // WMO-No. 306 15.15: remarks are for national use.
    decodesRemarks: false
  )

  /// WMO-No. 306 code table 0366: the friction coefficient or braking action.
  private static var runwayFriction: Regex<Substring> { #/[0-8][0-9]|9[0-59]|\/{2}/# }

  /// A temperature, or slashes for one that is missing.
  private static var temperature: Regex<Substring> {
    Regex {
      ChoiceOf {
        CodeFragment.temperature
        "//"
      }
    }
  }
}

extension TrendGrammar {

  /// PANS-MET table A2-2, trend forecast, and WMO-No. 306 15.14.
  fileprivate static let icao = Self(
    // WMO-No. 306 15.14.3.
    from: .init(
      Regex {
        "FM"
        CodeFragment.timeOfDay
      }
    ),
    // WMO-No. 306 15.14.5 (e): midnight is 2400, not 0000, when a change ends then.
    until: .init(
      Regex {
        "TL"
        NegativeLookahead { "0000" }
        ChoiceOf {
          CodeFragment.timeOfDay
          "2400"
        }
      }
    ),
    at: .init(
      Regex {
        "AT"
        CodeFragment.timeOfDay
      }
    ),
    // PANS-MET table A2-2: unlike the wind of a report or TAF, it cannot be variable.
    wind: .init(
      Regex {
        CodeFragment.direction
        CodeFragment.windSpeeds
      }
    ),
    sky: .icao
  )
}

extension ForecastSkyGrammar {

  /// PANS-MET tables A2-2 (trend forecast) and A4-1 (TAF), and WMO-No. 306 15.14
  /// and FM 51.
  fileprivate static let icao = Self(
    allowsCAVOK: true,
    visibility: .init(#/[0-9]{4}/#),
    weather: .icaoForecast,
    clouds: .init(
      absence: .init(#/NSC/#),
      layer: .init(#/(?:FEW|SCT|BKN|OVC)[0-9]{3}(?:CB|TCU)?/#),
      maxLayers: 4,
      verticalVisibility: .init(#/VV(?:[0-9]{3}|\/{3})/#),
      allowsLayersWithVerticalVisibility: false
    )
  )
}

extension TAFGrammar {

  /// PANS-MET table A4-1, and WMO-No. 306 FM 51.
  fileprivate static let icao = Self(
    stationID: METARGrammar.icao.stationID,
    allowsCorrection: true,
    allowsCancellation: true,
    forms: [
      .init(
        wind: .init(CodeFragment.forecastWind),
        sky: .icao,
        noSignificantWeather: .anyChange,
        vicinityWeather: [],
        windshear: nil,
        military: nil,
        changes: .anyChange,
        // WMO-No. 306 51.9.1: no other values are used.
        probabilities: [.thirty, .forty],
        maxProbabilitiesPerPart: nil,
        // PANS-MET table A4-1, note 9: at most two maximums and two minimums,
        // before any changes.
        temperatures: .init(
          pattern: .init(CodeFragment.temperatureExtreme),
          maxOfEachType: 2,
          followsAnyForecast: false
        ),
        amendmentNote: nil
      )
    ],
    allowsRemarks: false
  )
}

extension WeatherGrammar {

  /// WMO-No. 306 15.8 and code table 4678.
  fileprivate static let icaoObserved = Self(
    precipitation: icaoForecast.precipitation,
    // WMO-No. 306 15.8.6: unknown precipitation is combined with descriptors, but not
    // with other precipitation.
    solitary: icaoForecast.solitary.union([.unknownPrecipitation]),
    descriptors: icaoForecast.descriptors.merging([
      .showering: .init(alone: [.unknownPrecipitation], precipitation: convective),
      .thunderstorms: .init(alone: [.unknownPrecipitation], precipitation: convective),
      .freezing: .init(
        ungraded: [.fog],
        alone: [.unknownPrecipitation],
        precipitation: [.drizzle, .rain]
      )
    ]) { $1 },
    graded: icaoForecast.graded.union([.unknownPrecipitation]),
    heavySolitary: icaoForecast.heavySolitary,
    // WMO-No. 306 15.8.10.
    vicinity: ["TS", "DS", "SS", "FG", "FC", "SH", "PO", "BLDU", "BLSA", "BLSN", "VA"],
    // WMO-No. 306 15.8.1: up to three groups, or `//` for weather that could not
    // be observed.
    maxGroups: 3,
    allowsNotObserved: true
  )

  /// As observed weather, less what only a sensor or an observer can report:
  /// unknown precipitation, and weather in the vicinity.
  fileprivate static let icaoForecast = Self(
    precipitation: [.drizzle, .rain, .snow, .snowGrains, .icePellets, .hail, .snowPellets],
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
      .freezing: .init(ungraded: [.fog], precipitation: [.drizzle, .rain])
    ],
    graded: [.drizzle, .rain, .snow, .snowGrains, .icePellets, .hail, .snowPellets],
    heavySolitary: [.dustWhirls, .funnelCloud, .sandstorm, .dustStorm],
    vicinity: [],
    maxGroups: 3
  )

  private static let convective: Set<Weather.Phenomenon> = [.rain, .snow, .snowPellets, .hail]
}

extension CodeFragment {

  /// A wind whose direction and speed are both given.
  fileprivate static var forecastWind: Regex<Substring> {
    Regex {
      ChoiceOf {
        direction
        "VRB"
      }
      windSpeeds
    }
  }

  /// A speed and gust with their unit. `P` marks a speed above what each unit can
  /// report (PANS-MET table A2-2): 99 knots, or 49 metres per second.
  fileprivate static var windSpeeds: Regex<Substring> {
    #/(?:P99|[1-9]?[0-9]{2})(?:G(?:P99|[1-9]?[0-9]{2}))?KT|(?:P49|[1-9]?[0-9]{2})(?:G(?:P49|[1-9]?[0-9]{2}))?MPS/#
  }
}
