public import Foundation
public import SwiftMETAR

extension ReportStandard {

  /// Formatter for `ReportStandard`
  public struct FormatStyle: Foundation.FormatStyle, Sendable {
    public func format(_ value: ReportStandard) -> String {
      switch value {
        case .faa: String(localized: "FAA", comment: "report standard")
        case .icao: String(localized: "ICAO", comment: "report standard")
        case .canada: String(localized: "Canadian", comment: "report standard")
      }
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == ReportStandard.FormatStyle {
  public static var standard: Self { .init() }
}
// swiftlint:enable missing_docs
