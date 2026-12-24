import BuildableMacro
public import Foundation
public import SwiftMETAR

extension VolcanicAsh {

  /// Formatter for `VolcanicAsh`
  @Buildable
  public struct FormatStyle: Foundation.FormatStyle, Sendable {

    /// The format to use for layer heights.
    public var heightFormat = Measurement<UnitLength>.FormatStyle(
      width: .abbreviated,
      usage: .asProvided,
      numberFormatStyle: .number.precision(.fractionLength(0))
    )

    public func format(_ value: VolcanicAsh) -> String {
      String(
        localized:
          "volcanic ash from \(value.baseMeasurement, format: heightFormat) to \(value.topMeasurement, format: heightFormat)",
        comment: "volcanic ash layer (base, top)"
      )
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == VolcanicAsh.FormatStyle {
  public static var volcanicAsh: Self { .init() }

  public static func volcanicAsh(
    heightFormat: Measurement<UnitLength>.FormatStyle? = nil
  ) -> Self {
    heightFormat.map { .init(heightFormat: $0) } ?? .init()
  }
}
// swiftlint:enable missing_docs
