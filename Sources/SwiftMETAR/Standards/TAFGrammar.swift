import Foundation

/// The rules for terminal aerodrome forecasts.
struct TAFGrammar: Sendable {
  let stationID: GroupPattern

  /// Whether `COR` can mark a correction.
  let allowsCorrection: Bool

  /// Whether `CNL` can replace the forecast.
  let allowsCancellation: Bool

  /// The ways to write the forecast groups. A TAF uses the same one throughout.
  let forms: [TAFForm]

  /// Whether remarks can follow `RMK`.
  let allowsRemarks: Bool

  /// The forms to parse `forecast` with, starting with the one whose visibility
  /// it uses.
  func forms(for forecast: some Sequence<Substring>) throws(Error) -> [TAFForm] {
    for (index, form) in forms.enumerated() {
      for group in forecast where try form.sky.visibility.matches(group) {
        var others = forms
        others.remove(at: index)
        return [form] + others
      }
    }
    return forms
  }
}

/// The rules for the forecast groups of a TAF. A group that is `nil` or not allowed
/// has no place in the form.
struct TAFForm: Sendable {
  /// The groups that must have a wind and visibility, because they do not change an
  /// earlier forecast: WMO-No. 306 51.1.4, NWSI 10-813 B2.4 and B2.5, AFMAN 15-124
  /// 1.3.3.3, and MANAIR 2.6.16.1. WMO-No. 306 51.1.5 lets clouds be left out.
  static let selfContained: Set<ForecastKind> = [.initial, .from]

  let wind: GroupPattern

  /// Visibility, weather, and clouds in any forecast group. ``sky(in:)`` has the
  /// rules for a particular one.
  let sky: ForecastSkyGrammar

  /// The groups in which `NSW` can replace weather.
  let noSignificantWeather: Set<ForecastKind>

  /// The groups that can have weather in the vicinity.
  let vicinityWeather: Set<ForecastKind>

  let windshear: WindshearRule?
  let military: MilitaryRule?

  /// The change groups that can follow the initial forecast.
  let changes: Set<ForecastKind>

  let probabilities: Set<TAF.Group.Period.Probability>

  /// The most `PROB` groups that can follow the initial forecast, or any `FM` group, or
  /// `nil` if there is no limit.
  let maxProbabilitiesPerPart: Int?
  let temperatures: TemperatureRule?

  /// The note on amendments that can end the forecast.
  let amendmentNote: GroupPattern?

  /// Visibility, weather, and clouds in a group of the given kind.
  func sky(in kind: ForecastKind) -> ForecastSkyGrammar {
    var sky = sky
    sky.allowsNoSignificantWeather = noSignificantWeather.contains(kind)
    if !vicinityWeather.contains(kind) { sky.weather.vicinity = [] }
    return sky
  }

  /// Whether a change group can have the given period, after `earlier` groups.
  func allowsChange(_ period: TAF.Group.Period, after earlier: [TAF.Group]) -> Bool {
    guard changes.contains(period.kind) else { return false }
    guard let probability = period.probability else { return true }

    let part = earlier.reversed().prefix { $0.period.kind != .from }
    return probabilities.contains(probability)
      && part.count { $0.period.probability != nil } < maxProbabilitiesPerPart ?? .max
  }

  /// The rules for low-level wind shear.
  struct WindshearRule: Sendable {
    let pattern: GroupPattern
    let kinds: Set<ForecastKind>

    /// Whether wind shear comes directly after the wind, rather than after the
    /// clouds.
    let followsWind: Bool
  }

  /// The rules for what only military forecasts have.
  struct MilitaryRule: Sendable {
    let volcanicAsh: GroupPattern
    let icing: GroupPattern
    let turbulence: GroupPattern
    let altimeter: GroupPattern

    /// The groups that can have an altimeter setting, which free text can follow.
    let altimeterKinds: Set<ForecastKind>

    /// The amount of sky that an obscuration on the ground hides, which ends text
    /// that begins with the obscuration.
    let surfaceObscuration: GroupPattern

    /// A remark for groups that cannot have an altimeter setting, where any other
    /// text must end in a ``surfaceObscuration``.
    let definedRemark: GroupPattern

    /// What only the elements of a forecast can have the form of, so that it is not
    /// text. ``surfaceObscuration`` is an exception.
    let forecastOnly: GroupPattern

    /// Whether a word can be part of the text after a forecast's elements.
    func allowsInText(_ word: Substring) throws(Error) -> Bool {
      if try surfaceObscuration.matches(word) { return true }
      return try !forecastOnly.matches(word)
    }
  }

  /// The rules for temperature extremes.
  struct TemperatureRule: Sendable {
    let pattern: GroupPattern

    /// The most maximums, and the most minimums, or `nil` if there is no limit.
    let maxOfEachType: Int?

    /// Whether temperatures can follow any forecast group, rather than only the
    /// initial one.
    let followsAnyForecast: Bool
  }
}

/// The kinds of forecast group in a TAF.
enum ForecastKind: Hashable, CaseIterable, Sendable {

  /// The forecast that opens the TAF.
  case initial

  /// `FM`
  case from

  /// `BECMG`
  case becoming

  /// `TEMPO`
  case temporary

  /// `PROB30` or `PROB40`
  case probability

  /// `PROB30 TEMPO` or `PROB40 TEMPO`
  case temporaryProbability
}

extension Set<ForecastKind> {

  /// Every kind of forecast group.
  static let all = Set(ForecastKind.allCases)

  /// Every kind of change group.
  static let anyChange = all.subtracting([.initial])
}

extension TAF.Group.Period {

  /// The kind of forecast group this period begins.
  var kind: ForecastKind {
    switch self {
      case .range: .initial
      case .from: .from
      case .becoming: .becoming
      case .temporary(_, probability: nil): .temporary
      case .temporary: .temporaryProbability
      case .probability: .probability
    }
  }

  /// When this period begins.
  var start: DateComponents {
    switch self {
      case .from(let start): start
      case .range(let period), .temporary(let period, _), .becoming(let period),
        .probability(_, let period):
        period.start
    }
  }

  fileprivate var probability: Probability? {
    switch self {
      case .temporary(_, let probability): probability
      case .probability(let probability, _): probability
      case .range, .from, .becoming: nil
    }
  }
}
