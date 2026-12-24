import Foundation
import Testing

@testable import SwiftMETAR

// MARK: - Dates

extension DateComponents {
  static func this(
    month: Int? = nil,
    day: Int? = nil,
    hour: Int? = nil,
    minute: Int? = nil,
    second: Int? = nil,
    reference: Date? = nil
  ) -> DateComponents? {
    let reference = reference ?? Date()

    let startDate: Date
    let components: DateComponents
    if let month {
      startDate = reference.startOf(.year)!
      components = .init(month: month, day: day, hour: hour, minute: minute, second: second)
    } else if let day {
      startDate = reference.startOf(.month)!
      components = .init(day: day, hour: hour, minute: minute, second: second)
    } else if let hour {
      startDate = reference.startOf(.day)!
      components = .init(hour: hour, minute: minute, second: second)
    } else if let minute {
      startDate = reference.startOf(.hour)!
      components = .init(minute: minute, second: second)
    } else if let second {
      startDate = reference.startOf(.minute)!
      components = .init(second: second)
    } else {
      preconditionFailure("Must specify at least one date component")
    }

    guard
      let date = zuluCal.nextDate(
        after: startDate,
        matching: components,
        matchingPolicy: .nextTime,
        repeatedTimePolicy: .first,
        direction: .forward
      )
    else { return nil }
    return zuluCal.dateComponents(in: zulu, from: date)
  }
}

extension Date {
  func this(
    month: Int? = nil,
    day: Int? = nil,
    hour: Int? = nil,
    minute: Int? = nil,
    second: Int? = nil
  ) -> DateComponents? {
    return DateComponents.this(
      month: month,
      day: day,
      hour: hour,
      minute: minute,
      second: second,
      reference: self
    )
  }
}

/// A date in ISO 8601 format, such as `2026-12-31T17:00:00Z`.
func iso8601(_ string: String) throws -> Date {
  try Date(string, strategy: .iso8601)
}

// MARK: - Damaged input

/// The report cut off after each of its characters, and with each of its groups
/// removed, repeated, or replaced by junk.
func damaged(_ report: String) -> [String] {
  let junk = [
    "", "=", "/", "////", "999999999999999999999Z", "99999G99999KT", "99999/99999SM", "1/0SM",
    "FM999999", "PROB99999999999999999999", "9999/9999", "VA999999", "QNH9999INS", "TX99/9999Z",
    "R99/9999V9999", "WS999/99999KT", "WS999/24040KT", "M99/M99", "é🛩",
    "98\u{662}\u{669}\u{662}", "FN99999999999999999999"
  ]
  let groups = report.split(separator: " ").map(String.init)
  let truncated = report.indices.map { String(report[..<$0]) }
  let altered = groups.indices.flatMap { index in
    ([[], [groups[index], groups[index]]] + junk.map { [$0] }).map { replacement in
      var groups = groups
      groups.replaceSubrange(index...index, with: replacement)
      return groups.joined(separator: " ")
    }
  }
  return truncated + altered
}

// MARK: - Coding

/// Expects each report to decode to its original coded string in many tasks at once.
func expectConcurrentDecoding<Report: StandardCodedRepresentable & Sendable>(
  of reports: [Report]
) async throws {
  let encoded = try reports.map { (data: try JSONEncoder().encode($0), coded: $0.codedString) }

  await withTaskGroup(of: Bool.self) { group in
    for _ in 0..<16 {
      group.addTask {
        let decoder = JSONDecoder()
        return (0..<200).allSatisfy { _ in
          encoded.allSatisfy { data, coded in
            (try? decoder.decode(Report.self, from: data))?.codedString == coded
          }
        }
      }
    }

    for await succeeded in group { #expect(succeeded) }
  }
}

// MARK: - XML

/// Cache XML in the form of aviationweather.gov, with the given elements in each entry.
func cacheXML(_ report: String, entries: [[String: String]]) -> Data {
  let entries = entries.map { elements in
    let elements = elements.map { "<\($0)>\($1)</\($0)>" }.joined()
    return "<\(report)>\(elements)</\(report)>"
  }
  return Data("<response><data>\(entries.joined())</data></response>".utf8)
}

/// Expects a METAR to be rejected for a group it has, rather than for one it lacks.
func expectForbiddenGroup(
  in report: String,
  as standard: ReportStandard,
  sourceLocation: SourceLocation = #_sourceLocation
) async {
  let error = await #expect(
    throws: SwiftMETAR.Error.self,
    "\(report) under \(standard)",
    sourceLocation: sourceLocation
  ) {
    try await METAR.from(string: report, as: standard)
  }
  if case .missingGroup = error {
    Issue.record("\(report) only lacks a group", sourceLocation: sourceLocation)
  }
}
