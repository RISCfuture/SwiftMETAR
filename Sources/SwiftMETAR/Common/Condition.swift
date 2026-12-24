public import Foundation

/// A sky condition, either a cloud layer or the presence of a clear sky.
public enum Condition: CodedRepresentable, Equatable, Sendable {

  /// Sky clear below 12,000 feet (USA) or 25,000 feet (Canada). Typically
  /// reported by automated ceilometers.
  case clear

  /**
   Sky clear below a height that a Canadian automated station gives (`CLR BLO 250`).

   - Parameter height: The height, in feet AGL.
   */
  case clearBelow(_ height: UInt)

  /// No cloud was detected by an automated observing system (`NCD`). Reported
  /// outside the US.
  case noCloudDetected

  /// Sky clear. Typically reported by human observers.
  case skyClear

  /// No significant clouds below 5,000 feet and no TCU or CB.
  case noSignificantClouds

  /**
   Included outside US region as a replacement of
   visibility, cloud, and weather groups.

   - No clouds exist below 5,000 feet or below the highest minimum sector
   altitude, whichever is greater, and no TCU or CB are present.
   - Visibility is 10 kilometres or greater
   - No precipitation, thunderstorms, sandstorm, dust storm, shallow fog,
   or low drifting dust, sand or snow is occurring (no significant weather).
   */
  case cavok

  /**
   Cloud coverage between 1 and 2 oktas.

   - Parameter height: The cloud bases in feet AGL, or `nil` if the height
                       could not be observed (`///`).
   - Parameter type: The vertical development, if any.
   */
  case few(_ height: UInt?, type: CeilingType? = nil)

  /**
   Cloud coverage between 3 and 4 oktas.

   - Parameter height: The cloud bases in feet AGL, or `nil` if the height
                       could not be observed (`///`).
   - Parameter type: The vertical development, if any.
   */
  case scattered(_ height: UInt?, type: CeilingType? = nil)

  /**
   Cloud coverage between 5 and 7 oktas.

   - Parameter height: The cloud bases in feet AGL, or `nil` if the height
                       could not be observed (`///`).
   - Parameter type: The vertical development, if any.
   */
  case broken(_ height: UInt?, type: CeilingType? = nil)

  /**
   Cloud coverage of 8 oktas.

   - Parameter height: The cloud bases in feet AGL, or `nil` if the height
                       could not be observed (`///`).
   - Parameter type: The vertical development, if any.
   */
  case overcast(_ height: UInt?, type: CeilingType? = nil)

  /**
   A cloud layer whose amount could not be observed (`///015`, `//////CB`).

   - Parameter height: The cloud bases in feet AGL, or `nil` if the height
                       could not be observed either.
   - Parameter type: The vertical development, if any.
   */
  case unknownAmount(_ height: UInt?, type: CeilingType? = nil)

  /**
   Cloud coverage is obscured by low-visibility conditions; the height of the
   obscuration layer is reported instead.

   - Parameter ceiling: The top altitude of the obscuration layer, in feet
                        AGL, or `nil` if it could not be observed
                        (`VV///`).
   - Parameter type: Cumulonimbus clouds, if a US forecast has them in the
                     obscuration (`VV004CB`).
   */
  case indefinite(_ ceiling: UInt?, type: CeilingType? = nil)

  private static let unobserved = "///"

  /// The cloud height as a `Measurement`, which can be converted to other
  /// units. Returns `nil` for conditions without cloud heights, and for heights
  /// that could not be observed.
  public var heightMeasurement: Measurement<UnitLength>? {
    height.map { .init(value: Double($0), unit: .feet) }
  }

  private var height: UInt? {
    switch self {
      case .few(let height, _), .scattered(let height, _), .broken(let height, _),
        .overcast(let height, _), .unknownAmount(let height, _), .indefinite(let height, _):
        height
      case .clear, .clearBelow, .noCloudDetected, .skyClear, .noSignificantClouds, .cavok: nil
    }
  }

  /**
   The coded representation of this sky condition, e.g. `"CLR"`, `"FEW020"`,
   `"BKN050CB"`, or `"VV002"`. Cloud heights are emitted as hundreds of feet,
   zero-padded to three digits; any vertical development is appended as its
   coded suffix (`"CB"` or `"TCU"`). Whatever could not be observed is emitted
   as slashes, e.g. `"BKN///"`, `"OVC009///"`, or `"//////CB"`.
   */
  public var codedString: String {
    switch self {
      case .clear: return "CLR"
      case .clearBelow(let height): return "CLR BLO \(Self.heightGroup(height))"
      case .noCloudDetected: return "NCD"
      case .skyClear: return "SKC"
      case .noSignificantClouds: return "NSC"
      case .cavok: return "CAVOK"
      case let .few(height, type): return "FEW\(Self.heightGroup(height))\(Self.suffix(type))"
      case let .scattered(height, type):
        return "SCT\(Self.heightGroup(height))\(Self.suffix(type))"
      case let .broken(height, type): return "BKN\(Self.heightGroup(height))\(Self.suffix(type))"
      case let .overcast(height, type):
        return "OVC\(Self.heightGroup(height))\(Self.suffix(type))"
      case let .unknownAmount(height, type):
        return "\(Self.unobserved)\(Self.heightGroup(height))\(Self.suffix(type))"
      case let .indefinite(ceiling, type):
        return "VV\(Self.heightGroup(ceiling))\(Self.suffix(type))"
    }
  }

  /**
   Parses a coded sky-condition token into a value.

   - Parameter coded: The coded string, e.g. `"BKN050CB"` or `"CLR"`.
   - Throws: ``Error/invalidConditions(_:)`` if `coded` is not a valid
             representation of a single sky condition.
   */
  public init(coded: String) throws(Error) {
    if coded == "CAVOK" {
      self = .cavok
      return
    }

    var parts = coded.split(whereSeparator: \.isWhitespace)
    let conditions = try ConditionsParser.shared.parse(&parts)
    guard conditions.count == 1, parts.isEmpty else {
      throw Error.invalidConditions(coded)
    }
    self = conditions[0]
  }

  private static func heightGroup(_ feet: UInt?) -> String {
    guard let feet else { return unobserved }
    return unsafe String(format: "%03d", feet / 100)
  }

  private static func suffix(_ type: CeilingType?) -> String {
    type?.rawValue ?? ""
  }

  /// Types of vertical development that a cloud layer can have.
  public enum CeilingType: String, Codable, RegexCases, Sendable {

    /// Layer consists of cumulonimbus clouds.
    case cumulonimbus = "CB"

    /// Layer consists of towering cumulus clouds.
    case toweringCumulus = "TCU"

    /// The type of cloud could not be observed.
    case notObserved = "///"
  }
}
