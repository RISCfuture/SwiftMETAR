import Foundation
import RegexBuilder

final class ConditionsParser: WarmableParser, @unchecked Sendable {
  static let shared = ConditionsParser()

  private static let coverageRef = Reference<Coverage>()
  private static let heightRef = Reference<UInt?>()
  private static let ceilingTypeRef = Reference<Condition.CeilingType?>()
  private static let unobserved = "///"
  private static let layerRx = LockedRegex(
    Regex {
      Anchor.startOfSubject
      Capture(as: coverageRef) {
        Coverage.rx
      } transform: {
        .init(rawValue: String($0))!
      }
      Capture(as: heightRef) {
        ChoiceOf {
          Repeat(.ASCIIDigit, count: 3)
          unobserved
        }
      } transform: {
        UInt($0).map { $0 * 100 }
      }
      Capture(as: ceilingTypeRef) {
        Optionally(Condition.CeilingType.rx)
      } transform: {
        .init(rawValue: String($0))
      }
      Anchor.endOfSubject
    }
  )

  /// A clear sky, in the words of a Canadian automated station.
  private static let clearBelow25000Code: [Substring] = ["CLR", "BLO", "250"]
  private static let clearBelow25000 = Condition.clearBelow(25_000)

  /// Stands alone in place of cloud layers.
  private static func standaloneCondition(_ token: Substring) -> Condition? {
    switch token {
      case "SKC": .skyClear
      case "CLR": .clear
      case "NCD": .noCloudDetected
      case "NSC": .noSignificantClouds
      default: nil
    }
  }

  private static func parseLayer(_ token: Substring) throws(Error) -> Condition? {
    if let shortened = shortenedUnobservedLayer(token) { return shortened }
    guard let match = try layerRx.wholeMatch(in: token) else { return nil }

    let height = match[heightRef]
    let type = match[ceilingTypeRef]

    switch match[coverageRef] {
      case .few: return .few(height, type: type)
      case .scattered: return .scattered(height, type: type)
      case .broken: return .broken(height, type: type)
      case .overcast: return .overcast(height, type: type)
      case .unknown: return .unknownAmount(height, type: type)
      case .verticalVis:
        guard type == nil || type == .cumulonimbus else {
          throw Error.invalidConditions(String(token))
        }
        return .indefinite(height, type: type)
    }
  }

  /// A layer whose amount and height share one set of slashes rather than having
  /// their own (`//////CB`).
  private static func shortenedUnobservedLayer(_ token: Substring) -> Condition? {
    switch token {
      case "///": .unknownAmount(nil)
      case "///CB": .unknownAmount(nil, type: .cumulonimbus)
      case "///TCU": .unknownAmount(nil, type: .toweringCumulus)
      default: nil
    }
  }

  func parse(_ parts: inout [String.SubSequence]) throws(Error) -> [Condition] {
    if parts.starts(with: Self.clearBelow25000Code) {
      parts.removeFirst(Self.clearBelow25000Code.count)
      return [Self.clearBelow25000]
    }
    if let token = parts.first, let condition = Self.standaloneCondition(token) {
      parts.removeFirst()
      return [condition]
    }

    var layers = [Condition]()
    while let token = parts.first, let layer = try Self.parseLayer(token) {
      parts.removeFirst()
      layers.append(layer)
    }
    return layers
  }

  private enum Coverage: String, RegexCases {
    case few = "FEW"
    case scattered = "SCT"
    case broken = "BKN"
    case overcast = "OVC"
    case verticalVis = "VV"
    case unknown = "///"
  }
}
