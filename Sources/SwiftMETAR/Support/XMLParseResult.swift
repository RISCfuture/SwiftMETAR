/// The result of parsing an individual METAR or TAF entry from XML data.
///
/// Unlike `Result`, the ``failure(_:_:)`` case carries the raw METAR/TAF
/// string, so that callers can report it, or parse it under another
/// ``ReportStandard``.
public enum XMLParseResult<Success: Sendable>: Sendable {

  /// The report of an entry.
  case success(Success)

  /// Why an entry has no report, with its raw text if it has any. The last result is
  /// the error of the XML itself if it is malformed or cut off, with the raw text of
  /// the entry it was in; entries after that point are missing.
  case failure(any Swift.Error, String?)

  /// Returns the success value or throws the contained error.
  public func get() throws -> Success {
    switch self {
      case .success(let value): return value
      case .failure(let error, _): throw error
    }
  }
}
