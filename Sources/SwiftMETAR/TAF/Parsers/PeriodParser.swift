import Foundation
import RegexBuilder

final class PeriodParser: WarmableParser, @unchecked Sendable {
  static let shared = warmed(PeriodParser())

  private let fromParser = FromPeriodParser()
  private let rangeParser = RangePeriodParser()
  private lazy var temporaryParser = TemporaryPeriodParser(rangeParser: rangeParser)
  private lazy var becomingParser = BecomingPeriodParser(rangeParser: rangeParser)
  private lazy var probabilityParser = ProbabilityPeriodParser(
    rangeParser: rangeParser,
    temporaryParser: temporaryParser
  )

  // `rangeParser` comes last: it matches a bare period range, which several of the other
  // subparsers consume after their own prefix, so they must get first refusal.
  private lazy var subparsers: [any Subparser] = [
    fromParser, temporaryParser, becomingParser, probabilityParser, rangeParser
  ]

  func warmUp() {
    for subparser in subparsers { subparser.warmUp() }
  }

  /// Parses the period at the front of `parts`, if there is one.
  /// - Parameter issueDate: When the forecast was issued. Dates are resolved to the
  ///   month that puts them closest to it. The default is the current date.
  func parse(_ parts: inout [String.SubSequence], issuedAt issueDate: Date? = nil) throws(Error)
    -> TAF.Group.Period?
  {
    let issueDate = issueDate ?? Date()
    for subparser in subparsers {
      if let period = try subparser.parse(&parts, issuedAt: issueDate) {
        return period
      }
    }

    return nil
  }

  private protocol Subparser: AnyObject {
    func warmUp()
    func parse(_ parts: inout [String.SubSequence], issuedAt issueDate: Date) throws(Error) -> TAF
      .Group
      .Period?
  }

  private final class FromPeriodParser: Subparser {
    private static let dayAndTime = Regex {
      #/[0-9]{2}/#
      CodeFragment.timeOfDay
      Anchor.endOfSubject
    }

    private let dateParser = DayHourMinuteParser()
    private lazy var rx = LockedRegex(
      Regex {
        Anchor.startOfSubject
        "FM"
        Lookahead { Self.dayAndTime }
        dateParser.rx
        Anchor.endOfSubject
      }
    )

    func warmUp() {
      _ = try? rx.wholeMatch(in: "")
    }

    func parse(_ parts: inout [String.SubSequence], issuedAt issueDate: Date) throws(Error) -> TAF
      .Group
      .Period?
    {
      guard !parts.isEmpty else { return nil }

      let periodStr = String(parts[0])
      guard let match = try rx.wholeMatch(in: periodStr) else { return nil }
      parts.removeFirst()

      let date = try dateParser.parse(
        match: match,
        in: .nearest(to: issueDate),
        originalString: periodStr
      )
      return .from(date)
    }
  }

  private final class RangePeriodParser: Subparser {

    /// A day and hour 24. Midnight has that hour at the end of a period, and hour 00 at
    /// the start of one (WMO-No. 306, G1G1; NWSI 10-813 B2.3; AFMAN 15-124 1.3.2.1.5).
    private static let endOfDay = #/[0-9]{2}24/#

    private let periodStart = DayHourParser()
    private let periodEnd = DayHourParser()

    private lazy var rx = LockedRegex(
      Regex {
        Anchor.startOfSubject
        NegativeLookahead { Self.endOfDay }
        periodStart.rx
        "/"
        periodEnd.rx
        Anchor.endOfSubject
      }
    )

    func warmUp() {
      _ = try? rx.wholeMatch(in: "")
    }

    func parse(_ parts: inout [String.SubSequence], issuedAt issueDate: Date) throws(Error) -> TAF
      .Group
      .Period?
    {
      guard let period = try parseRange(&parts, issuedAt: issueDate) else {
        return nil
      }
      return .range(period)
    }

