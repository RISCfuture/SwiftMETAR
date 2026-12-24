# SwiftMETAR: A METAR, TAF, and Winds Aloft parser for Swift

[![CI](https://github.com/RISCfuture/SwiftMETAR/actions/workflows/ci.yml/badge.svg)](https://github.com/RISCfuture/SwiftMETAR/actions/workflows/ci.yml)
[![Documentation](https://github.com/RISCfuture/SwiftMETAR/actions/workflows/doc.yml/badge.svg)](https://riscfuture.github.io/SwiftMETAR/)
[![Swift 6.3+](https://img.shields.io/badge/Swift-6.3+-orange.svg)](https://swift.org)
[![Platforms](https://img.shields.io/badge/Platforms-macOS%20|%20iOS%20|%20tvOS%20|%20watchOS%20|%20visionOS-blue.svg)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

SwiftMETAR is a Swift library that parses aviation routine weather reports (METARs), terminal
aerodrome forecasts (TAFs), and winds and temperatures aloft (FB) products into Swift data
structures useful for machine interpretation. These products contain weather information of
interest to pilots. METARs are textual hourly observations of current conditions within 5 miles
of an airport, TAFs are textual point forecasts of expected conditions within 5 miles of an
airport over a 24- to 28-hour period, and winds aloft products provide forecast wind and
temperature data at standard altitudes for stations across the US.

SwiftMETAR does not download METAR, TAF, or winds aloft products from the Internet -- you'll
have to do that yourself. Once you have the product -- either as raw text or as
aviationweather.gov cache XML -- SwiftMETAR will parse it into a `METAR`, `TAF`, or
`WindsAloft` object that you can use to programmatically work with the weather information.

The design goal of SwiftMETAR is _domain-restricted data as much as possible_. Wherever
possible, SwiftMETAR avoids representing data as open-ended types such as strings.
Instead, enums and other types with small domains are preferred. This obviously has
versatility implications -- namely, SwiftMETAR is more likely to generate parsing errors for
malformed data, especially data that is keyed in by humans -- but it also results in a library
that's more in harmony with the design goals of the Swift language itself (type safety,
compile-time checks, etc.).

## Reporting standards

Each report is written to a published standard, and SwiftMETAR parses it under
the one you name:

| Standard | METAR | TAF |
| -------- | ----- | --- |
| `.faa` | _Federal Meteorological Handbook No. 1_ (FMH-1), _Aviation Weather Handbook_ (FAA-H-8083-28B) | NWS Instruction (NWSI) 10-813, FAA-H-8083-28B; Air Force Manual (AFMAN) 15-124 for military TAFs |
| `.icao` | ICAO Doc 10157 (PANS-MET), WMO-No. 306 | ICAO Doc 10157, WMO-No. 306 |
| `.canada` | _Manual of Surface Weather Observation Standards_ (MANOBS) | _Manual of Standards and Procedures for Aviation Weather Forecasts_ (MANAIR) |

Parsing is strict. Each standard rejects what it doesn't allow, including groups
that another standard does allow and groups that are out of order, and the report
fails instead of losing or altering part of itself. A missing `METAR`, `SPECI` or
`TAF`, one trailing `=`, and any amount of whitespace are accepted everywhere,
since they belong to how a report was sent rather than to the report.

A report doesn't say which standard it is written to, so choose it from the
country of the station: `.faa` for the US and its territories (`K` station IDs,
and most `P` and `TJ` ones) and for US military forecasts, `.canada` for Canada (`C`), and
`.icao` for most other countries. A US military TAF is recognized by its visibility
in meters and is parsed with `.faa`.

aviationweather.gov rewrites the `COR` of some METARs: `METAR COR EGLL 240720Z`
arrives as `METAR EGLL 240720Z COR`, which ICAO does not allow. Pass
`source: .aviationWeatherCenter` for text downloaded from there, and the `COR` is
moved back before an `.icao` METAR is parsed. The XML parsers do this for you.
The source has no effect on other standards or on TAFs.

Some reports that are common in real data are rejected because no supported
standard allows them:

- NATO color states (`BLU`, `WHT`, and so on) in the body of a METAR.
- Brazilian TAFs with `RMK`, which ICAO TAFs don't have.
- Mexican reports that mix US and international groups, such as statute miles
  with `NOSIG`.
- `INTER` change groups, as in Australian TAFs.

## Installation

Online API and tutorial documentation is available at
<https://riscfuture.github.io/SwiftMETAR/documentation/swiftmetar/>

SwiftMETAR is a Swift Package Manager project. To use SwiftMETAR, simply add this
project to your `Package.swift` file. Example:

```swift
// [...]
dependencies: [
    .package(url: "https://github.com/RISCfuture/SwiftMETAR/", branch: "main"),
]
// [...]
```

## Usage

To parse a METAR in String format, simply call `METAR.from` (or `TAF.from` for a TAF) with
the [standard](#reporting-standards) it is written to. You will get back a struct that you
can query for weather information. A group the standard does not allow throws an `Error`;
`Error.unexpectedGroup` names it.

```swift
let observation = try await METAR.from(string: myString, as: .faa)
if let winds = observation.wind {
    switch winds {
        case let .direction(heading, speed, gust):
            switch speed {
                case let .knots(value):
                    print("Winds are \(heading) at \(speed) knots")
                // [...]
            }
        // [...]
    }
}
```

As you can see, many of the fields in a `METAR` (or `TAF`) struct are enums (or even nested
enums as in the case of `Wind`). This is more cumbersome than working with strings but
results in stronger guarantees about the format and integrity of the data.

For more information on how to use the `METAR` and `TAF` struct, see the documentation
comments.

SwiftMETAR prefers `DateComponents` rather than `Date` objects generally, to preserve the
original data (day-hour-minute) rather than generating timestamps. Both `METAR` and `TAF`
have vars allowing you to retrieve these values as `Date`s, but the data is stored as
components.

A `TAF` has a `status`, which tells a forecast from a missing (`NIL`) or cancelled
(`CNL`) one, and `during(_:)` gives the conditions forecast for a particular time.

`METAR`, `TAF` and `TAF.Group` are `Codable`. They are encoded as their standard and
coded text, and decoding parses the text again:

```json
{ "standard": "icao", "text": "METAR EGLL 240720Z AUTO 20006KT CAVOK 09/07 Q1022" }
```

### Parsing from XML

SwiftMETAR can also parse the aviationweather.gov cache XML format
(`metars.cache.xml`, `tafs.cache.xml`). This is useful for bulk-loading
weather data:

```swift
let data = // XML data from aviationweather.gov
for await result in METAR.from(xml: data, as: .faa) {
    guard case let .success(observation) = result else { continue }
    print("\(observation.stationID): \(observation.wind)")
}
```

Each entry is parsed from its raw text, strictly under the standard you give, so entries
written to another standard fail, as do entries without raw text. The last result is a
failure if the XML itself is malformed or cut off.

### Formatting and Localization

See the `METARFormatting` package (which has its own documentation bundle) for
information on how to use SwiftMETAR classes with localization libraries.

## Documentation

Online API documentation and tutorials are available at
<https://riscfuture.github.io/SwiftMETAR/documentation/swiftmetar/>

DocC documentation is available, including tutorials and API documentation. For
Xcode documentation, you can run

```sh
swift package generate-documentation --target SwiftMETAR
```

to generate a docarchive at
`.build/plugins/Swift-DocC/outputs/SwiftMETAR.doccarchive`. You can open this
docarchive file in Xcode for browseable API documentation. Or, within Xcode,
open the SwiftMETAR package in Xcode and choose **Build Documentation** from the
**Product** menu.

To generate documentation for METARFormatting, run

```sh
swift package generate-documentation --target METARFormatting
```

## Tests

Unit testing is done using [Swift Testing](https://developer.apple.com/documentation/testing).
Run `swift test` to run the tests.

The `DecodeMETAR`, `DecodeTAF`, and `DecodeWindsAloft` targets provide
command-line tools that allow you to decode METARs, TAFs, and winds aloft
products into human-readable text. `decode-metar` and `decode-taf` need the standard, as
in `swift run decode-metar --standard icao EGLL`.
