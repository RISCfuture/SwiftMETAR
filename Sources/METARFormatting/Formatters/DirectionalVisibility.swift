import BuildableMacro
public import Foundation
public import SwiftMETAR

extension DirectionalVisibility {

  /// Formatter for `DirectionalVisibility`
  @Buildable
  public struct FormatStyle: Foundation.FormatStyle, Sendable {

    /// The formatter to use for the visibility.
    public var visibilityFormat = Visibility.FormatStyle()

    public func format(_ value: DirectionalVisibility) -> String {
      let visibility = visibilityFormat.format(value.visibility)
      guard let direction = value.direction else { return visibility }
      return String(
        localized: "\(visibility) to the \(describe(direction))",
        comment: "visibility in a direction"
      )
    }

    private func describe(_ direction: DirectionalVisibility.Direction) -> String {
      switch direction {
        case .north: String(localized: "north", comment: "direction")
        case .northeast: String(localized: "northeast", comment: "direction")
        case .east: String(localized: "east", comment: "direction")
        case .southeast: String(localized: "southeast", comment: "direction")
        case .south: String(localized: "south", comment: "direction")
        case .southwest: String(localized: "southwest", comment: "direction")
        case .west: String(localized: "west", comment: "direction")
        case .northwest: String(localized: "northwest", comment: "direction")
      }
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == DirectionalVisibility.FormatStyle {
  public static var directionalVisibility: Self { .init() }

  public static func directionalVisibility(
    visibilityFormat: Visibility.FormatStyle? = nil
  ) -> Self {
    visibilityFormat.map { .init(visibilityFormat: $0) } ?? .init()
  }
}
// swiftlint:enable missing_docs
