import Foundation

enum METARTemperatureParser {
  private static let rx = LockedRegex(
    #/(?<temperature>M?[0-9]{2}|\/{2})\/(?<dewpoint>M?[0-9]{2}|\/{2})?/#
  )

  /// Parses a temperature and dew point group, either of which can be missing.
  static func parse(_ group: String) throws(Error) -> (
    temperature: CodedTemperature?, dewpoint: CodedTemperature?
  ) {
    guard let match = try rx.wholeMatch(in: group) else { throw Error.invalidTempDewpoint(group) }
    return (.init(match.temperature), match.dewpoint.flatMap { .init($0) })
  }
}
