import Foundation

extension Error {
  private typealias MalformedGroup = (pattern: GroupPattern, error: @Sendable (String) -> Self)

  private static let malformedGroups: [MalformedGroup] =
    [
      (.init(#/[0-9A-Z\/]*[0-9\/](?:KTS?|MPS|KMH|KPH)/#), Error.invalidWinds),
      (.init(#/[0-9A-Z\/+]*SM/#), Error.invalidVisibility),
      (.init(#/(?:[AQ]|QNH)[0-9\/]+(?:INS)?/#), Error.invalidAltimeter),
      (.init(#/(?:FEW|SCT|BKN|OVC|VV)[0-9A-Z\/]*/#), Error.invalidConditions),
      (.init(#/[-+]VC[A-Z]+/#), Error.invalidWeather),
      (.init(#/M?[0-9]{1,2}\/(?:M?[0-9]{0,2}|\/\/)/#), Error.invalidTempDewpoint)
    ]
  private static let malformedWindshear: MalformedGroup = (
    .init(#/WS[0-9][0-9A-Z\/]*/#), Error.invalidWindshear
  )
  private static let malformedIcing: MalformedGroup = (
    .init(#/6[0-9\/]{3,}/#), Error.invalidIcing
  )
  private static let malformedTurbulence: MalformedGroup = (
    .init(#/5[0-9X][0-9\/]{2,}/#), Error.invalidTurbulence
  )
  private static let malformedTemperature: MalformedGroup = (
    .init(#/T[XN]M?[0-9\/][0-9A-Z\/]*/#), Error.invalidForecastTemperature
  )

  /**
   The error for a body group that a standard has no place for. If it is a
   malformed group of a recognizable kind, that is the error for its kind;
   otherwise it is ``unexpectedGroup(_:)``, including for a group that would be
   allowed at another position or by another standard.

   - Parameter group: The group.
   - Parameter form: The form of the forecast that the group is in, or `nil` if it is not
                     in one. The kinds of group that only some forecasts have are not
                     recognizable elsewhere.
   */
  static func misplaced(_ group: Substring, in form: TAFForm? = nil) throws(Self) -> Self {
    for standard in ReportStandard.allCases
    where try standard.grammar.hasForm(of: group) {
      return .unexpectedGroup(String(group))
    }
    for (pattern, error) in malformedGroups + malformedGroups(in: form)
    where try pattern.matches(group) {
      return error(String(group))
    }
    if try WeatherParser.shared.parseGroup(group) != nil { return .invalidWeather(String(group)) }
    return .unexpectedGroup(String(group))
  }

  /// The malformed groups of the kinds that only some forecasts have.
  private static func malformedGroups(in form: TAFForm?) -> [MalformedGroup] {
    guard let form else { return [] }
    return (form.windshear == nil ? [] : [malformedWindshear])
      + (form.military == nil ? [] : [malformedIcing, malformedTurbulence])
      + (form.temperatures == nil ? [] : [malformedTemperature])
  }
}

extension ReportGrammar {

  /// Whether any group of a report can take the form of the given text.
  fileprivate func hasForm(of group: Substring) throws(Error) -> Bool {
    if try metar.hasForm(of: group) { return true }
    for form in taf.forms where try form.hasForm(of: group) { return true }
    return false
  }
}

extension TAFForm {

  /// Whether any forecast group has a part that can take the form of the given text.
  fileprivate func hasForm(of group: Substring) throws(Error) -> Bool {
    let patterns = [
      wind, sky.visibility, windshear?.pattern, military?.volcanicAsh, military?.icing,
      military?.turbulence, military?.altimeter, temperatures?.pattern
    ]
    for case let pattern? in patterns where try pattern.matches(group) { return true }
    if try sky.clouds.matches(group) { return true }
    return try sky.weather.matches(group)
  }
}

extension METARGrammar {

  /// Whether any group of a report can take the form of the given text.
  fileprivate func hasForm(of group: Substring) throws(Error) -> Bool {
    let patterns = [
      wind, visibility, minimumVisibility, runwayVisibility, temperatures, altimeter, recentWeather,
      seaSurface, runwayState
    ]
    for pattern in patterns {
      if let pattern, try pattern.matches(group) { return true }
    }
    if try sky.matches(group) { return true }
    return try weather.matches(group)
  }
}
