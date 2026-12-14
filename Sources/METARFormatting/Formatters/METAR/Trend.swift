import BuildableMacro
public import Foundation
public import SwiftMETAR

extension METAR.Trend {

  /// Formatter for `METAR.Trend`
  @Buildable
  public struct FormatStyle: Foundation.FormatStyle, Sendable {

    private static let zulu = TimeZone(secondsFromGMT: 0)!
    private static let zuluTimeFormat = Date.FormatStyle(
      date: .omitted,
      time: .shortened,
      timeZone: zulu
    )

    /// The formatter to use for the times a forecast applies.
    public var timeFormat = zuluTimeFormat.timeZone()

    /// The formatter to use for forecast winds.
    public var windFormat = Wind.FormatStyle()

    /// The formatter to use for forecast visibilities.
    public var visibilityFormat = Visibility.FormatStyle()

    public func format(_ value: METAR.Trend) -> String {
      switch value {
        case .noSignificantChange:
          String(localized: "no significant change", comment: "METAR trend")
        case .becoming(let forecast):
          String(localized: "becoming: \(details(of: forecast))", comment: "METAR trend")
        case .temporary(let forecast):
          String(localized: "temporarily: \(details(of: forecast))", comment: "METAR trend")
      }
    }

    private func details(of forecast: METAR.Trend.Forecast) -> String {
      [
        forecast.from.map { String(localized: "from \(formatted($0))", comment: "trend time") },
        forecast.until.map { String(localized: "until \(formatted($0))", comment: "trend time") },
        forecast.at.map { String(localized: "at \(formatted($0))", comment: "trend time") },
        forecast.wind.map {
          String(localized: "winds \($0, format: windFormat)", comment: "trend forecast")
        },
        forecast.visibility.map {
          String(localized: "visibility \($0, format: visibilityFormat)", comment: "trend forecast")
        },
        forecast.weather.map(weatherDetails(of:)),
        forecast.conditions.isEmpty
          ? nil : forecast.conditions.formatted(.list(memberStyle: .condition, type: .and)),
        forecast.colorState.map { METAR.ColorState.FormatStyle().format($0) }
      ].compactMap(\.self).formatted(.list(type: .and))
    }

    private func weatherDetails(of weather: [Weather]) -> String {
      weather.isEmpty
        ? String(localized: "no significant weather", comment: "trend forecast")
        : weather.formatted(.list(memberStyle: .weather, type: .and))
    }

    private func formatted(_ time: DateComponents) -> String {
      time.date.map { timeFormat.format($0) } ?? ""
    }
  }
}

// swiftlint:disable missing_docs
extension FormatStyle where Self == METAR.Trend.FormatStyle {
  public static var trend: Self { .init() }
}
// swiftlint:enable missing_docs
