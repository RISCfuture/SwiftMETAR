import Foundation

/// The weather groups a standard allows.
struct WeatherGrammar: Sendable {
  private static let parser = WeatherParser.shared

  /// Phenomena that can be combined with each other in a group.
  var precipitation: Set<Weather.Phenomenon>

  /// Phenomena that are reported on their own, without a descriptor.
  var solitary: Set<Weather.Phenomenon>

  /// The most types of precipitation one group can combine.
  var maxPrecipitationTypes = 3

  /// What each descriptor can qualify.
  var descriptors: [Weather.Descriptor: DescriptorRule]

  /// Precipitation whose presence allows a light or heavy intensity.
  var graded: Set<Weather.Phenomenon>

  /// Phenomena other than precipitation that can be reported as heavy.
  var heavySolitary: Set<Weather.Phenomenon>

  /// Codes allowed after `VC`.
  var vicinity: Set<String>

  /// The most weather groups in a report, or `nil` if there is no limit.
  var maxGroups: Int?

  /// Whether `//` reports that the weather could not be observed.
  var allowsNotObserved = false

  /// Whether this grammar allows the given text as a weather group.
  func matches(_ group: Substring) throws(Error) -> Bool {
    try Self.parser.parseGroup(group).map(admits) ?? false
  }

  func admits(_ weather: Weather) -> Bool {
    switch weather.intensity {
      case .vicinity: vicinity.contains(String(weather.codedString.dropFirst(2)))
      case .light: admitsPhenomena(of: weather) && isGraded(weather)
      case .moderate: admitsPhenomena(of: weather)
      case .heavy:
        admitsPhenomena(of: weather) && (isGraded(weather) || isHeavySolitary(weather))
    }
  }

  /// Removes the weather groups at the front of `parts`, stopping at the first one
  /// this grammar does not allow.
  func take(_ parts: inout [Substring]) throws(Error) -> [Weather] {
    var weather = [Weather]()
    while weather.count < maxGroups ?? .max,
      let token = parts.first,
      let group = try Self.parser.parseGroup(token),
      admits(group)
    {
      parts.removeFirst()
      weather.append(group)
    }
    return weather
  }

  private func isGraded(_ weather: Weather) -> Bool {
    !graded.isDisjoint(with: weather.phenomena)
      && descriptors[weather.descriptor]?.ungraded.isSuperset(of: weather.phenomena) != true
  }

  private func isHeavySolitary(_ weather: Weather) -> Bool {
    weather.descriptor == nil && !heavySolitary.isDisjoint(with: weather.phenomena)
  }

  private func admitsPhenomena(of weather: Weather) -> Bool {
    if weather.descriptor == nil, weather.phenomena.count == 1,
      solitary.contains(weather.phenomena[0])
    {
      return true
    }
    guard let descriptor = weather.descriptor else { return isPrecipitation(weather.phenomena) }
    guard let rule = descriptors[descriptor], let first = weather.phenomena.first else {
      return false
    }

    if weather.phenomena.count == 1, rule.ungraded.union(rule.alone).contains(first) {
      return true
    }
    return isPrecipitation(weather.phenomena) && rule.precipitation.contains(first)
  }

  private func isPrecipitation(_ phenomena: [Weather.Phenomenon]) -> Bool {
    (1...maxPrecipitationTypes).contains(phenomena.count)
      && Set(phenomena).count == phenomena.count
      && precipitation.isSuperset(of: phenomena)
  }

  /// What a descriptor can qualify.
  struct DescriptorRule: Sendable {

    /// Phenomena it qualifies on their own, and without an intensity.
    var ungraded: Set<Weather.Phenomenon> = []

    /// Precipitation it qualifies on its own.
    var alone: Set<Weather.Phenomenon> = []

    /// Precipitation it qualifies. Other types can follow these, as in `-FZRASN`
    /// (NWSI 10-813 B2.6.1, and PANS-MET 2.2.4.2.9 c for ICAO reports, which puts all
    /// types in one group).
    var precipitation: Set<Weather.Phenomenon> = []
  }
}

extension [Weather.Descriptor: WeatherGrammar.DescriptorRule] {
  fileprivate subscript(_ descriptor: Weather.Descriptor?) -> WeatherGrammar.DescriptorRule? {
    descriptor.flatMap { self[$0] }
  }
}
