extension [Substring] {

  /// Removes `keyword` from the front and returns whether it was there.
  mutating func take(_ keyword: Substring) -> Bool {
    guard first == keyword else { return false }
    removeFirst()
    return true
  }
}
