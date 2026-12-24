import Foundation
import RegexBuilder

enum WindParser {
  private static let directionRef = Reference<Substring>()
  private static let speedRef = Reference<Substring>()
  private static let gustRef = Reference<Substring?>()
  private static let unitRef = Reference<Substring>()

  private static let calm: Substring = "00000"
  private static let variable = "VRB"

  static let noAnchorRx = Regex {
    Capture(as: directionRef) {
      ChoiceOf {
        CodeFragment.direction
        "VRB"
        "///"
      }
    }
    Capture(as: speedRef) {
      ChoiceOf {
        speed
        "//"
      }
    }
    Optionally {
      "G"
      Capture(as: gustRef) {
        speed
      } transform: {
        Optional($0)
      }
    }
    Capture(as: unitRef) { #/KT|MPS/# }
  }

  private static let rx = LockedRegex(
    Regex {
      Anchor.startOfSubject
      noAnchorRx
      Anchor.endOfSubject
    }
  )

  private static let variableRx = LockedRegex(
    Regex {
      Capture { CodeFragment.direction }
      "V"
      Capture { CodeFragment.direction }
    }
  )

  /// A speed, or `P` and the highest one that can be reported in either unit.
  private static var speed: Regex<Substring> {
    Regex {
      ChoiceOf {
        #/P(?:99|49)/#
        CodeFragment.speed
      }
    }
  }

  static func parse(_ parts: inout [String.SubSequence]) throws(Error) -> Wind? {
    guard let group = parts.first, let match = try rx.wholeMatch(in: group) else { return nil }
    parts.removeFirst()

    let range = try parseDirectionRange(&parts)
    let wind = try wind(from: match, headingRange: range, originalString: String(group))
    guard case .direction(0, let speed, gust: nil) = wind, group.hasPrefix(calm) else {
      return wind
    }
    return .calm(unit: speed.unit)
  }

  static func parse<T>(match: Regex<T>.Match, originalString: String) throws(Error) -> Wind {
    try wind(from: match, headingRange: nil, originalString: originalString)
  }

  private static func wind<T>(
    from match: Regex<T>.Match,
    headingRange: (UInt16, UInt16)?,
    originalString: String
  ) throws(Error) -> Wind {
    guard let unit = Wind.Speed.Unit(rawValue: String(match[unitRef])) else {
      throw Error.invalidWinds(originalString)
    }
    let direction = direction(match[directionRef])
    let gust = try match[gustRef].flatMap { code throws(Error) in
      try speed(code, unit: unit, originalString: originalString)
    }

    guard let speed = try speed(match[speedRef], unit: unit, originalString: originalString) else {
      guard gust == nil, headingRange == nil else { throw Error.invalidWinds(originalString) }
      return .unknownSpeed(direction, unit: unit)
    }

    switch direction {
      case .variable:
        return .variable(speed: speed, headingRange: headingRange, gust: gust)
      case .heading(let heading):
        guard let headingRange else { return .direction(heading, speed: speed, gust: gust) }
        return .directionRange(heading, headingRange: headingRange, speed: speed, gust: gust)
      case nil:
        guard headingRange == nil else { throw Error.invalidWinds(originalString) }
        return .unknownDirection(speed: speed, gust: gust)
    }
  }

  private static func direction(_ code: Substring) -> Wind.Direction? {
    code == variable ? .variable : UInt16(code).map(Wind.Direction.heading)
  }

  /// Parses a speed, or returns `nil` for one that is missing (`//`).
  private static func speed(
    _ code: Substring,
    unit: Wind.Speed.Unit,
    originalString: String
  ) throws(Error) -> Wind.Speed? {
    if code.isUnobserved { return nil }
    guard let speed = Wind.Speed(digits: code, unit: unit) else {
      throw Error.invalidWinds(originalString)
    }
    return speed
  }

  private static func parseDirectionRange(
    _ parts: inout [String.SubSequence]
  ) throws(Error) -> (UInt16, UInt16)? {
    guard let group = parts.first,
      let match = try variableRx.wholeMatch(in: group),
      let from = UInt16(match.output.1),
      let to = UInt16(match.output.2)
    else { return nil }

    parts.removeFirst()
    return (from, to)
  }
}
