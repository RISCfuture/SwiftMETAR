public import Foundation
public import SwiftMETAR

extension METAR.ColorState {

  /// Formatter for `METAR.ColorState`
  public struct FormatStyle: Foundation.FormatStyle, Sendable {
    public func format(_ value: METAR.ColorState) -> String {
      let color = name(of: value.color)
      guard value.isBlack else { return color }
      return String(
        localized: "\(color) (runway unusable)",
        comment: "military color state (color), black prefix"
      )
    }

    private func name(of color: METAR.ColorState.Color) -> String {
      switch color {
        case .blue: String(localized: "blue", comment: "military color state color")
        case .white: String(localized: "white", comment: "military color state color")
        case .green: String(localized: "green", comment: "military color state color")
        case .yellow1: String(localized: "yellow 1", comment: "military color state color")
        case .yellow2: String(localized: "yellow 2", comment: "military color state color")
        case .yellow: String(localized: "yellow", comment: "military color state color")
        case .amber: String(localized: "amber", comment: "military color state color")
        case .red: String(localized: "red", comment: "military color state color")
      }
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == METAR.ColorState.FormatStyle {
  public static var colorState: Self { .init() }
}
// swiftlint:enable missing_docs