    func parseRange(_ parts: inout [String.SubSequence], issuedAt issueDate: Date) throws(Error)
      -> DateComponentsInterval?
    {
      guard !parts.isEmpty else { return nil }
      let periodStr = String(parts[0])
      guard let match = try rx.wholeMatch(in: periodStr) else { return nil }
      parts.removeFirst()

      let start = try periodStart.parse(
        match: match,
        in: .nearest(to: issueDate),
        originalString: periodStr
      )
      guard let startDate = start.date else { throw Error.invalidPeriod(periodStr) }
      let end = try periodEnd.parse(
        match: match,
        in: .endOfPeriod(from: startDate),
        originalString: periodStr
      )

      guard let endDate = end.date, endDate >= startDate else {
        throw Error.invalidPeriod(periodStr)
      }

      return .init(start: start, end: end)
    }
  }

  private final class TemporaryPeriodParser: Subparser {
    private let rangeParser: RangePeriodParser

    init(rangeParser: RangePeriodParser) {
      self.rangeParser = rangeParser
    }

    func warmUp() {}

    func parse(_ parts: inout [String.SubSequence], issuedAt issueDate: Date) throws(Error) -> TAF
      .Group
      .Period?
    {
      guard !parts.isEmpty else { return nil }
      guard parts[0] == "TEMPO" else { return nil }
      parts.removeFirst()

      guard let period = try rangeParser.parseRange(&parts, issuedAt: issueDate)
      else {
        throw Error.invalidPeriod(parts.first.map(String.init) ?? "TEMPO")
      }
      return .temporary(period)
    }
  }

  private final class BecomingPeriodParser: Subparser {
    private let rangeParser: RangePeriodParser

    init(rangeParser: RangePeriodParser) {
      self.rangeParser = rangeParser
    }

    func warmUp() {}

    func parse(_ parts: inout [String.SubSequence], issuedAt issueDate: Date) throws(Error) -> TAF
      .Group
      .Period?
    {
      guard !parts.isEmpty else { return nil }
      guard parts[0] == "BECMG" else { return nil }
      parts.removeFirst()

      guard let period = try rangeParser.parseRange(&parts, issuedAt: issueDate)
      else {
        throw Error.invalidPeriod(parts.first.map(String.init) ?? "BECMG")
      }
      return .becoming(period)
    }
  }

  private final class ProbabilityPeriodParser: Subparser {
    private let rangeParser: RangePeriodParser
    private let temporaryParser: TemporaryPeriodParser
    private let probabilityRef = Reference<TAF.Group.Period.Probability?>()
    private lazy var rx = LockedRegex(
      Regex {
        Anchor.startOfSubject
        "PROB"
        Capture(as: probabilityRef) {
          Repeat(.ASCIIDigit, count: 2)
        } transform: {
          UInt8($0).flatMap(TAF.Group.Period.Probability.init(rawValue:))
        }
        Anchor.endOfSubject
      }
    )

    init(rangeParser: RangePeriodParser, temporaryParser: TemporaryPeriodParser) {
      self.rangeParser = rangeParser
      self.temporaryParser = temporaryParser
    }

    func warmUp() {
      _ = try? rx.wholeMatch(in: "")
    }

    func parse(_ parts: inout [String.SubSequence], issuedAt issueDate: Date) throws(Error) -> TAF
      .Group
      .Period?
    {
      guard !parts.isEmpty else { return nil }

      let probStr = String(parts[0])
      guard let match = try rx.wholeMatch(in: probStr) else { return nil }
      parts.removeFirst()

      guard let probability = match[probabilityRef] else { throw Error.invalidPeriod(probStr) }
      if case .temporary(let period, _) = try temporaryParser.parse(
        &parts,
        issuedAt: issueDate
      ) {
        return .temporary(period, probability: probability)
      }

      guard let period = try rangeParser.parseRange(&parts, issuedAt: issueDate)
      else {
        throw Error.invalidPeriod(parts.first.map(String.init) ?? probStr)
      }

      return .probability(probability, period: period)
    }
  }
}
