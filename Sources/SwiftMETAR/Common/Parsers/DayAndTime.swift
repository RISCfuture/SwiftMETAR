import Foundation

/// A day of the month and a time, which is how reports give dates. Hour 24 is the
/// midnight that ends the day.
struct DayAndTime {
  private static let endOfDay: UInt8 = 24
  private static let day: TimeInterval = 24 * 60 * 60

  /// The longest a forecast period can be when it crosses into the next month: the 30
  /// hours a TAF is valid for, and the 3 days by which months differ in length, since a
  /// TAF can be resolved in a month other than its own.
  private static let longestPeriod: TimeInterval = 30 * 60 * 60 + 3 * day

  let day: UInt8
  let hour: UInt8
  var minute: UInt8 = 0

  private var endsDay: Bool { hour == Self.endOfDay }

  private var components: DateComponents {
    .init(
      timeZone: zulu,
      day: Int(day),
      hour: endsDay ? 0 : Int(hour),
      minute: Int(minute)
    )
  }

  /// Finds the month that a rule puts this day in.
  /// - Returns: The date, or `nil` if there is no such day or time.
  func resolved(_ rule: MonthRule) -> DateComponents? {
    let date =
      switch rule {
        case .sameMonth(let reference): inMonth(of: reference)
        case .nearest(let reference): nearest(to: reference)
        case .following(let reference): following(reference)
        case .endOfPeriod(let start): endOfPeriod(from: start)
      }
    return date.map { zuluCal.dateComponents(in: zulu, from: $0) }
  }

  private func inMonth(of reference: Date) -> Date? {
    occurrences(inMonths: 0...0, around: reference).first ?? nearest(to: reference)
  }

  private func nearest(to reference: Date) -> Date? {
    occurrences(inMonths: -1...1, around: reference)
      .min {
        abs($0.timeIntervalSince(reference)) < abs($1.timeIntervalSince(reference))
      }
  }

  private func following(_ reference: Date) -> Date? {
    occurrences(inMonths: -1...2, around: reference)
      .first { $0 > reference.addingTimeInterval(-Self.day) }
  }

  private func endOfPeriod(from start: Date) -> Date? {
    if let end = nearest(to: start), abs(end.timeIntervalSince(start)) <= Self.longestPeriod {
      return end
    }
    return inMonth(of: start)
  }

  /// The dates with this day and time in the months around `reference`, leaving out
  /// months that don't have the day.
  private func occurrences(inMonths months: ClosedRange<Int>, around reference: Date) -> [Date] {
    guard let referenceMonth = reference.startOf(.month) else { return [] }
    return months.compactMap { offset in
      guard let month = zuluCal.date(byAdding: .month, value: offset, to: referenceMonth) else {
        return nil
      }
      var occurrence = components
      occurrence.year = zuluCal.component(.year, from: month)
      occurrence.month = zuluCal.component(.month, from: month)
      guard occurrence.isValidDate(in: zuluCal) else { return nil }
      return zuluCal.date(from: occurrence).flatMap(endingDay)
    }
  }

  /// The end of the day that starts at `date` if the hour is 24, or else `date`.
  private func endingDay(_ date: Date) -> Date? {
    endsDay ? zuluCal.date(byAdding: .day, value: 1, to: date) : date
  }

  /// How to tell which month a day is in.
  enum MonthRule {

    /// The month of a date, or the closest one that has the day.
    case sameMonth(as: Date)

    /// Whichever month puts it closest to a date, such as when the forecast it is part of
    /// was issued.
    case nearest(to: Date)

    /// The first time it occurs after a date, or up to a day before it.
    case following(Date)

    /// Whichever month puts it closest to the start of a forecast period, as long as a
    /// period can be that long; otherwise, the month of the start. The date can be before
    /// the start, which makes for an invalid period.
    case endOfPeriod(from: Date)
  }
}
