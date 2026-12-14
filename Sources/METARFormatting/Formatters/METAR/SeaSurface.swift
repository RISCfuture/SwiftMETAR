import BuildableMacro
public import Foundation
public import SwiftMETAR

extension METAR.SeaSurface {

  /// Formatter for `METAR.SeaSurface`
  @Buildable
  public struct FormatStyle: Foundation.FormatStyle, Sendable {

    /// The formatter to use for the sea-surface temperature.
    public var temperatureFormat = Measurement<UnitTemperature>.FormatStyle(
      width: .abbreviated,
      usage: .asProvided,
      numberFormatStyle: .number.precision(.fractionLength(0))
    )

    /// The formatter to use for the significant wave height.
    public var heightFormat = Measurement<UnitLength>.FormatStyle(
      width: .abbreviated,
      usage: .asProvided,
      numberFormatStyle: .number.precision(.fractionLength(0...1))
    )

    public func format(_ value: METAR.SeaSurface) -> String {
      let details = [temperature(of: value), state(of: value), height(of: value)].compactMap(\.self)
      guard !details.isEmpty else {
        return String(localized: "sea surface not observed", comment: "sea surface conditions")
      }
      return details.formatted(.list(type: .and))
    }

    private func temperature(of value: METAR.SeaSurface) -> String? {
      value.temperatureMeasurement.map {
        String(
          localized: "temperature \($0, format: temperatureFormat)",
          comment: "sea surface conditions"
        )
      }
    }

    private func state(of value: METAR.SeaSurface) -> String? {
      value.stateOfSea.map {
        String(localized: "state \($0, format: .stateOfSea)", comment: "sea surface conditions")
      }
    }

    private func height(of value: METAR.SeaSurface) -> String? {
      value.significantWaveHeightMeasurement.map {
        String(
          localized:
            "significant wave height \($0.converted(to: .meters), format: heightFormat)",
          comment: "sea surface conditions"
        )
      }
    }
  }
}

extension METAR.SeaSurface.StateOfSea {

  /// Formatter for `METAR.SeaSurface.StateOfSea`
  public struct FormatStyle: Foundation.FormatStyle, Sendable {
    public func format(_ value: METAR.SeaSurface.StateOfSea) -> String {
      switch value {
        case .calmGlassy: String(localized: "calm (glassy)", comment: "state of sea")
        case .calmRippled: String(localized: "calm (rippled)", comment: "state of sea")
        case .smooth: String(localized: "smooth", comment: "state of sea")
        case .slight: String(localized: "slight", comment: "state of sea")
        case .moderate: String(localized: "moderate", comment: "state of sea")
        case .rough: String(localized: "rough", comment: "state of sea")
        case .veryRough: String(localized: "very rough", comment: "state of sea")
        case .high: String(localized: "high", comment: "state of sea")
        case .veryHigh: String(localized: "very high", comment: "state of sea")
        case .phenomenal: String(localized: "phenomenal", comment: "state of sea")
      }
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == METAR.SeaSurface.FormatStyle {
  public static var seaSurface: Self { .init() }
}

extension FormatStyle where Self == METAR.SeaSurface.StateOfSea.FormatStyle {
  public static var stateOfSea: Self { .init() }
}
// swiftlint:enable missing_docs
