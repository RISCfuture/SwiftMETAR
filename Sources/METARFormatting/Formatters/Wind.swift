import BuildableMacro
public import Foundation
public import SwiftMETAR

extension Wind {

  /// Formatter for `Wind`
  @Buildable
  public struct FormatStyle: Foundation.FormatStyle, Sendable {

    /// The formatter to use for wind directions (angular degrees).
    public var directionFormat = Measurement<UnitAngle>.FormatStyle(
      width: .abbreviated,
      usage: .asProvided,
      numberFormatStyle: .number.precision(.fractionLength(0))
    )

    /// The formatter to use for wind speeds (usually knots).
    public var speedFormat = Measurement<UnitSpeed>.FormatStyle(
      width: .narrow,
      usage: .asProvided,
      numberFormatStyle: .number.precision(.fractionLength(0))
    )

    public func format(_ value: Wind) -> String {
      switch value {
        case .calm:
          String(localized: "calm", comment: "winds")
        case let .variable(speed, nil, gust): formatVariable(speed: speed, gust: gust)
        case let .variable(speed, range?, gust):
          formatVariable(range: range, speed: speed, gust: gust)
        case let .direction(heading, speed, gust):
          format(heading: heading, speed: speed, gust: gust)
        case let .directionRange(heading, range, speed, gust):
          format(heading: heading, range: range, speed: speed, gust: gust)
        case let .unknownDirection(speed, gust):
          formatUnknownDirection(speed: speed, gust: gust)
        case .unknownSpeed(let direction, _): formatUnknownSpeed(direction: direction)
      }
    }

    private func formatVariable(speed: Wind.Speed, gust: Wind.Speed?) -> String {
      guard let gust else {
        return String(
          localized: "variable at \(describe(speed))",
          comment: "winds (variable at speed)"
        )
      }
      return String(
        localized: "variable at \(describe(speed)) gusting \(describe(gust))",
        comment: "winds (variable at speed gusting)"
      )
    }

    private func formatVariable(
      range: (UInt16, UInt16),
      speed: Wind.Speed,
      gust: Wind.Speed?
    ) -> String {
      guard let gust else {
        return String(
          localized: "\(describe(range.0))–\(describe(range.1)) at \(describe(speed))",
          comment: "winds (heading–heading at speed)"
        )
      }
      return String(
        localized:
          "\(describe(range.0))–\(describe(range.1)) at \(describe(speed)) gusting \(describe(gust))",
        comment: "winds (heading–heading at speed gusting)"
      )
    }

    private func format(heading: UInt16, speed: Wind.Speed, gust: Wind.Speed?) -> String {
      guard let gust else {
        return String(
          localized: "\(describe(heading)) at \(describe(speed))",
          comment: "winds (heading at speed)"
        )
      }
      return String(
        localized: "\(describe(heading)) at \(describe(speed)) gusting \(describe(gust))",
        comment: "winds (heading at speed gusting)"
      )
    }

    private func format(
      heading: UInt16,
      range: (UInt16, UInt16),
      speed: Wind.Speed,
      gust: Wind.Speed?
    ) -> String {
      guard let gust else {
        return String(
          localized:
            "\(describe(heading)) at \(describe(speed)) (\(describe(range.0))–\(describe(range.1)))",
          comment: "winds (heading at speed, variable heading–heading)"
        )
      }
      return String(
        localized:
          "\(describe(heading)) at \(describe(speed)) gusting \(describe(gust)) (\(describe(range.0))–\(describe(range.1)))",
        comment: "winds (heading at speed gusting, variable heading–heading)"
      )
    }

    private func formatUnknownDirection(speed: Wind.Speed, gust: Wind.Speed?) -> String {
      guard let gust else {
        return String(
          localized: "unknown direction at \(describe(speed))",
          comment: "winds (unknown direction at speed)"
        )
      }
      return String(
        localized: "unknown direction at \(describe(speed)) gusting \(describe(gust))",
        comment: "winds (unknown direction at speed gusting)"
      )
    }

    private func formatUnknownSpeed(direction: Wind.Direction?) -> String {
      switch direction {
        case .variable:
          String(localized: "variable at unknown speed", comment: "winds")
        case .heading(let heading):
          String(
            localized: "\(describe(heading)) at unknown speed",
            comment: "winds (heading at unknown speed)"
          )
        case nil:
          String(localized: "not observed", comment: "winds")
      }
    }

    private func describe(_ heading: UInt16) -> String {
      directionFormat.format(.init(value: Double(heading), unit: .degrees))
    }

    private func describe(_ speed: Wind.Speed) -> String {
      let measurement = speedFormat.format(speed.measurement)
      guard speed.isLowerBound else { return measurement }
      return String(
        localized: "more than \(measurement)",
        comment: "wind speed above the reportable maximum"
      )
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == Wind.FormatStyle {
  public static var wind: Self { .init() }

  public static func wind(
    directionFormat: Measurement<UnitAngle>.FormatStyle? = nil,
    speedFormat: Measurement<UnitSpeed>.FormatStyle? = nil
  ) -> Self {
    zipOptionals(directionFormat, speedFormat).map { .init(directionFormat: $0, speedFormat: $1) }
      ?? directionFormat.map { .init(directionFormat: $0) } ?? speedFormat.map {
        .init(speedFormat: $0)
      } ?? .init()
  }
}
// swiftlint:enable missing_docs
