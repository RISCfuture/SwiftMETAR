public import Foundation
public import SwiftMETAR

extension METAR.RunwayWindshear {

  /// Formatter for `METAR.RunwayWindshear`
  public struct FormatStyle: Foundation.FormatStyle, Sendable {
    public func format(_ value: METAR.RunwayWindshear) -> String {
      switch value {
        case .allRunways:
          String(localized: "all runways", comment: "runway windshear")
        case .runway(let runwayID):
          String(localized: "runway \(runwayID)", comment: "runway windshear")
      }
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == METAR.RunwayWindshear.FormatStyle {
  public static var runwayWindshear: Self { .init() }
}
// swiftlint:enable missing_docs
