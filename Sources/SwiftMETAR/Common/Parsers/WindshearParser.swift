import Foundation
import RegexBuilder

enum WindshearParser {
  private static let rx = LockedRegex(
    Regex {
      "WS"
      Capture { #/[0-9]{3}/# }
      "/"
      Capture {
        CodeFragment.direction
        CodeFragment.speed
        "KT"
      }
    }
  )

  /// Parses a wind shear group, or returns `nil` if it is not one, or if its height is more
  /// feet than ``Windshear/height`` can hold.
  static func parse(_ group: Substring) throws(Error) -> Windshear? {
    guard let match = try rx.wholeMatch(in: group), let height = UInt16("\(match.output.1)00")
    else { return nil }
    return .init(height: height, wind: try Wind(coded: String(match.output.2)))
  }
}
