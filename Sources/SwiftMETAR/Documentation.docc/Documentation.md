# ``SwiftMETAR``

A Swift library that parses aviation routine weather reports (METARs), terminal
aerodrome forecasts (TAFs), and winds and temperatures aloft (FB) products into
Swift data structures useful for machine interpretation.

## Overview

SwiftMETAR is a Swift library that parses aviation routine weather reports
(METARs), terminal aerodrome forecasts (TAFs), and winds and temperatures aloft
(FB) products into Swift data structures useful for machine interpretation.
These products contain weather information of interest to pilots. METARs are
textual hourly observations of current conditions within 5 miles of an airport,
TAFs are textual point forecasts of expected conditions within 5 miles of an
airport over a 24- to 28-hour period, and winds aloft products provide forecast
wind and temperature data at standard altitudes for stations across the US.

SwiftMETAR does not download METAR, TAF, or winds aloft products from the
Internet -- you'll have to do that yourself. Once you have the product -- either
as raw text or as aviationweather.gov cache XML -- SwiftMETAR will parse it into
a ``METAR``, ``TAF``, or ``WindsAloft`` object that you can use to
programmatically work with the weather information.

The design goal of SwiftMETAR is _domain-restricted data as much as possible_.
Wherever possible, SwiftMETAR avoids representing data as open-ended types such
as strings. Instead, enums and other types with small domains are preferred. This
obviously has versatility implications -- namely, SwiftMETAR is more likely to
generate parsing errors for malformed data, especially data that is keyed in by
humans -- but it also results in a library that's more in harmony with the
design goals of the Swift language itself (type safety, compile-time checks,
etc.).

## Reporting standards

Each report is written to a published standard, and SwiftMETAR parses it under
the ``ReportStandard`` you name:

| Standard | METAR | TAF |
| -------- | ----- | --- |
| ``ReportStandard/faa`` | _Federal Meteorological Handbook No. 1_ (FMH-1), _Aviation Weather Handbook_ (FAA-H-8083-28B) | NWS Instruction (NWSI) 10-813, FAA-H-8083-28B; Air Force Manual (AFMAN) 15-124 for military TAFs |
| ``ReportStandard/icao`` | ICAO Doc 10157 (PANS-MET), WMO-No. 306 | ICAO Doc 10157, WMO-No. 306 |
| ``ReportStandard/canada`` | _Manual of Surface Weather Observation Standards_ (MANOBS) | _Manual of Standards and Procedures for Aviation Weather Forecasts_ (MANAIR) |

Parsing is strict. Each standard rejects what it doesn't allow, including groups
that another standard does allow and groups that are out of order, and the report
fails instead of losing or altering part of itself. A missing `METAR`, `SPECI` or
`TAF`, one trailing `=`, and any amount of whitespace are accepted everywhere,
since they belong to how a report was sent rather than to the report.

A report doesn't say which standard it is written to, so choose it from the
country of the station: ``ReportStandard/faa`` for the US and its territories (`K` station IDs,
and most `P` and `TJ` ones) and for US military forecasts, ``ReportStandard/canada`` for Canada (`C`), and
``ReportStandard/icao`` for most other countries. A US military TAF is recognized by its visibility
in meters and is parsed with ``ReportStandard/faa``.

aviationweather.gov rewrites the `COR` of some METARs: `METAR COR EGLL 240720Z`
arrives as `METAR EGLL 240720Z COR`, which ICAO does not allow. Pass
``ReportSource/aviationWeatherCenter`` as the source for text downloaded from there, and the `COR` is
moved back before an ``ReportStandard/icao`` METAR is parsed. The XML parsers do this for you.
The source has no effect on other standards or on TAFs.

Some reports that are common in real data are rejected because no supported
standard allows them:

- NATO color states (`BLU`, `WHT`, and so on) in the body of a METAR.
- Brazilian TAFs with `RMK`, which ICAO TAFs don't have.
- Mexican reports that mix US and international groups, such as statute miles
  with `NOSIG`.
- `INTER` change groups, as in Australian TAFs.

## Installation

SwiftMETAR is a Swift Package Manager project. To use SwiftMETAR, simply add
this project to your `Package.swift` file. Example:

``` swift
// [...]
dependencies: [
    .package(url: "https://github.com/RISCfuture/SwiftMETAR/", branch: "main"),
]
// [...]
```

## Tests

Unit testing is done using the [Swift Testing](https://developer.apple.com/documentation/testing)
framework. Simply test the `SwiftMETAR` target to run tests.

The `DecodeMETAR`, `DecodeTAF`, and `DecodeWindsAloft` targets provide
command-line tools that allow you to decode METARs, TAFs, and winds aloft
products into human-readable text.

## Topics

### Basics

- <doc:GettingStarted>
- ``METAR``
- ``TAF``
- ``Remark``
- <doc:WindsAloft>
- ``WindsAloft``

### Reporting standards

- ``ReportStandard``
- ``ReportSource``
- ``StandardCodedRepresentable``

### Supporting classes

- <doc:WeatherTypes>
- ``Error``
