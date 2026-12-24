import Foundation

/// A temperature in whole degrees Celsius as reports write it, with `M` for minus.
///
/// `M00` is a temperature below zero that rounds to it (WMO-No. 306 15.11.3, FMH-1
/// 12.6.10, and MANOBS 8.3), which `00` is not.
struct CodedTemperature {
  private static let minus = "M"
  private static let digitCount = 2

  let degrees: Int
  let isMinusZero: Bool

  /// The temperature as an integer. Two digits always fit.
  var int8: Int8 { Int8(degrees) }

  var codedString: String {
    let sign = degrees < 0 || isMinusZero ? Self.minus : ""
    return "\(sign)\(unsafe String(format: "%02d", abs(degrees)))"
  }
}

extension CodedTemperature {

  /// Creates a temperature from its value and whether it is a zero with a minus sign.
  init(_ degrees: some BinaryInteger, isMinusZero: Bool) {
    self.init(degrees: Int(degrees), isMinusZero: isMinusZero)
  }

  /// Parses a temperature, such as `M04`, or returns `nil` if `code` is not one.
  init?(_ code: Substring) {
    let isBelowZero = code.hasPrefix(Self.minus)
    let digits = code.dropFirst(isBelowZero ? Self.minus.count : 0)
    guard digits.count == Self.digitCount, digits.isASCIIDigits, let magnitude = Int(digits) else {
      return nil
    }
    self.init(
      degrees: isBelowZero ? -magnitude : magnitude,
      isMinusZero: isBelowZero && magnitude == 0
    )
  }
}
