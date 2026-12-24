# Getting Started

A basic tutorial on using SwiftMETAR to parse METAR and TAF products.

## Usage

To parse a METAR in String format, simply call
``METAR/from(string:on:as:source:)`` with the ``ReportStandard`` the METAR is
written to. You will get back a struct that you can query for weather
information:

``` swift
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

Each standard has its own code form, and reports are parsed strictly: a group
that the standard does not allow throws an ``Error``, and
``Error/unexpectedGroup(_:)`` names the first group that has no place in the
report. ``Error/missingGroup(_:)`` names one that the standard requires and the
report lacks. Use ``ReportStandard/faa`` for US stations, ``ReportStandard/canada`` for
Canadian ones, and ``ReportStandard/icao`` for most others. For text from
aviationweather.gov, also pass ``ReportSource/aviationWeatherCenter`` as the
source.

``` swift
do {
    let observation = try await METAR.from(
        string: myString,
        as: .icao,
        source: .aviationWeatherCenter
    )
    print(observation.codedString)
} catch {
    print(error.failureReason ?? error.localizedDescription)
}
```

Parsing TAFs is similar, using ``TAF/from(string:on:as:source:)``:

``` swift
let forecast = try await TAF.from(string: myString, as: .faa)
if case let .cancelled(period) = forecast.status {
    print("Cancelled forecast for \(period)")
}
for group in forecast.groups {
    switch group.period {
        case let .from(from):
            let date = Calendar.current.date(from: from)
            print("From \(date): ", terminator: "")
        // [...]
    }

    switch group.altimeter {
        case let .inHg(value):
            print("\(Float(value)/100) inHg")
        // [...]
    }
}
```

As you can see, many of the fields in a ``METAR`` (or ``TAF``) struct are enums
(or even nested enums as in the case of ``Wind``). This is more cumbersome than
working with strings but results in stronger guarantees about the format and
integrity of the data.

For more information on how to use the ``METAR`` and ``TAF`` struct, see the
documentation comments.

SwiftMETAR prefers `DateComponents` rather than `Date` objects generally, to
preserve the original data (day-hour-minute) rather than generating timestamps.
Both ``METAR`` and ``TAF`` have vars allowing you to retrieve these values as
`Date`s, but the data is stored as components.

A missing (`NIL`) or cancelled (`CNL`) TAF has no ``TAF/groups``; its
``TAF/status-swift.property`` tells which it is. ``TAF/during(_:)`` combines the
groups that apply at a particular time.

### Storing reports

``METAR``, ``TAF``, and ``TAF/Group`` are `Codable` through
``StandardCodedRepresentable``. They are encoded as their ``ReportStandard`` and
their ``StandardCodedRepresentable/codedString``, which is parsed again when
decoding:

``` swift
let data = try JSONEncoder().encode(observation)
let decoded = try JSONDecoder().decode(METAR.self, from: data)
```

Dates in the decoded report are resolved against the current date, since the
coded text only has the day and time.

### Parsing from XML

If you are working with the aviationweather.gov bulk cache XML files
(`metars.cache.xml.gz` or `tafs.cache.xml.gz`), you can parse them
directly. The XML parser returns an `AsyncStream` of ``XMLParseResult``
values, allowing you to handle parse errors for individual entries. Unlike
the standard `Result`, a failed entry also carries the raw METAR/TAF string
(when available):

``` swift
let data = try Data(contentsOf: metarsCacheURL)
for await result in METAR.from(xml: data, as: .faa) {
    switch result {
        case .success(let observation):
            print("\(observation.stationID): \(observation.wind)")
        case .failure(let error, let rawText):
            print("Parse error: \(error) (raw: \(rawText ?? "n/a"))")
    }
}
```

Each entry is parsed from its raw text, strictly under the standard you give. The
files have reports from all over the world, so entries written to another
standard fail, as do entries without raw text. Dates resolve against the time in
the entry. The last result is a failure if the XML itself is malformed or cut off.
