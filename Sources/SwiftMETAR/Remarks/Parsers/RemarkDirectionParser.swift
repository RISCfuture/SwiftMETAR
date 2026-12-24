import Foundation
import RegexBuilder

class RemarkDirectionParser {
  private static let directionFromString: [String: Remark.Direction] = [
    "N": .north,
    "NE": .northeast,
    "E": .east,
    "SE": .southeast,
    "S": .south,
    "SW": .southwest,
    "W": .west,
    "NW": .northwest,
    "ALQS": .all,
    "ALQDS": .all
  ]

  /// Longest first, so that a longer abbreviation is never shadowed by a shorter one it
  /// starts with (`NE` by `N`, `ALQDS` by `ALQS`). `Dictionary.keys` has no guaranteed
  /// order, so the alternatives are sorted into a deterministic one.
  private static let directionAlternatives = directionFromString.keys.sorted {
    ($1.count, $0) < ($0.count, $1)
  }

  private let directionRef = Reference<Remark.Direction?>()
  lazy var rx = Regex {
    Capture(as: directionRef) {
      regexAlternation(of: RemarkDirectionParser.directionAlternatives)
    } transform: {
      RemarkDirectionParser.directionFromString[String($0)]
    }
  }

  func parse<T>(_ match: Regex<T>.Match) -> Remark.Direction? {
    return match[directionRef]
  }

  func parse(_ string: String) -> Remark.Direction? {
    return Self.directionFromString[string]
  }
}

/// Parses one or more directions, or ranges of them: `N`, `E-SE AND W`, `S/SW`, `E+NW`,
/// `SE THRU NW`.
class RemarkDirectionsParser {

  /// Clockwise, the way that ranges are given.
  private static let order: [Remark.Direction] = [
    .north, .northeast, .east, .southeast, .south, .southwest, .west, .northwest
  ]

  private static let through = " THRU "
  private static let rangeSeparator: Character = "-"
  private static let and: Substring = "AND"
  private static let listSeparators: Set<Character> = [" ", "/", "+"]

  private let directionParser = RemarkDirectionParser()
  private let directionsRef = Reference<Substring?>()
  lazy var rx = Regex {
    Capture(as: directionsRef) {
      directionParser.rx
      ZeroOrMore {
        ChoiceOf {
          " THRU "
          " AND "
          CharacterClass.anyOf("-/+ ")
        }
        directionParser.rx
      }
    } transform: {
      $0
    }
  }

  func parse<T>(_ match: Regex<T>.Match) -> Set<Remark.Direction>? {
    match[directionsRef].map(directions(inList:))
  }

  private func directions(inList list: Substring) -> Set<Remark.Direction> {
    list.replacing(Self.through, with: String(Self.rangeSeparator))
      .split(whereSeparator: Self.listSeparators.contains)
      .filter { $0 != Self.and }
      .reduce(into: []) { $0.formUnion(directions(inRange: $1)) }
  }

  /// The directions that a range such as `E-S` spans, or the only one if it is not a range.
  private func directions(inRange range: Substring) -> Set<Remark.Direction> {
    let bounds = range.split(separator: Self.rangeSeparator)
      .compactMap { directionParser.parse(String($0)) }
    return zip(bounds, bounds.dropFirst()).reduce(into: Set(bounds)) {
      $0.formUnion(directionRange(from: $1.0, to: $1.1))
    }
  }

  private func directionRange(
    from first: Remark.Direction,
    to last: Remark.Direction
  ) -> Set<Remark.Direction> {
    guard let start = Self.order.firstIndex(of: first), let end = Self.order.firstIndex(of: last)
    else { return [first, last] }

    let count = Self.order.count
    return Set((0...(end - start + count) % count).map { Self.order[(start + $0) % count] })
  }
}
