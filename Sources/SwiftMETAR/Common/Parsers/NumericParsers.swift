import Foundation
import NumberKit
import RegexBuilder

class FractionParser {
  let ref = Reference<Substring>()
  lazy var rx = Regex {
    Capture(as: ref) {
      ChoiceOf {
        Regex {
          Repeat(.ASCIIDigit, 1...2)
          " "
          Repeat(.ASCIIDigit, 1...2)
          "/"
          Repeat(.ASCIIDigit, 1...2)
        }
        Regex {
          Repeat(.ASCIIDigit, 1...2)
          "/"
          Repeat(.ASCIIDigit, 1...2)
        }
        Repeat(.ASCIIDigit, 1...2)
      }
    }
  }

  /// Returns the number in a match of ``rx``, or `nil` if its fraction is not less than
  /// one. Reports write mixed numbers instead, so `11/2` is likely to be `1 1/2` without
  /// its space.
  func parse<T>(_ match: Regex<T>.Match) -> Ratio? {
    let words = match[ref].split(separator: " ")
    guard let last = words.last else { return nil }

    let fraction = last.split(separator: "/").compactMap { Int($0) }
    guard fraction.count == 2 else { return Int(last).map { Ratio($0) } }
    guard fraction[0] < fraction[1] else { return nil }

    let whole = words.count == 2 ? Int(words[0]) : 0
    return whole.map { Ratio($0, numerator: fraction[0], denominator: fraction[1]) }
  }
}

class NumericSignedIntegerParser {
  private let isNegativeRef = Reference<Bool?>()
  private let valueRef = Reference<Int?>()

  private let width: Int
  lazy var rx = Regex {
    Capture(as: isNegativeRef) {
      ChoiceOf {
        "0"
        "1"
      }
    } transform: {
      $0 == "1"
    }
    Capture(as: valueRef) {
      Repeat(.ASCIIDigit, count: width)
    } transform: {
      .init($0)!
    }
  }

  init(width: Int) {
    self.width = width
  }

  func parse<T>(_ match: Regex<T>.Match) -> Int? {
    let value = match[valueRef]
    let isNegative = match[isNegativeRef]
    guard let value, let isNegative else { return nil }
    return isNegative ? -value : value
  }
}
