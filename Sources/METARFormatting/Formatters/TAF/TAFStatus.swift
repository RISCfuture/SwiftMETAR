import BuildableMacro
public import Foundation
public import SwiftMETAR

extension TAF.Status {

  /// Formatter for `TAF.Status`
  @Buildable
  public struct FormatStyle: Foundation.FormatStyle, Sendable {

    /// The formatter to use for the period of a cancelled forecast.
    public var intervalFormat = Date.IntervalFormatStyle(date: .abbreviated, time: .shortened)

    public func format(_ value: TAF.Status) -> String {
      switch value {
        case .active: String(localized: "forecast in effect", comment: "TAF status")
        case .missing: String(localized: "forecast is missing", comment: "TAF status")
        case .cancelled(let period):
          String(
            localized:
              "forecast is cancelled from \(period.dateInterval.range, format: intervalFormat)",
            comment: "TAF status (date range)"
          )
      }
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == TAF.Status.FormatStyle {
  public static var status: Self { .init() }

  public static func status(intervalFormat: Date.IntervalFormatStyle? = nil) -> Self {
    intervalFormat.map { .init(intervalFormat: $0) } ?? .init()
  }
}
// swiftlint:enable missing_docs
