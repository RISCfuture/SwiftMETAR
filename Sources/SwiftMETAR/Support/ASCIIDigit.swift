import RegexBuilder

extension RegexComponent where Self == CharacterClass {

  /// The digits `0` through `9`, which are the only ones that reports are written in and
  /// that number types can parse. `.digit` matches those of every script.
  static var ASCIIDigit: CharacterClass { CharacterClass("0"..."9") }
}
