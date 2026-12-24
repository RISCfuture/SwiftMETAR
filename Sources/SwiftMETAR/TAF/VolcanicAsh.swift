public import Foundation

/// A forecasted layer of volcanic ash in a military TAF. Ash at the surface is also
/// forecasted as weather, with ``Weather/Phenomenon/volcanicAsh``.
public struct VolcanicAsh: Equatable, Sendable {
  private static let regex = LockedRegex(#/VA(?<base>[0-9]{3})(?<top>[0-9]{3})/#)

  /// The base of the ash layer, in feet AGL.
  public var base: UInt

  /// The top of the ash layer, in feet AGL.
  public var top: UInt

  /// The base as a `Measurement`, which can be converted to other units.
  public var baseMeasurement: Measurement<UnitLength> {
    .init(value: Double(base), unit: .feet)
  }

  /// The top as a `Measurement`, which can be converted to other units.
  public var topMeasurement: Measurement<UnitLength> {
    .init(value: Double(top), unit: .feet)
  }
}

extension VolcanicAsh: CodedRepresentable {

  /// The coded representation of this ash layer, e.g. `"VA100200"`: the ``base`` and
  /// ``top`` in hundreds of feet, as three digits each.
  public var codedString: String {
    unsafe String(format: "VA%03d%03d", base / 100, top / 100)
  }

  /**
   Parses a coded volcanic ash group.

   - Parameter coded: The coded string, e.g. `"VA100200"`.
   - Throws: ``Error/invalidWeather(_:)`` if `coded` is not a valid volcanic ash
             group.
   */
  public init(coded: String) throws(Error) {
    guard let match = try Self.regex.wholeMatch(in: coded),
      let base = UInt(match.base), let top = UInt(match.top)
    else { throw Error.invalidWeather(coded) }
    self.init(base: base * 100, top: top * 100)
  }
}
