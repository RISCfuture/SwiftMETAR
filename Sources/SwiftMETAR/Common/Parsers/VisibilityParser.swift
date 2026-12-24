import Foundation
import NumberKit

final class VisibilityParser: WarmableParser, Sendable {
  static let shared = VisibilityParser()

  private static let lessThan: Substring = "M"
  private static let greaterThan: Substring = "P"
  private static let feet: Substring = "FT"

  /// Visibilities that stand for any greater distance.
  private static let unlimited = ["10SM": Visibility.Value.statuteMiles(10), "9999": .meters(9999)]

  private static let notRecordedCode = "////"

  private static let statuteMilesRx = LockedRegex(
    #/(?<bound>M(?=[0-9]\/)|P(?=6SM))?(?:(?<whole>[0-9]{1,3})|(?:(?<wholePart>[1-9][0-9]?) )?(?<numerator>[13579])\/(?<denominator>2|4|8|16))SM/#
  )

  private static let metersOrFeetRx = LockedRegex(
    #/(?<bound>[MP](?!9999$))?(?<distance>[0-9]{4})(?<unit>FT)?/#
  )

  /// Runway visual ranges in feet are the only visibilities that can vary.
  private static let rangeRx = LockedRegex(
    #/(?<low>[MP]?[0-9]{4})(?:FT)?V(?<high>[MP]?[0-9]{4}FT)/#
  )

  func parse(_ parts: inout [String.SubSequence]) throws(Error) -> Visibility? {
    if parts.count >= 2, let visibility = try parse("\(parts[0]) \(parts[1])") {
      parts.removeFirst(2)
      return visibility
    }
    if let part = parts.first, let visibility = try parse(String(part)) {
      parts.removeFirst()
      return visibility
    }
    return nil
  }

  private func parse(_ code: String) throws(Error) -> Visibility? {
    if code == Self.notRecordedCode { return .notRecorded }
    if let distance = Self.unlimited[code] { return .greaterThan(distance) }

    if let match = try Self.metersOrFeetRx.wholeMatch(in: code),
      let distance = UInt16(match.distance)
    {
      return bounded(match.unit == Self.feet ? .feet(distance) : .meters(distance), by: match.bound)
    }
    if let match = try Self.statuteMilesRx.wholeMatch(in: code),
      let distance = statuteMiles(match.output)
    {
      return bounded(.statuteMiles(distance), by: match.bound)
    }
    if let match = try Self.rangeRx.wholeMatch(in: code),
      let low = try parse("\(match.low)FT"), let high = try parse(String(match.high))
    {
      return .variable(low, high)
    }
    return nil
  }

  /// The distance in a match, or `nil` if its fraction is not less than one.
  private func statuteMiles(
    _ match: (
      Substring, bound: Substring?, whole: Substring?, wholePart: Substring?,
      numerator: Substring?, denominator: Substring?
    )
  ) -> Ratio? {
    let whole = (match.whole ?? match.wholePart).flatMap { Int($0) } ?? 0
    guard let numerator = match.numerator.flatMap({ Int($0) }),
      let denominator = match.denominator.flatMap({ Int($0) })
    else { return Ratio(whole) }
    guard numerator < denominator else { return nil }
    return Ratio(whole, numerator: numerator, denominator: denominator)
  }

  private func bounded(_ distance: Visibility.Value, by bound: Substring?) -> Visibility {
    switch bound {
      case Self.lessThan: .lessThan(distance)
      case Self.greaterThan: .greaterThan(distance)
      default: .equal(distance)
    }
  }
}
