import Foundation
import RegexBuilder

enum WindParser {
  static let directionRef = Reference<DirectionString>()
  static let direction1Ref = Reference<UInt16?>()
  static let direction2Ref = Reference<UInt16?>()
  static let speedRef = Reference<UInt16>()
  static let gustRef = Reference<UInt16?>()
  static let unitRef = Reference<Substring>()

  static let noAnchorRx = Regex {
    Capture(as: directionRef) {
      ChoiceOf {
        Repeat(.digit, count: 3)
        "VRB"
      }
    } transform: { value in
      switch value {
        case "VRB": return .variable
        default: return .heading(UInt16(value)!)
      }
    }
    Capture(as: speedRef) {
      Repeat(.digit, 2...3)
    } transform: {
      .init($0)!
    }
    Optionally {
      "G"
      Capture(as: gustRef) {
        Repeat(.digit, 2...3)
      } transform: {
        .init($0)
      }
    }
    Capture(as: unitRef) {
      ChoiceOf {
        "KTS"
        "KT"
        "MPS"
        "KPH"
      }
    }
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
      Anchor.startOfSubject
      Capture(as: direction1Ref) {
        Repeat(.digit, count: 3)
      } transform: {
        .init($0)
      }
      "V"
      Capture(as: direction2Ref) {
        Repeat(.digit, count: 3)
      } transform: {
        .init($0)
      }
      Anchor.endOfSubject
    }
  )

  static func parse(_ parts: inout [String.SubSequence]) throws(Error) -> Wind? {
    guard !parts.isEmpty else { return nil }
    let dirAndSpeed = String(parts[0])

    if dirAndSpeed == "00000KT" {
      parts.removeFirst()
      return .calm
    }

    guard let match = try rx.wholeMatch(in: dirAndSpeed) else { return nil }
    parts.removeFirst()

    let range = try parseDirectionRange(&parts)
    return try wind(from: match, headingRange: range, originalString: dirAndSpeed)
  }

  static func parse<T>(match: Regex<T>.Match, originalString: String) throws(Error) -> Wind {
    try wind(from: match, headingRange: nil, originalString: originalString)
  }

  private static func wind<T>(
    from match: Regex<T>.Match,
    headingRange: (UInt16, UInt16)?,
    originalString: String
  ) throws(Error) -> Wind {
    let unit = match[unitRef]
    let speed = try speed(match[speedRef], unit: unit, originalString: originalString)
    var gust: Wind.Speed?
    if let gustValue = match[gustRef] {
      gust = try self.speed(gustValue, unit: unit, originalString: originalString)
    }

    switch match[directionRef] {
      case .variable:
        return .variable(speed: speed, headingRange: headingRange, gust: gust)
      case .heading(let heading):
        guard let headingRange else { return .direction(heading, speed: speed, gust: gust) }
        return .directionRange(heading, headingRange: headingRange, speed: speed, gust: gust)
    }
  }

  private static func speed(
    _ value: UInt16,
    unit: Substring,
    originalString: String
  ) throws(Error) -> Wind.Speed {
    switch unit {
      case "KT", "KTS": .knots(value)
      case "KPH": .kph(value)
      case "MPS": .mps(value)
      default: throw Error.invalidWinds(originalString)
    }
  }

  private static func parseDirectionRange(
    _ parts: inout [String.SubSequence]
  ) throws(Error) -> (UInt16, UInt16)? {
    guard let rangeStr = parts.first,
      let variableMatch = try variableRx.wholeMatch(in: rangeStr),
      let dir1 = variableMatch[direction1Ref],
      let dir2 = variableMatch[direction2Ref]
    else { return nil }

    parts.removeFirst()
    return (dir1, dir2)
  }

  enum DirectionString {
    case variable
    case heading(_ value: UInt16)
  }
}
