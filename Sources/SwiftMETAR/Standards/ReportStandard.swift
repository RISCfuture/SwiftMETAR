/**
 The published standard a report is written to. Each standard has its own code
 form, and a report is parsed strictly under the one you name: a group that
 belongs only to another standard is an error.
 */
public enum ReportStandard: String, Codable, CaseIterable, Sendable {

  /// United States: the Federal Meteorological Handbook No. 1 for METARs, and
  /// NWS Instruction 10-813 or AFMAN 15-124 for TAFs, as summarized in the
  /// _Aviation Weather Handbook_ (FAA-H-8083-28).
  case faa

  /// International: ICAO _Procedures for Air Navigation Services —
  /// Meteorology_ (Doc 10157) and the _WMO Manual on Codes_ (WMO-No. 306).
  /// This is the standard used in most of the world.
  case icao

  /// Canada: the _Manual of Surface Weather Observation Standards_ (MANOBS)
  /// for METARs and the _Manual of Standards and Procedures for Aviation
  /// Weather Forecasts_ (MANAIR) for TAFs.
  case canada
}
