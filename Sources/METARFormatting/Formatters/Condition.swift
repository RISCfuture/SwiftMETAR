import BuildableMacro
public import Foundation
public import SwiftMETAR

extension Condition {

  /// Formatter for `Condition`
  @Buildable
  public struct FormatStyle: Foundation.FormatStyle, Sendable {

    /// The formatter to use for cloud heights.
    public var heightFormatter = Measurement<UnitLength>.FormatStyle(
      width: .abbreviated,
      usage: .asProvided,
      numberFormatStyle: .number.precision(.fractionLength(0))
    )

    public func format(_ value: Condition) -> String {
      switch value {
        case .clear:
          String(localized: "clear below 12,000 ft.", comment: "sky condition")

        case .noCloudDetected:
          String(localized: "no clouds detected", comment: "sky condition")

        case .skyClear:
          String(localized: "sky clear", comment: "sky condition")

        case .noSignificantClouds:
          String(localized: "no significant clouds", comment: "sky condition")

        case .cavok:
          String(localized: "CAVOK", comment: "sky condition")

        case .few(_, let type): layer(fewClouds(at: value.heightMeasurement), type: type)
        case .scattered(_, let type):
          layer(scatteredClouds(at: value.heightMeasurement), type: type)
        case .broken(_, let type): layer(brokenClouds(at: value.heightMeasurement), type: type)
        case .overcast(_, let type): layer(overcastClouds(at: value.heightMeasurement), type: type)
        case .unknownAmount(_, let type):
          layer(unknownAmountOfClouds(at: value.heightMeasurement), type: type)

        case .indefinite: indefiniteCeiling(value.heightMeasurement)
      }
    }

    private func layer(_ layer: String, type: Condition.CeilingType?) -> String {
      guard let type else { return layer }
      return String(
        localized: "\(layer) (\(type, format: .ceiling))",
        comment: "sky condition (cloud layer, cloud type)"
      )
    }

    private func fewClouds(at height: Measurement<UnitLength>?) -> String {
      if let height {
        String(
          localized: "few clouds at \(height, format: heightFormatter)",
          comment: "sky condition"
        )
      } else {
        String(localized: "few clouds at unknown height", comment: "sky condition")
      }
    }

    private func scatteredClouds(at height: Measurement<UnitLength>?) -> String {
      if let height {
        String(
          localized: "scattered clouds at \(height, format: heightFormatter)",
          comment: "sky condition"
        )
      } else {
        String(localized: "scattered clouds at unknown height", comment: "sky condition")
      }
    }

    private func brokenClouds(at height: Measurement<UnitLength>?) -> String {
      if let height {
        String(
          localized: "broken clouds at \(height, format: heightFormatter)",
          comment: "sky condition"
        )
      } else {
        String(localized: "broken clouds at unknown height", comment: "sky condition")
      }
    }

    private func overcastClouds(at height: Measurement<UnitLength>?) -> String {
      if let height {
        String(
          localized: "overcast clouds at \(height, format: heightFormatter)",
          comment: "sky condition"
        )
      } else {
        String(localized: "overcast clouds at unknown height", comment: "sky condition")
      }
    }

    private func unknownAmountOfClouds(at height: Measurement<UnitLength>?) -> String {
      if let height {
        String(
          localized: "clouds of unknown amount at \(height, format: heightFormatter)",
          comment: "sky condition"
        )
      } else {
        String(localized: "clouds of unknown amount at unknown height", comment: "sky condition")
      }
    }

    private func indefiniteCeiling(_ height: Measurement<UnitLength>?) -> String {
      if let height {
        String(
          localized:
            "indefinite ceiling; vertical visibility \(height, format: heightFormatter)",
          comment: "sky condition"
        )
      } else {
        String(
          localized: "indefinite ceiling; vertical visibility unknown",
          comment: "sky condition"
        )
      }
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == Condition.FormatStyle {
  public static var condition: Self { .init() }

  public static func condition(heightFormatter: Measurement<UnitLength>.FormatStyle? = nil) -> Self
  {
    heightFormatter.map { .init(heightFormatter: $0) } ?? .init()
  }
}
// swiftlint:enable missing_docs
