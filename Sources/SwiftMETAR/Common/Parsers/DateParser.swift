import Foundation
import RegexBuilder

final class DayHourMinuteParser: WarmableParser, @unchecked Sendable {
  private let dateRef = Reference<DayAndTime>()

  lazy var rx = Regex {
    Capture(as: dateRef) {
      Repeat(.ASCIIDigit, count: 6)
    } transform: { string in
      let fields = String(string).partition(by: 2).compactMap { UInt8($0) }
      guard fields.count == 3 else { throw Error.invalidDate(String(string)) }

      return DayAndTime(day: fields[0], hour: fields[1], minute: fields[2])
    }
    Optionally("Z")
  }

  private lazy var anchoredRx = LockedRegex(
    Regex {
      Anchor.startOfSubject
      rx
      Anchor.endOfSubject
    }
  )

  func warmUp() {
    _ = try? anchoredRx.wholeMatch(in: "")
  }

  /// Parses the date at the front of `parts`, which is in the month of `referenceDate`,
  /// or the current month if there is none.
  func parse(_ parts: inout [String.SubSequence], referenceDate: Date? = nil) throws(Error)
    -> DateComponents
  {
    guard !parts.isEmpty else { throw Error.badFormat }

    let dateStr = String(parts.removeFirst())
    guard let match = try anchoredRx.wholeMatch(in: dateStr) else {
      throw Error.invalidDate(dateStr)
    }
    return try parse(
      match: match,
      in: .sameMonth(as: referenceDate ?? Date()),
      originalString: dateStr
    )
  }

  /// Resolves the date in a match of ``rx``.
  func parse<T>(
    match: Regex<T>.Match,
    in month: DayAndTime.MonthRule,
    originalString: String
  ) throws(Error) -> DateComponents {
    guard let components = match[dateRef].resolved(month) else {
      throw Error.invalidDate(originalString)
    }
    return components
  }
}

class DayHourParser {
  private let dateRef = Reference<DayAndTime>()

  lazy var rx = Regex {
    Capture(as: dateRef) {
      Repeat(.ASCIIDigit, count: 4)
    } transform: { string in
      let fields = String(string).partition(by: 2).compactMap { UInt8($0) }
      guard fields.count == 2 else { throw Error.invalidDate(String(string)) }

      return DayAndTime(day: fields[0], hour: fields[1])
    }
  }

  /// Resolves the date in a match of ``rx``.
  func parse<T>(
    match: Regex<T>.Match,
    in month: DayAndTime.MonthRule,
    originalString: String
  ) throws(Error) -> DateComponents {
    guard let components = match[dateRef].resolved(month) else {
      throw Error.invalidDate(originalString)
    }
    return components
  }
}

class HourMinutePeriodParser {
  private static let minutesPerDay = 1440

  private let startHourRef = Reference<UInt8>()
  private let startMinuteRef = Reference<UInt8>()
  private let endHourRef = Reference<UInt8>()
  private let endMinuteRef = Reference<UInt8>()

  lazy var rx = Regex {
    Capture(as: startHourRef) {
      Repeat(.ASCIIDigit, count: 2)
    } transform: {
      UInt8($0)!
    }
    Capture(as: startMinuteRef) {
      Repeat(.ASCIIDigit, count: 2)
    } transform: {
      UInt8($0)!
    }
    "-"
    Capture(as: endHourRef) {
      Repeat(.ASCIIDigit, count: 2)
    } transform: {
      UInt8($0)!
    }
    Capture(as: endMinuteRef) {
      Repeat(.ASCIIDigit, count: 2)
    } transform: {
      UInt8($0)!
    }
    Optionally("Z")
  }

