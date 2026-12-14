public import Foundation

extension METAR {

  /**
   A trend forecast appended to a METAR, predicting how the weather will change
   over the next two hours.
   */
  public enum Trend: Equatable, Sendable {

    /// No significant change is expected (`NOSIG`).
    case noSignificantChange

    /// Conditions are expected to change permanently to the given forecast
    /// (`BECMG`).
    case becoming(Forecast)

    /// Conditions are expected to change temporarily to the given forecast
    /// (`TEMPO`).
    case temporary(Forecast)

    /// The conditions forecast by a change group.
    public struct Forecast: Equatable, Sendable {

      /// The time the change begins (`FMhhmm`).
      public let from: DateComponents?

      /// The time the change ends (`TLhhmm`).
      public let until: DateComponents?

      /// The time the change occurs (`AThhmm`).
      public let at: DateComponents?

      /// The forecast winds.
      public let wind: Wind?

      /// The forecast visibility.
      public let visibility: Visibility?

      /// The forecast weather phenomena. An empty array means no significant
      /// weather (`NSW`); `nil` means the group does not mention weather.
      public let weather: [Weather]?

      /// The forecast cloud layers, or other sky conditions.
      public let conditions: [Condition]

      /// The forecast color state.
      public let colorState: ColorState?
    }
  }
}
