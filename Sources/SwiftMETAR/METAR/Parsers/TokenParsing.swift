import Foundation

extension StringProtocol {

  /// `true` if this string is non-empty and consists only of ASCII digits.
  var isASCIIDigits: Bool { !isEmpty && allSatisfy { $0.isASCII && $0.isNumber } }

  /// `true` if this string is non-empty and consists only of slashes, the
  /// placeholder for a value that could not be observed.
  var isUnobserved: Bool { !isEmpty && allSatisfy { $0 == "/" } }

  /// `true` if this string is either a number or the unobserved placeholder.
  var isDigitsOrUnobserved: Bool { isASCIIDigits || isUnobserved }
}

/// Recognizes runway designators such as `"21"`, `"03L"`, or `"36R"`.
enum RunwayDesignator {
  private static let numberLength = 2
  private static let suffixes: Set<Character> = ["L", "C", "R"]

  static func isValid(_ designator: some StringProtocol) -> Bool {
    let number = designator.prefix(numberLength)
    guard number.count == numberLength, number.isASCIIDigits else { return false }

    let suffix = designator.dropFirst(numberLength)
    return suffix.isEmpty || (suffix.count == 1 && suffixes.contains(suffix.first!))
  }
}
