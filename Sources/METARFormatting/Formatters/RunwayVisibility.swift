import BuildableMacro
public import Foundation
public import SwiftMETAR

extension RunwayVisibility {

  /// Formatter for `RunwayVisibility`
  @Buildable
  public struct FormatStyle: Foundation.FormatStyle, Sendable {

    /// The formatter to use for visibilities.
    public var visibilityFormat = Visibility.FormatStyle()

    public func format(_ value: RunwayVisibility) -> String {
      guard let tendency = value.tendency else {
        return String(
          localized:
            "runway \(value.runwayID) visibility \(value.visibility, format: visibilityFormat)",
          comment: "runway visibility"
        )
      }
      return String(
        localized:
          "runway \(value.runwayID) visibility \(value.visibility, format: visibilityFormat), trend \(describe(tendency))",
        comment: "runway visibility with its past tendency"
      )
    }

    private func describe(_ tendency: RunwayVisibility.Tendency) -> String {
      switch tendency {
        case .increasing: String(localized: "increasing", comment: "visibility tendency")
        case .decreasing: String(localized: "decreasing", comment: "visibility tendency")
        case .noChange: String(localized: "no change", comment: "visibility tendency")
      }
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == RunwayVisibility.FormatStyle {
  public static var visibility: Self { .init() }

  public static func visibility(visibilityFormat: Visibility.FormatStyle? = nil) -> Self {
    visibilityFormat.map { .init(visibilityFormat: $0) } ?? .init()
  }
}
// swiftlint:enable missing_docs
