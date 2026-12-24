import Foundation

/// The rules of a ``ReportStandard``: which forms it allows for each group of a
/// report, in which order, and how many times.
struct ReportGrammar: Sendable {

  /// The rules for METAR and SPECI reports.
  let metar: METARGrammar

  /// The rules for TAFs.
  let taf: TAFGrammar

  /// Whether any part of a report can have the given weather.
  func admits(_ weather: Weather) -> Bool {
    metar.weather.admits(weather) || taf.forms.contains { $0.sky.weather.admits(weather) }
  }
}

extension ReportStandard {

  /// The rules of this standard.
  var grammar: ReportGrammar {
    switch self {
      case .faa: .faa
      case .icao: .icao
      case .canada: .canada
    }
  }
}

/// The rules for METAR and SPECI reports. Groups are listed in report order; one
/// that is `nil` or not allowed has no place in the standard's reports.
struct METARGrammar: Sendable {
  let stationID: GroupPattern
  let correction: Correction

  /// Whether `NIL` can replace the report.
  let allowsMissing: Bool

  /// Whether wind, visibility, clouds, temperature, and altimeter setting must all
  /// be there, with slashes for one that was not observed.
  let requiresEveryElement: Bool

  let wind: GroupPattern

  /// Whether `CAVOK` can replace visibility, runway visual range, weather, and
  /// clouds.
  let allowsCAVOK: Bool

  let visibility: GroupPattern

  /// Whether visibilities above 10 miles are reported, which makes `10SM` a distance
  /// like any other. If not, it stands for all of them.
  let reportsVisibilityBeyondTenMiles: Bool

  /// The lowest visibility, when it differs from the prevailing one.
  let minimumVisibility: GroupPattern?

  let runwayVisibility: GroupPattern
  let maxRunwayVisibilities: Int?
  let weather: WeatherGrammar
  let sky: SkyGrammar
  let temperatures: GroupPattern
  let altimeter: GroupPattern

  /// Recent weather groups, including `RE//`.
  let recentWeather: GroupPattern?

  let runwayWindshear: GroupPattern?
  let seaSurface: GroupPattern?
  let runwayState: GroupPattern?
  let trend: TrendGrammar?

  /// Whether the text after `RMK` has the meanings the remark parsers know. If
  /// not, it is kept as it is.
  let decodesRemarks: Bool

  /// How a report is marked as a correction.
  enum Correction: Sendable {

    /// `COR` in the place of `AUTO`.
    case inPlaceOfAutomated

    /// `COR` before the station.
    case beforeStation

    /// `CCA`, `CCB`, and so on after `AUTO`.
    case lettered
  }
}

/// The rules for the trend forecast at the end of a METAR.
struct TrendGrammar: Sendable {

  /// The times a change begins (`FM`) and ends (`TL`).
  let from, until: GroupPattern

  /// The time a change occurs (`AT`).
  let at: GroupPattern

  let wind: GroupPattern
  let sky: ForecastSkyGrammar
}
