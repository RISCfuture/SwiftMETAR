import Foundation
import RegexBuilder

final class TAFTemperatureParser: WarmableParser, @unchecked Sendable {
  private let typeRef = Reference<TAF.Temperature.TemperatureType?>()
  private let signRef = Reference<Bool>()
  private let temperatureRef = Reference<Int>()
  private let dayRef = Reference<Int>()
  private let hourRef = Reference<Int>()

  private lazy var rx = LockedRegex(
    Regex {
      Anchor.wordBoundary
      "T"
      Capture(as: typeRef) {
        Optionally {
          ChoiceOf {
            "N"
            "X"
          }
        }
      } transform: {
        .init(rawValue: String($0))
      }
      Capture(as: signRef) {
        Optionally("M")
      } transform: {
        $0 == "M"
      }
      Capture(as: temperatureRef) {
        Repeat(.digit, count: 2)
      } transform: {
        .init($0)!
      }
      "/"
      Capture(as: dayRef) {
        Repeat(.digit, count: 2)
      } transform: {
        .init($0)!
      }
      Capture(as: hourRef) {
        Repeat(.digit, count: 2)
      } transform: {
        .init($0)!
      }
      "Z"
      Anchor.wordBoundary
    }
  )

  func warmUp() {
    _ = try? rx.wholeMatch(in: "")
  }

  func parse(_ parts: inout [String.SubSequence], date: DateComponents) throws(Error) -> [TAF
    .Temperature]?
  {
    var temps = [TAF.Temperature]()

    while !parts.isEmpty {
      let tempStr = String(parts[0])
      guard let match = try rx.wholeMatch(in: tempStr) else { break }
      parts.removeFirst()

      let value = match[signRef] ? -match[temperatureRef] : match[temperatureRef]
      let day = match[dayRef]
      let hour = match[hourRef]
      let type = match[typeRef]
      guard let time = date.merged(with: .init(day: Int(day), hour: Int(hour))) else {
        throw Error.invalidForecastTemperature(tempStr)
      }

      temps.append(.init(type: type, value: value, time: time))
    }

    return temps.isEmpty ? nil : temps
  }
}
