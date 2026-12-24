public import ArgumentParser
import Foundation
#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif
import METARFormatting
public import SwiftMETAR

enum InputFormat: String, ExpressibleByArgument, CaseIterable {
  case text = "txt"
  case xml
}

enum OutputFormat: String, ExpressibleByArgument, CaseIterable {
  case text = "txt"
  case json
}

extension ReportStandard: ExpressibleByArgument {

  /// Prefixes of the station IDs in the US, its territories, and the Pacific states
  /// that report as the US does.
  private static let usPrefixes = [
    "K", "PA", "PF", "PG", "PH", "PK", "PM", "PO", "PP", "PT", "PW", "TI", "TJ"
  ]

  /// Whether this is the standard that the given station reports in.
  fileprivate func covers(stationID: String) -> Bool {
    guard stationID.wholeMatch(of: /[A-Z][A-Z0-9]{3}/) != nil else { return false }
    let isCanadian = stationID.hasPrefix("C")
    let isUS = Self.usPrefixes.contains(where: stationID.hasPrefix)
    return switch self {
      case .faa: isUS
      case .icao: !isUS && !isCanadian
      case .canada: isCanadian
    }
  }
}

@available(macOS 15.0, *)
@main
struct DecodeTAF: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    abstract: "Decodes a TAF into human-readable text.",
    discussion: """
      This tool can be used with an airport code (in ICAO format, e.g. KSFO, EGLL, or
      CYYZ), in which case it will download the latest TAFs from AWC; or it can be used
      with a raw TAF string, in which case that string will be parsed.

      A TAF is parsed strictly under the standard given with --standard: faa for the US,
      canada for Canada, and icao for most other countries.
      """
  )

  @Argument(help: "The ICAO code of an airport, or a TAF string to decode")
  var airportCodeOrTAF: String?

  @Option(
    name: [.customLong("taf-url"), .short],
    help: "The URL to load the TAF CSV from.",
    transform: { .init(string: $0)! }
  )
  var TAF_URL = URL(string: "https://aviationweather.gov/data/cache/tafs.cache.csv")!

  @Option(
    name: .customLong("taf-xml-url"),
    help: "The URL to load the TAF XML from.",
    transform: { .init(string: $0)! }
  )
  var TAF_XML_URL = URL(string: "https://aviationweather.gov/data/cache/tafs.cache.xml")!

  @Option(name: .shortAndLong, help: "The standard the TAF is written to")
  var standard: ReportStandard

  @Option(name: .long, help: "Input format (txt or xml)")
  var format: InputFormat = .text

  @Option(name: .long, help: "Output format (txt or json)")
  var output: OutputFormat = .text

  @Flag(name: .long, inversion: .prefixedNo, help: "Include raw TAF text")
  var raw = false

  @Flag(name: .shortAndLong, inversion: .prefixedNo, help: "Include remarks")
  var remarks = true

  @Flag(
    name: .long,
    help: "Parse and decode the TAFs of every station that uses the standard (!)"
  )
  var all = false

  @Flag(
    name: .long,
    help: "Only show stations with parsing errors (intended to be used with `--all`)"
  )
  var errorsOnly = false

  private var session: URLSession { .init(configuration: .ephemeral) }

  func run() async throws {
    if format == .xml && !all {
      throw ValidationError("--format xml requires --all")
    }
    try await all ? parseAll() : parsePrompt()
  }

  private func parseAll() async throws {
    if format == .xml {
      let tafs = try await loadTAFsFromXML { raw, error in
        print(raw ?? "unknown")
        print("  Parse error: \(error.localizedDescription)")
        print()
      }
      switch output {
        case .text:
          if !errorsOnly {
            for taf in tafs { printTAF(taf) }
          }
        case .json:
          try printJSON(tafs)
      }
    } else {
      let TAFs = try await loadTAFs(where: standard.covers) { raw, error in
        print(raw)
        print("  Parse error: \(error.localizedDescription)")
        print()
      }
      switch output {
        case .text:
          if !errorsOnly {
            for taf in TAFs.values { printTAF(taf) }
          }
        case .json:
          try printJSON(Array(TAFs.values))
      }
    }
  }

  private func parsePrompt() async throws {
    let airportCodeOrTAF = promptTAF()
    let taf =
      try await airportCodeOrTAF.count == 4
      ? parse(code: airportCodeOrTAF) : parse(raw: airportCodeOrTAF)
    switch output {
      case .text: printTAF(taf)
      case .json: try printJSON(taf)
    }
  }

  private func promptTAF() -> String {
    var airportCodeOrTAF = self.airportCodeOrTAF

    while airportCodeOrTAF == nil || airportCodeOrTAF!.isEmpty {
      print("Enter airport code or TAF: ", terminator: "")
      airportCodeOrTAF = readLine(strippingNewline: true)
    }

    return airportCodeOrTAF!
  }

  private func parse(code: String) async throws -> TAF {
    guard let taf = try await getTAF(airportCode: code) else {
      throw Errors.unknownAirportID(code)
    }
    return taf
  }

  private func parse(raw: String) async throws -> TAF {
    try await TAF.from(string: raw, as: standard)
  }

  private func loadTAFsFromXML(
    errorHandler: (String?, any Swift.Error) -> Void
  ) async throws -> [TAF] {
    logMessage("Loading TAFs from XML…\n")

    let (data, response) = try await session.data(from: TAF_XML_URL)
    guard let response = response as? HTTPURLResponse else {
      throw Errors.badResponse(response)
    }
    guard response.statusCode / 100 == 2 else {
      throw Errors.badStatus(response: response)
    }

    var tafs = [TAF]()
    for await result in TAF.from(xml: data, as: standard) {
      switch result {
        case .success(let taf):
          if standard.covers(stationID: taf.airportID) { tafs.append(taf) }
        case let .failure(error, raw):
          if isFromStandardStation(raw) { errorHandler(raw, error) }
      }
    }
    return tafs
  }

  /// Whether an entry that failed to parse belongs to the standard's stations. One
  /// without any text is reported whatever its station.
  private func isFromStandardStation(_ rawText: String?) -> Bool {
    guard let rawText else { return true }
    let stationID = rawText.split(whereSeparator: \.isWhitespace)
      .first { !["TAF", "AMD", "COR"].contains($0) }
    return stationID.map { standard.covers(stationID: String($0)) } ?? true
  }

  private func loadTAFs(
    where includes: (String) -> Bool,
    errorHandler: ((String, any Swift.Error) throws -> Void)
  ) async throws -> [String: TAF] {
    logMessage("Loading TAFs…\n")

    let (data, response) = try await session.bytes(from: TAF_URL)
    guard let response = response as? HTTPURLResponse else {
      throw Errors.badResponse(response)
    }
    guard response.statusCode / 100 == 2 else {
      throw Errors.badStatus(response: response)
    }

    var TAFs = [String: TAF]()
    for try await line in data.lines {
      let columns = line.split(separator: ",", maxSplits: 2)
      guard columns.count >= 2 else { continue }

      // Column 0: raw_text (quoted), Column 1: station_id
      let stationID = String(columns[1])
      guard includes(stationID) else { continue }

      // Strip quotes from raw_text
      var rawText = String(columns[0])
      if rawText.hasPrefix("\"") { rawText.removeFirst() }
      if rawText.hasSuffix("\"") { rawText.removeLast() }

      do {
        let taf = try await TAF.from(
          string: rawText,
          as: standard,
          source: .aviationWeatherCenter
        )
        TAFs[taf.airportID] = taf
      } catch {
        try errorHandler(rawText, error)
      }
    }

    return TAFs
  }

  private func getTAF(airportCode: String) async throws -> TAF? {
    let TAFs = try await loadTAFs(
      where: { $0 == airportCode },
      errorHandler: { raw, _ in throw Errors.badTAF(raw: raw) }
    )

    return TAFs[airportCode]
  }

  private func printTAF(_ taf: TAF) {
    if errorsOnly { return }

    print("Airport: \(taf.airportID)")
    if raw, let text = taf.text {
      print(text)
    }

    lprint("Issued: \(taf.originDate, format: .dateTime) (\(taf.issuance, format: .issuance))")
    if taf.status != .active {
      print(sentenceCased(TAF.Status.FormatStyle.status.format(taf.status)))
    }
    for group in taf.groups {
      printGroup(group)
    }
    if !taf.temperatures.isEmpty {
      let temps = taf.temperatures.map { TAF.Temperature.FormatStyle.temperature.format($0) }
        .joined(separator: ", ")
      print("Temperature: \(temps)")
    }

    if remarks {
      print()
      printRemarks(taf: taf)
    }

    print()
  }

  private func printGroup(_ group: TAF.Group) {
    lprint("\(group.period, format: .period):")
    if let wind = group.wind {
      lprint("  Wind: \(wind, format: .wind)")
    }
    if let visibility = group.visibility {
      lprint("  Visibility: \(visibility, format: .visibility)")
    }
    if let weathers = group.weather {
      if weathers.isEmpty {
        lprint("  Weather: no significant weather")
      } else {
        lprint("  Weather: \(weathers, format: .list(memberStyle: .weather, type: .and))")
      }
    }
    if !group.conditions.isEmpty {
      lprint(
        "  Conditions: \(group.conditions, format: .list(memberStyle: .condition, type: .and))"
      )
    }
    if let volcanicAsh = group.volcanicAsh {
      lprint("  Volcanic ash: \(volcanicAsh, format: .volcanicAsh)")
    }
    if let windshear = group.windshear {
      lprint("  Windshear: \(windshear, format: .windshear)")
    } else if group.windshearConditions {
      print("  Windshear conditions present")
    }
    if !group.icing.isEmpty {
      let icing = group.icing.map { Icing.FormatStyle.icing.format($0) }.joined(separator: ", ")
      lprint("  Icing: \(icing)")
    }
    if !group.turbulence.isEmpty {
      let turbulence = group.turbulence.map { Turbulence.FormatStyle.turbulence.format($0) }.joined(
        separator: ", "
      )
      lprint("  Turbulence: \(turbulence)")
    }
    if let altimeter = group.altimeter {
      lprint(
        "  Altimeter: \(altimeter.measurement, format: .measurement(width: .abbreviated, usage: .asProvided))"
      )
    }
    if remarks {
      for remark in group.remarks.sorted(using: RemarkComparator()) {
        print("  \(RemarkEntry.FormatStyle.remark().format(remark))")
      }
    }
  }

  private func sentenceCased(_ string: String) -> String {
    string.prefix(1).uppercased() + string.dropFirst()
  }

  private func printRemarks(taf: TAF) {
    for remark in taf.remarks.sorted(using: RemarkComparator()) {
      print(RemarkEntry.FormatStyle.remark().format(remark))
    }
  }

  private func printJSON<T: Encodable>(_ value: T) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    let data = try encoder.encode(value)
    print(String(data: data, encoding: .utf8)!)
  }

  private func lprint(_ str: LocalizedStringResource) {
    print(String(localized: str))
  }

  private func logMessage(_ message: String) {
    FileHandle.standardError.write(Data(message.utf8))
  }
}

enum Errors: Swift.Error {
  case badResponse(_ response: URLResponse)
  case badStatus(response: URLResponse)
  case unknownAirportID(_ ID: String)
  case badTAF(raw: String)
}

extension Errors: LocalizedError {
  public var errorDescription: String? {
    switch self {
      case .badResponse(let response): "Bad response from AWC API: \(response)"
      case .badStatus(let response): "Bad status from AWC API: \(response)"
      case .unknownAirportID(let ID): "Airport ID “\(ID)” was not found"
      case .badTAF(let raw): "Couldn’t parse TAF: \(raw)"
    }
  }

  var failureReason: String? {
    switch self {
      case .badResponse, .badStatus:
        "The AWC API may have changed, or may not be functioning properly."
      case .unknownAirportID: "The airport is not in the AWC TAF database."
      case .badTAF: "Either the TAF is incorrectly formatted, or SwiftMETAR should be fixed."
    }
  }
}
