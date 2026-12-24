# Usage

How to use METARFormatting to do locale-aware formatting of your SwiftMETAR types.

## Examples

Each example formats a value that a report may not have, so it unwraps it first.

`FormatStyle` implementations can be used directly as interpolations in calls to
`String(localized:)`:

```swift
func describeWinds(_ metar: METAR) -> String? {
  guard let wind = metar.wind else { return nil }
  return String(localized: "Winds are \(wind, format: .wind)")
}
```

If you need more customization, the class functions can generally be called with
additional parameters:

```swift
String(localized: "Winds are \(wind, format: .wind(speedFormat: .measurement(width: .wide)))")
```

If you do not need the interpolation features of `String(localized:)`, you can
also use these formatters directly:

```swift
let formatter: Wind.FormatStyle = .wind
formatter.format(wind)
```

Remarks also have a formatter. You can format a `Remark` to print it in plain
English:

```swift
for entry in metar.remarks {
  let formatter: Remark.FormatStyle = .remark
  print(formatter.format(entry.remark))
}
```
