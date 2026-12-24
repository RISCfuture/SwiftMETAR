import Foundation

/**
 The forms a standard allows for one group of a report. The pattern is compiled
 once, on first use, and must match a group entirely.

 A group can span several words (`1 1/2SM`, `WS ALL RWY`), in which case its
 pattern is written with single spaces and `wordCounts` gives the possible number
 of words.
 */
struct GroupPattern: Sendable {
  private let regex: LockedRegex<Substring>
  private let wordCounts: ClosedRange<Int>

  init(
    words wordCounts: ClosedRange<Int> = 1...1,
    _ regex: @autoclosure @escaping () -> Regex<Substring>
  ) {
    self.regex = LockedRegex(regex())
    self.wordCounts = wordCounts
  }

  /// Whether this pattern allows the given text as a complete group.
  func matches(_ group: some StringProtocol) throws(Error) -> Bool {
    try regex.matches(group)
  }

  /// Removes a group from the front of `parts` and returns it with its words
  /// joined by single spaces, or returns `nil` if this pattern doesn't allow what
  /// is there. The longest possible group is preferred.
  func take(_ parts: inout [Substring]) throws(Error) -> String? {
    for wordCount in wordCounts.reversed() where parts.count >= wordCount {
      let group = parts.prefix(wordCount).joined(separator: " ")
      if try matches(group) {
        parts.removeFirst(wordCount)
        return group
      }
    }
    return nil
  }

  /// Removes groups from the front of `parts` for as long as this pattern allows
  /// them, up to `limit` groups.
  func takeAll(_ parts: inout [Substring], limit: Int = .max) throws(Error) -> [String] {
    var groups = [String]()
    while groups.count < limit, let group = try take(&parts) { groups.append(group) }
    return groups
  }
}
