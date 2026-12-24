import Foundation
#if canImport(FoundationXML)
  import FoundationXML
#endif

/// Reads the raw reports in aviationweather.gov cache XML.
struct ReportXMLParser: Sendable {
  static let METARs = Self(reportElement: "METAR", timeElement: "observation_time")
  static let TAFs = Self(reportElement: "TAF", timeElement: "issue_time")

  private static let textElement = "raw_text"
  private static let formatWithFractionalSeconds = Date.ISO8601FormatStyle(
    includingFractionalSeconds: true
  )
  private static let format = Date.ISO8601FormatStyle()

  /// The element that holds a report.
  let reportElement: String

  /// The element that holds the time of a report.
  let timeElement: String

  private static func date(from time: String?) throws(Error) -> Date {
    let time = time ?? ""
    guard
      let date = (try? formatWithFractionalSeconds.parse(time)) ?? (try? format.parse(time))
    else { throw Error.invalidDate(time) }
    return date
  }

  private static func result<Report>(
    of entry: Entry,
    using parseReport: (String, Date) throws(Error) -> Report
  ) -> XMLParseResult<Report> {
    do {
      guard let text = entry.text else { throw Error.badFormat }
      return .success(try parseReport(text, try date(from: entry.time)))
    } catch {
      return .failure(error, entry.text)
    }
  }

  /// Parses each report in `data` from its raw text. If the XML is malformed or cut off,
  /// the last result is a failure for that.
  /// - Parameter parseReport: Parses the text of a report, given its time.
  func parse<Report: Sendable>(
    _ data: Data,
    using parseReport: @escaping @Sendable (String, Date) throws(Error) -> Report
  ) -> AsyncStream<XMLParseResult<Report>> {
    AsyncStream { continuation in
      Task {
        let (entries, failure) = read(data)
        for entry in entries {
          continuation.yield(Self.result(of: entry, using: parseReport))
        }
        if let failure { continuation.yield(.failure(failure.error, failure.entry?.text)) }
        continuation.finish()
      }
    }
  }

  /// Reads the entries in `data`, up to the end or to an error in the XML.
  private func read(_ data: Data) -> (entries: [Entry], failure: Failure?) {
    let reader = EntryReader(reportElement: reportElement, timeElement: timeElement)
    let xmlParser = XMLParser(data: data)
    // `XMLParser.delegate` is `unowned(unsafe)`; `reader` is held strongly by this
    // frame for the whole parse and is read again afterwards, so it outlives the parser.
    unsafe xmlParser.delegate = reader
    // On Linux, `parse()` can succeed for XML that is empty or cut off.
    guard xmlParser.parse(), reader.isComplete else {
      let error = xmlParser.parserError ?? Error.badFormat
      return (reader.entries, .init(error: error, entry: reader.currentEntry))
    }
    return (reader.entries, nil)
  }

  private struct Entry: Sendable {
    var text: String?
    var time: String?
  }

  /// An error in the XML, and the entry it was in.
  private struct Failure {
    let error: any Swift.Error
    let entry: Entry?
  }

  private final class EntryReader: NSObject, XMLParserDelegate {
    private(set) var entries = [Entry]()

    /// The entry being read, if any.
    private(set) var currentEntry: Entry?

    /// Whether the outermost element was read to its end.
    var isComplete: Bool { hasStarted && openElementCount == 0 }

    private let reportElement: String
    private let timeElement: String
    private var characters = ""
    private var hasStarted = false
    private var openElementCount = 0

    init(reportElement: String, timeElement: String) {
      self.reportElement = reportElement
      self.timeElement = timeElement
    }

    func parser(
      _: XMLParser,
      didStartElement elementName: String,
      namespaceURI _: String?,
      qualifiedName _: String?,
      attributes _: [String: String] = [:]
    ) {
      hasStarted = true
      openElementCount += 1
      if elementName == reportElement { currentEntry = Entry() }
      characters = ""
    }

    func parser(
      _: XMLParser,
      didEndElement elementName: String,
      namespaceURI _: String?,
      qualifiedName _: String?
    ) {
      openElementCount -= 1
      let content = characters.trimmingCharacters(in: .whitespacesAndNewlines)
      switch elementName {
        case reportElement:
          if let currentEntry { entries.append(currentEntry) }
          currentEntry = nil
        case ReportXMLParser.textElement where !content.isEmpty: currentEntry?.text = content
        case timeElement: currentEntry?.time = content
        default: break
      }
    }

    func parser(_: XMLParser, foundCharacters string: String) {
      characters += string
    }

    func parser(_: XMLParser, foundCDATA CDATABlock: Data) {
      if let string = String(data: CDATABlock, encoding: .utf8) { characters += string }
    }
  }
}
