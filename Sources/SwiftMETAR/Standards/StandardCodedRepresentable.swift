/**
 A report that can be written as, and parsed from, coded text under a
 ``ReportStandard``, such as a ``METAR``.

 Conformers gain `Codable` for free: they encode to, and decode from, an object
 that names the standard along with the coded text:

 ``` json
 { "standard": "icao", "text": "METAR EGLL 240720Z AUTO 20006KT ..." }
 ```
 */
public protocol StandardCodedRepresentable: Codable {

  /// The standard this report is written to.
  var standard: ReportStandard { get }

  /// The canonical coded string for this report, in the spelling of its
  /// ``standard``.
  var codedString: String { get }

  /**
   Parses a coded string into a report.

   - Parameter coded: The coded string.
   - Parameter standard: The standard `coded` is written to.
   - Throws: An ``Error`` if `coded` is not a valid report under `standard`.
   */
  init(coded: String, as standard: ReportStandard) throws(Error)
}

private enum CodedReportKeys: String, CodingKey {
  case standard, text
}

extension StandardCodedRepresentable {

  /// Decodes a report from its standard and coded text, parsing the text strictly
  /// under that standard.
  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodedReportKeys.self)
    let standard = try container.decode(ReportStandard.self, forKey: .standard)
    let text = try container.decode(String.self, forKey: .text)
    do {
      try self.init(coded: text, as: standard)
    } catch {
      throw DecodingError.dataCorruptedError(
        forKey: .text,
        in: container,
        debugDescription: "Invalid \(standard.rawValue) \(Self.self) “\(text)”: \(error)"
      )
    }
  }

  /// Encodes this report as its ``standard`` and ``codedString``.
  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodedReportKeys.self)
    try container.encode(standard, forKey: .standard)
    try container.encode(codedString, forKey: .text)
  }
}
