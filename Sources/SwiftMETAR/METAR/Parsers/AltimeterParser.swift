import Foundation
import RegexBuilder

final class AltimeterParser: WarmableParser, @unchecked Sendable {
  static let shared = AltimeterParser()

  private static let unitRef = Reference<Substring>()
  private static let valueRef = Reference<UInt16>()

  private static let METARAltRx = LockedRegex(
    Regex {
      Anchor.startOfSubject
      Capture(as: unitRef) { CharacterClass.anyOf("AQ") }
      Capture(as: valueRef) {
        Repeat(.ASCIIDigit, count: 4)
      } transform: {
        .init($0)!
      }
      Anchor.endOfSubject
    }
  )

  func parseMETAR(_ parts: inout [String.SubSequence]) throws(Error) -> Altimeter? {
    guard !parts.isEmpty else { return nil }

    let altStr = String(parts[0])
    guard let match = try Self.METARAltRx.wholeMatch(in: altStr) else { return nil }
    parts.removeFirst()

    let value = match[Self.valueRef]

    switch match[Self.unitRef] {
      case "A": return .inHg(value)
      case "Q": return .hPa(value)
      default: throw Error.invalidAltimeter(String(altStr))
    }
  }
}
