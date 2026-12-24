import Foundation
import RegexBuilder

/// Parses forecast temperature extremes, e.g. `TX17/2419Z` or `TNM04/2509Z`.
final class TAFTemperatureParser: WarmableParser, @unchecked Sendable {
  static let shared = warmed(TAFTemperatureParser())

  private let typeRef = Reference<TAF.Temperature.TemperatureType>()
  private let valueRef = Reference<CodedTemperature?>()
  private let timeParser = DayHourParser()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.startOfSubject
      "T"
      Capture(as: typeRef) {
        #/[XN]/#
      } transform: {
        .init(rawValue: String($0))!
      }
      Capture(as: valueRef) {
        CodeFragment.temperature
      } transform: {
        CodedTemperature($0)
      }
      "/"
      timeParser.rx
      "Z"
      Anchor.endOfSubject
    }
  )

  func warmUp() {
    _ = try? rx.wholeMatch(in: "")
  }

  /// Parses a single temperature group.
  /// - Parameter issueDate: When the TAF was issued. The time is resolved to the month
  ///   that puts it closest to it.
  func parse(
    _ group: String,
    issuedAt issueDate: DateComponents
  ) throws(Error) -> TAF.Temperature {
    guard let match = try rx.wholeMatch(in: group), let value = match[valueRef],
      let issueDate = issueDate.date
    else {
      throw Error.invalidForecastTemperature(group)
    }
    let time = try timeParser.parse(
      match: match,
      in: .nearest(to: issueDate),
      originalString: group
    )
    return .init(
      type: match[typeRef],
      value: value.degrees,
      isMinusZero: value.isMinusZero,
      time: time
    )
  }
}
