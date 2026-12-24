import Foundation

enum RemarksParser {

  private static let marker: Substring = "RMK"

  /// One shared set of remark parsers, built and warmed once. Warming compiles every
  /// parser's regexes single-threaded here, so both the async and synchronous parsing
  /// paths reuse the same compiled regexes and never build them concurrently.
  static let sharedParsers: [any RemarkParser] = {
    let parsers = makeParsers()
    for parser in parsers { parser.warmUp() }
    return parsers
  }()

  /// Builds the set of remark parsers. Called once to populate ``sharedParsers``,
  /// which every parsing path then reuses.
  private static func makeParsers() -> [any RemarkParser] {
    [
      ThunderstormBeginEndParser(),

      AircraftMishapParser(), CloudTypesParser(), DailyPrecipitationAmountParser(),
      DailyTemperatureExtremeParser(), HailstoneSizeParser(), HourlyPrecipitationAmountParser(),
      LightningParser(), NoSPECIParser(), ObscurationParser(),
      ObservationTypeParser(), ObservedPrecipitationParser(), ObservedVisibilityParser(),
      PeakWindsParser(), PeriodicIceAccretionAmountParser(), PeriodicPrecipitationAmountParser(),
      PrecipitationBeginEndParser(), PressureTendencyParser(), RapidPressureChangeParser(),
      RapidSnowIncreaseParser(), RunwayCeilingParser(), RunwayVisibilityParser(),
      SeaLevelPressureParser(), SectorVisibilityParser(), SensorStatusParser(),
      SignificantCloudsParser(), SixHourTemperatureExtremeParser(), SnowDepthParser(),
      SunshineDurationParser(), TemperatureDewpointParser(),
      ThunderstormLocationParser(), TornadicActivityParser(), VariableCeilingHeightParser(),
      VariablePrevailingVisibilityParser(), VariableSkyConditionParser(),
      WaterEquivalentDepthParser(),
      WindShiftParser(), RelativeHumidityParser(), WindDataEstimatedParser(),
      LastParser(), NextParser(), NoAmendmentsAfterParser(), NavalForecasterParser(),

      WindChangeParser(), VariableWindDirectionParser(),

      MaintenanceParser(), CorrectionParser(),

      NOSIGParser()
    ]
  }

  /// Removes everything after `RMK` from `parts`, if it is there. Unless `decoding`
  /// is set, the text is kept as a single ``Remark/unknown(_:)`` remark.
  static func takeSection(
    _ parts: inout [Substring],
    date: DateComponents,
    decoding: Bool
  ) -> (entries: [RemarkEntry], text: String)? {
    guard parts.take(marker), !parts.isEmpty else { return nil }

    let text = parts.joined(separator: " ")
    parts.removeAll()
    guard decoding else { return ([.init(remark: .unknown(text), urgency: .unknown)], text) }
    return (parse(text, date: date), text)
  }

  /// Decodes the text of a remarks section, without its `RMK`. Whatever no parser
  /// recognizes, or has an impossible value such as `PK WND 28045/99`, becomes a single
  /// ``Remark/unknown(_:)`` remark.
  static func parse(_ text: String, date: DateComponents) -> [RemarkEntry] {
    var remaining = text
    var remarks = [RemarkEntry]()
    for parser in sharedParsers {
      while let remark = try? parser.parse(remarks: &remaining, date: date) {
        remarks.append(.init(remark: remark, urgency: parser.urgency))
      }
    }

    let unrecognized = remaining.trimmingCharacters(in: .whitespaces)
    if !unrecognized.isEmpty {
      remarks.append(.init(remark: .unknown(unrecognized), urgency: .unknown))
    }
    return remarks
  }
}
