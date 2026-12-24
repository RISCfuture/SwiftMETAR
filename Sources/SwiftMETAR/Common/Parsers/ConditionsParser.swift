import Foundation
import RegexBuilder

final class ConditionsParser: WarmableParser, @unchecked Sendable {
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
          Repeat(.digit, count: 3)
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
    // Some stations shorten `//////CB` to `///CB`.
    if let type = shortenedConvectiveType(token) {
      return .unknownAmount(nil, type: type)
    }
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
        guard type == nil else { throw Error.invalidConditions(String(token)) }
        return .indefinite(height)
    }
  }

  private static func shortenedConvectiveType(_ token: Substring) -> Condition.CeilingType? {
    switch token {
      case "///CB": .cumulonimbus
      case "///TCU": .toweringCumulus
      default: nil
    }
  }

  func parse(_ parts: inout [String.SubSequence]) throws(Error) -> [Condition] {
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
