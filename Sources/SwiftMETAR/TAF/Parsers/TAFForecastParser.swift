import Foundation

/// Parses the forecast groups of a TAF under the rules of a ``TAFForm``.
struct TAFForecastParser {
  private static let changeIndicator = GroupPattern(#/TEMPO|BECMG|PROB[0-9]*|FM[0-9]+Z?/#)
  private static let malformedTemperature = GroupPattern(#/T[XN]M?[0-9\/].*/#)
  private static let windshearConditions = "WSCONDS"

  let standard: ReportStandard
  let form: TAFForm

  /// When the TAF was issued. Dates are resolved to the month that puts them closest
  /// to it.
  let issuedAt: DateComponents

  /// The groups of the initial forecast at the front of `parts`, up to the first
  /// change to it.
  static func initialForecast(in parts: [Substring]) throws(Error) -> ArraySlice<Substring> {
    for (index, group) in parts.enumerated() where try changeIndicator.matches(group) {
      return parts[..<index]
    }
    return parts[...]
  }

  /// Whether a change group is at the front of `parts`.
  private static func startsWithChange(_ parts: [Substring]) throws(Error) -> Bool {
    guard let group = parts.first else { return false }
    return try changeIndicator.matches(group)
  }

  /// Parses the initial forecast and the changes to it, with the temperatures and text
  /// among and after them.
  func parse(_ parts: inout [Substring]) throws(Error) -> Forecast {
    var forecast = Forecast(form: form)
    repeat {
      var group = try parseGroup(
        &parts,
        isInitial: forecast.groups.isEmpty,
        after: forecast.groups
      )
      let text = try takeText(&parts, after: group)
      let temperatures = try takeTemperatures(
        &parts,
        after: forecast.groups + [group]
      )
      let laterText = try takeText(&parts, following: temperatures)

      forecast.temperatures.append(contentsOf: temperatures)
      if parts.isEmpty {
        forecast.closingText = laterText.isEmpty ? nil : laterText.joined(separator: " ")
        add(text, to: &group, writtenAt: issuedAt)
      } else {
        if group.altimeter == nil, let word = laterText.first {
          throw try misplaced(word)
        }
        add(text + laterText, to: &group, writtenAt: issuedAt)
      }
      forecast.groups.append(group)
    } while try Self.startsWithChange(parts)

    if let note = try form.amendmentNote?.take(&parts) { forecast.closingText = note }
    forecast.absentGroup = absentGroup(in: forecast.groups)
    return forecast
  }

  /// Parses a forecast group that is all there is in `parts`.
  func parseSingleGroup(_ parts: [Substring]) throws(Error) -> TAF.Group {
    var parts = parts
    var group = try parseGroup(&parts, isInitial: try !Self.startsWithChange(parts))
    let text = try takeText(&parts, after: group)
    add(text, to: &group, writtenAt: group.period.start)
    if let group = parts.first { throw try misplaced(group) }
    if let absentGroup = absentGroup(in: [group]) { throw .missingGroup(absentGroup) }
    return group
  }

  /// The first wind or visibility that is absent from a forecast that stands on its
  /// own, or `nil` if there is none.
  func absentGroup(in groups: [TAF.Group]) -> Error.RequiredGroup? {
    for group in groups
    where TAFForm.selfContained.contains(group.period.kind) && hasElements(group) {
      if group.wind == nil { return .wind }
      if group.visibility == nil { return .visibility }
    }
    return nil
  }

  private func misplaced(_ group: Substring) throws(Error) -> Error {
    try .misplaced(group, in: form)
  }

  /// Parses a group's period and the elements it forecasts.
  private func parseGroup(
    _ parts: inout [Substring],
    isInitial: Bool,
    after earlier: [TAF.Group] = []
  ) throws(Error) -> TAF.Group {
    let forecast = parts
    let period = try parsePeriod(&parts, isInitial: isInitial, after: earlier)

    var group = TAF.Group(standard: standard, period: period)
    try parseElements(&parts, of: &group)
    let canBeEmpty = isInitial ? try hasAmendmentNote(parts) : false
    guard hasElements(group) || canBeEmpty else {
      throw try emptyGroupError(forecast[0], before: parts)
    }

    group.text = forecast.dropLast(parts.count).joined(separator: " ")
    return group
  }

  private func parsePeriod(
    _ parts: inout [Substring],
    isInitial: Bool,
    after earlier: [TAF.Group]
  ) throws(Error) -> TAF.Group.Period {
    guard let indicator = parts.first else { throw .badFormat }
    guard let period = try PeriodParser.shared.parse(&parts, issuedAt: issuedAt.date) else {
      throw .invalidPeriod(String(indicator))
    }
    guard isInitial ? period.kind == .initial : form.allowsChange(period, after: earlier) else {
      throw .unexpectedGroup(String(indicator))
    }
    return period
  }

  private func parseElements(
    _ parts: inout [Substring],
    of group: inout TAF.Group
  ) throws(Error) {
    let kind = group.period.kind

    group.wind = try form.wind.take(&parts).map(Wind.init(coded:))
    if form.windshear?.followsWind == true { try parseWindshear(&parts, of: &group) }

    let sky = try form.sky(in: kind).take(&parts)
    group.visibility = sky.visibility
    group.weather = sky.weather
    group.conditions = sky.conditions

    group.volcanicAsh = try form.military?.volcanicAsh.take(&parts).map(VolcanicAsh.init(coded:))
    if form.windshear?.followsWind == false { try parseWindshear(&parts, of: &group) }
    if let military = form.military {
      group.icing = try military.icing.takeAll(&parts).map(Icing.init(coded:))
      group.turbulence = try military.turbulence.takeAll(&parts).map(Turbulence.init(coded:))
      if military.altimeterKinds.contains(kind) {
        group.altimeter = try military.altimeter.take(&parts).map(Altimeter.init(codedForecast:))
      }
    }
  }

  private func parseWindshear(
    _ parts: inout [Substring],
    of group: inout TAF.Group
  ) throws(Error) {
    guard let rule = form.windshear, rule.kinds.contains(group.period.kind),
      let windshear = try rule.pattern.take(&parts)
    else { return }

    if windshear == Self.windshearConditions {
      group.windshearConditions = true
    } else {
      group.windshear = try Windshear(coded: windshear)
    }
  }

  private func hasElements(_ group: TAF.Group) -> Bool {
    var empty = TAF.Group(standard: group.standard, period: group.period)
    empty.text = group.text
    return group != empty
  }

  private func hasAmendmentNote(_ parts: [Substring]) throws(Error) -> Bool {
    var parts = parts
    return try form.amendmentNote?.take(&parts) != nil
  }

  /// The error for a group without any elements, which blames what is in their place,
  /// or else the group itself.
  private func emptyGroupError(
    _ indicator: Substring,
    before parts: [Substring]
  ) throws(Error) -> Error {
    guard let next = parts.first, try !Self.startsWithChange(parts) else {
      return .unexpectedGroup(String(indicator))
    }
    return try misplaced(next)
  }

  /// Removes the temperatures at the front of `parts`, if this is a place for them.
  private func takeTemperatures(
    _ parts: inout [Substring],
    after groups: [TAF.Group]
  ) throws(Error) -> [TAF.Temperature] {
    guard let rule = form.temperatures, groups.count == 1 || rule.followsAnyForecast
    else { return [] }

    var temperatures = [TAF.Temperature]()
    while let next = parts.first, try rule.pattern.matches(next) {
      let temperature = try TAFTemperatureParser.shared.parse(
        String(next),
        issuedAt: issuedAt
      )
      let ofSameType = temperatures.count { $0.type == temperature.type }
      guard ofSameType < rule.maxOfEachType ?? .max else { break }

      parts.removeFirst()
      temperatures.append(temperature)
    }
    return temperatures
  }

  /// Removes the text that `group` can have after its elements. Anything can follow an
  /// altimeter setting. Otherwise it can only be what obscures the sky from the
  /// ground up, as in `BLSN FEW000`, or in a group that never has an altimeter
  /// setting, a remark with a defined form, as in `WND 180V250`.
  private func takeText(
    _ parts: inout [Substring],
    after group: TAF.Group
  ) throws(Error) -> [Substring] {
    guard let military = form.military else { return [] }
    if group.altimeter != nil { return try takeFreeText(&parts, military) }

    var rest = parts
    while try takeRemark(&rest, in: group.period.kind, military) {}
    let text = parts.dropLast(rest.count)
    parts = rest
    return Array(text)
  }

  /// Removes a remark that a group without an altimeter setting can have, and returns
  /// whether there was one.
  private func takeRemark(
    _ parts: inout [Substring],
    in kind: ForecastKind,
    _ military: TAFForm.MilitaryRule
  ) throws(Error) -> Bool {
    if !military.altimeterKinds.contains(kind),
      try military.definedRemark.take(&parts) != nil
    {
      return true
    }

    var rest = parts
    guard try !form.sky.weather.take(&rest).isEmpty,
      try military.surfaceObscuration.take(&rest) != nil
    else { return false }
    parts = rest
    return true
  }

  /// Removes the text that can follow temperatures in a military forecast.
  private func takeText(
    _ parts: inout [Substring],
    following temperatures: [TAF.Temperature]
  ) throws(Error) -> [Substring] {
    guard let military = form.military, !temperatures.isEmpty else { return [] }
    return try takeFreeText(&parts, military)
  }

  /// Removes the text up to the next change group or temperature.
  private func takeFreeText(
    _ parts: inout [Substring],
    _ military: TAFForm.MilitaryRule
  ) throws(Error) -> [Substring] {
    var text = [Substring]()
    while let word = parts.first, try !Self.startsWithChange(parts) {
      if try form.temperatures?.pattern.matches(word) == true { break }
      guard try !Self.malformedTemperature.matches(word) else {
        throw .invalidForecastTemperature(String(word))
      }
      guard try military.allowsInText(word) else { throw try misplaced(word) }
      text.append(parts.removeFirst())
    }
    return text
  }

  private func add(
    _ text: [Substring],
    to group: inout TAF.Group,
    writtenAt date: DateComponents
  ) {
    guard !text.isEmpty else { return }

    let remarks = text.joined(separator: " ")
    group.text?.append(" \(remarks)")
    group.remarks = RemarksParser.parse(remarks, date: date)
    group.remarksString = remarks
  }

  /// The forecast groups of a TAF, and what is written among and after them.
  struct Forecast {
    /// The form it is written in, or `nil` if there is no forecast.
    var form: TAFForm?

    var groups = [TAF.Group]()
    var temperatures = [TAF.Temperature]()

    /// The text that ends the TAF, and is about all of it.
    var closingText: String?

    /// The first required group that a forecast group does not have.
    var absentGroup: Error.RequiredGroup?
  }
}
