import Foundation

/// The sky condition groups a standard allows.
struct SkyGrammar: Sendable {

  /// Codes that stand in place of cloud layers.
  let absence: GroupPattern

  let layer: GroupPattern

  /// The most cloud layers in a report, or `nil` if there is no limit.
  let maxLayers: Int?

  let verticalVisibility: GroupPattern

  /// Whether a vertical visibility can follow cloud layers rather than only
  /// replace them.
  let allowsLayersWithVerticalVisibility: Bool

  /// Whether cumulonimbus layers can be reported in addition to `maxLayers`.
  var allowsAdditionalCumulonimbus = false

  /// Removes the sky condition groups at the front of `parts`.
  func take(_ parts: inout [Substring]) throws(Error) -> [Condition] {
    if let group = try absence.take(&parts) { return [try Condition(coded: group)] }

    var groups = try takeLayers(&parts)
    if groups.isEmpty || allowsLayersWithVerticalVisibility,
      let group = try verticalVisibility.take(&parts)
    {
      groups.append(group)
    }

    var conditions = [Condition]()
    for group in groups { conditions.append(try Condition(coded: group)) }
    return conditions
  }

  private func takeLayers(_ parts: inout [Substring]) throws(Error) -> [String] {
    var layers = [String]()
    while let next = parts.first, hasRoom(for: next, after: layers),
      let group = try layer.take(&parts)
    {
      layers.append(group)
    }
    return layers
  }

  private func hasRoom(for next: Substring, after layers: [String]) -> Bool {
    guard let maxLayers else { return true }
    guard allowsAdditionalCumulonimbus else { return layers.count < maxLayers }
    return isCumulonimbus(next) || layers.count { !isCumulonimbus($0) } < maxLayers
  }

  private func isCumulonimbus(_ layer: some StringProtocol) -> Bool {
    layer.hasSuffix(Condition.CeilingType.cumulonimbus.rawValue)
  }

  /// Whether the given text is a sky condition group on its own.
  func matches(_ group: Substring) throws(Error) -> Bool {
    if try absence.matches(group) { return true }
    if try layer.matches(group) { return true }
    return try verticalVisibility.matches(group)
  }
}