  /**
   Resolves a period given only as times of day against a reference date.

   The period brackets the reference date rather than following it: it starts at
   the most recent occurrence of the start time at or before `referenceDate`, and
   ends one period-length later. A winds aloft `FOR USE` period, for example, is
   resolved against the product's valid time, which it always contains, so
   `FOR USE 2100-0600Z` on a product valid at 130000Z runs from 122100Z to
   130600Z.
   */
  func parse<T>(
    match: Regex<T>.Match,
    referenceDate: Date? = nil,
    originalString: String
  ) throws(Error) -> DateComponentsInterval {
    let startTime = try minuteOfDay(
      hour: match[startHourRef],
      minute: match[startMinuteRef],
      originalString: originalString
    )
    let endTime = try minuteOfDay(
      hour: match[endHourRef],
      minute: match[endMinuteRef],
      originalString: originalString
    )

    guard
      let start = mostRecentTime(atMinuteOfDay: startTime, atOrBefore: referenceDate ?? Date()),
      let end = zuluCal.date(
        byAdding: .minute,
        value: minutes(from: startTime, to: endTime),
        to: start
      )
    else { throw Error.invalidDate(originalString) }

    return DateComponentsInterval(
      start: zuluCal.dateComponents(in: zulu, from: start),
      end: zuluCal.dateComponents(in: zulu, from: end)
    )
  }

  /// Converts an `HHMM` time to minutes past midnight, treating `2400` as the end
  /// of the day the way ``DayHourMinuteParser`` does.
  private func minuteOfDay(hour: UInt8, minute: UInt8, originalString: String) throws(Error) -> Int
  {
    guard hour <= 24, minute <= 59, hour < 24 || minute == 0 else {
      throw Error.invalidDate(originalString)
    }
    return Int(hour) * 60 + Int(minute)
  }

  /// The most recent occurrence of a time of day at or before `date`.
  private func mostRecentTime(atMinuteOfDay minuteOfDay: Int, atOrBefore date: Date) -> Date? {
    guard let startOfDay = date.startOf(.day),
      let time = zuluCal.date(byAdding: .minute, value: minuteOfDay, to: startOfDay)
    else { return nil }

    guard time > date else { return time }
    return zuluCal.date(byAdding: .day, value: -1, to: time)
  }

  /// The length of a period in minutes, wrapping into the following day when the
  /// end time is not later in the day than the start time.
  private func minutes(from start: Int, to end: Int) -> Int {
    end > start ? end - start : end - start + Self.minutesPerDay
  }
}

class HourMinuteParser {
  private let dateRef = Reference<(UInt8?, UInt8)>()

  lazy var hourOptionalRx = Regex {
    Capture(as: dateRef) {
      Optionally { Repeat(.ASCIIDigit, count: 2) }
      Repeat(.ASCIIDigit, count: 2)
    } transform: { string in
      if string.count == 2 {
        guard let minute = UInt8(string) else { throw Error.invalidDate(String(string)) }
        return (nil, minute)
      }
      let hourRange = string.startIndex...string.index(string.startIndex, offsetBy: 1)
      let minuteRange =
        string.index(string.startIndex, offsetBy: 2)...string.index(string.startIndex, offsetBy: 3)

      guard let hour = UInt8(string[hourRange]),
        let minute = UInt8(string[minuteRange])
      else { throw Error.invalidDate(String(string)) }

      return (hour, minute)
    }
  }

  /// Resolves the time in a match of ``hourOptionalRx`` to the last time it was, as of
  /// the time of a report. A time in the hour of the report can be a few minutes after
  /// it if it gives the hour, since a report can include what happens while it is made.
  func parse<T>(
    match: Regex<T>.Match,
    referenceDate: Date? = nil,
    originalString: String
  ) throws(Error) -> DateComponents {
    let (hour, minute) = match[dateRef]
    let reference = referenceDate ?? Date()
    let period = hour == nil ? Calendar.Component.hour : .day
    let components = DateComponents(
      timeZone: zulu,
      hour: hour.map(Int.init),
      minute: Int(minute)
    )

    guard let time = applyComponents(components, within: period, ofDate: reference)?.date,
      let previousTime = zuluCal.date(byAdding: period, value: -1, to: time),
      let hourOfTime = time.startOf(.hour)
    else { throw Error.invalidDate(originalString) }

    let isAfterReport = (hour == nil ? time : hourOfTime) > reference
    return zuluCal.dateComponents(in: zulu, from: isAfterReport ? previousTime : time)
  }
}
