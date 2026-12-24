/// Where the text of a report was obtained. Some distributors rearrange a report
/// before passing it on.
public enum ReportSource: Sendable {

  /// The report is as its station issued it.
  case original

  /**
   The report was downloaded from aviationweather.gov, which moves the `COR` of
   a METAR from before the station to after the time: `METAR COR EGLL 240720Z`
   becomes `METAR EGLL 240720Z COR`. It is moved back before an
   ``ReportStandard/icao`` METAR is parsed. Other reports are unaffected.
   */
  case aviationWeatherCenter
}
