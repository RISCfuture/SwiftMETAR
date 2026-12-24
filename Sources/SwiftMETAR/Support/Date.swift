import Foundation

let zulu = TimeZone(secondsFromGMT: 0)!
var zuluCal: Calendar {
  var cal = Calendar(identifier: .gregorian)
  cal.timeZone = zulu
  return cal
}

extension Date {
  func startOf(_ period: Calendar.Component) -> Date? {
    let components: DateComponents
    switch period {
      case .year:
        components = zuluCal.dateComponents([.year], from: self)
      case .month:
        components = zuluCal.dateComponents([.year, .month], from: self)
      case .day:
        components = zuluCal.dateComponents([.year, .month, .day], from: self)
      case .hour:
        components = zuluCal.dateComponents([.year, .month, .day, .hour], from: self)
      case .minute:
        components = zuluCal.dateComponents([.year, .month, .day, .hour, .minute], from: self)
      case .second:
        components = zuluCal.dateComponents(
          [.year, .month, .day, .hour, .minute, .second],
          from: self
        )
      default:
        preconditionFailure("Can't get start of \(period)")
    }

    return zuluCal.date(from: components)
  }

  func next(_ components: DateComponents) -> Date? {
    return zuluCal.nextDate(after: self, matching: components, matchingPolicy: .nextTime)
  }
}

/// The first date with the given components in the period of `component` that
/// `referenceDate` is in, or after it if the period doesn't have such a date.
func applyComponents(
  _ components: DateComponents,
  within component: Calendar.Component,
  ofDate referenceDate: Date
) -> DateComponents? {
  guard let referenceStart = referenceDate.startOf(component) else {
    preconditionFailure("No start of month for \(String(describing: referenceDate))")
  }
  var timeInPeriod = components
  // A date never matches components that have a time zone.
  timeInPeriod.timeZone = nil
  let startsPeriod = zuluCal.date(referenceStart, matchesComponents: timeInPeriod)
  guard let date = startsPeriod ? referenceStart : referenceStart.next(components) else {
    return nil
  }

  return zuluCal.dateComponents(in: zulu, from: date)
}
