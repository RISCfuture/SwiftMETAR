import BuildableMacro
public import Foundation
public import SwiftMETAR

extension METAR.RunwayState {

  /// Formatter for `METAR.RunwayState`
  @Buildable
  public struct FormatStyle: Foundation.FormatStyle, Sendable {

    /// The formatter to use for deposit depths.
    public var depthFormat = Measurement<UnitLength>.FormatStyle(
      width: .abbreviated,
      usage: .asProvided,
      numberFormatStyle: .number.precision(.fractionLength(0))
    )

    public func format(_ value: METAR.RunwayState) -> String {
      let location =
        value.runwayID.map {
          String(localized: "runway \($0)", comment: "runway state location")
        } ?? String(localized: "all runways", comment: "runway state location")
      let details = details(of: value.condition)
      let description =
        details.isEmpty
        ? String(localized: "condition not observed", comment: "runway state")
        : details.formatted(.list(type: .and))
      return String(
        localized: "\(location): \(description)",
        comment: "runway state (location, details)"
      )
    }

    private func details(of condition: METAR.RunwayState.Condition) -> [String] {
      switch condition {
        case .closedBySnow:
          [String(localized: "closed due to snow", comment: "runway state")]
        case .cleared(let friction):
          [String(localized: "contaminants cleared", comment: "runway state")]
            + [friction.map(name(of:))].compactMap(\.self)
        case let .reported(deposit, extent, depth, friction):
          [
            deposit.map(name(of:)), extent.map(name(of:)), depth.map(name(of:)),
            friction.map(name(of:))
          ].compactMap(\.self)
      }
    }

    private func name(of deposit: METAR.RunwayState.Deposit) -> String {
      switch deposit {
        case .clearAndDry: String(localized: "clear and dry", comment: "runway deposit")
        case .damp: String(localized: "damp", comment: "runway deposit")
        case .wet: String(localized: "wet or water patches", comment: "runway deposit")
        case .rimeOrFrost: String(localized: "rime or frost", comment: "runway deposit")
        case .drySnow: String(localized: "dry snow", comment: "runway deposit")
        case .wetSnow: String(localized: "wet snow", comment: "runway deposit")
        case .slush: String(localized: "slush", comment: "runway deposit")
        case .ice: String(localized: "ice", comment: "runway deposit")
        case .compactedSnow:
          String(localized: "compacted or rolled snow", comment: "runway deposit")
        case .frozenRuts: String(localized: "frozen ruts or ridges", comment: "runway deposit")
      }
    }

    private func name(of extent: METAR.RunwayState.Extent) -> String {
      switch extent {
        case .upTo10Percent:
          String(localized: "covering 10% or less of the runway", comment: "runway deposit extent")
        case .from11To25Percent:
          String(localized: "covering 11–25% of the runway", comment: "runway deposit extent")
        case .from26To50Percent:
          String(localized: "covering 26–50% of the runway", comment: "runway deposit extent")
        case .from51To100Percent:
          String(localized: "covering 51–100% of the runway", comment: "runway deposit extent")
      }
    }

    private func name(of depth: METAR.RunwayState.Depth) -> String {
      switch depth {
        case .lessThanOneMillimeter:
          String(localized: "depth less than 1 mm", comment: "runway deposit depth")
        case .millimeters:
          String(
            localized: "depth \(depth.measurement!, format: depthFormat)",
            comment: "runway deposit depth"
          )
        case .fortyCentimetersOrMore:
          String(localized: "depth 40 cm or more", comment: "runway deposit depth")
        case .notOperational:
          String(
            localized: "runway not operational due to snow, slush, ice, or clearance",
            comment: "runway deposit depth"
          )
      }
    }

    private func name(of friction: METAR.RunwayState.Friction) -> String {
      switch friction {
        case .coefficient(let hundredths):
          String(
            localized:
              "friction coefficient \(Double(hundredths) / 100, format: .number.precision(.fractionLength(2)))",
            comment: "runway friction"
          )
        case .poor: String(localized: "braking action poor", comment: "runway friction")
        case .mediumPoor:
          String(localized: "braking action medium to poor", comment: "runway friction")
        case .medium: String(localized: "braking action medium", comment: "runway friction")
        case .mediumGood:
          String(localized: "braking action medium to good", comment: "runway friction")
        case .good: String(localized: "braking action good", comment: "runway friction")
        case .unreliable:
          String(
            localized: "braking action unreliable or unmeasurable",
            comment: "runway friction"
          )
      }
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == METAR.RunwayState.FormatStyle {
  public static var runwayState: Self { .init() }
}
// swiftlint:enable missing_docs
