# Change Log

## [6.0.0] - 2026-12-24

METARs and TAFs are parsed strictly, under the FAA, ICAO or Canadian standard that
the caller names.

### Migrating from 5.x

- Name the standard when parsing: `METAR.from(string: text, as: .faa)`,
  `TAF.from(xml: data, as: .icao)`, `METAR(coded: text, as: .canada)`. There is no
  default. Choose it from the country of the station, and pass
  `source: .aviationWeatherCenter` for text from aviationweather.gov.
- Remove `lenientRemarks`. Text that has no place in a report now throws, and
  `Error.unexpectedGroup(_:)` names it. Reports that 5.x accepted can fail, such
  as a US METAR with `NOSIG` before `RMK` or with `AUTO COR`, or a TAF with `RMK`
  outside Canada.
- Handle the new cases of `Error`, `Wind`, `Wind.Speed` and `Condition` in
  exhaustive switches, and `TAF.status` for forecasts that have no `groups`.
- Unwrap `METAR.weather` and `METAR.recentWeather` to tell weather that was not
  observed (`nil`) from no weather (empty). In `TAF.Group.weather`, `nil` means
  the group doesn't mention weather and empty means `NSW`.
- Reports encoded as JSON by 5.x don't decode. Parse their coded strings again
  with a standard, and encode the results.
- Write `.calm()` where you create or compare a calm `Wind`. `case .calm:` still
  matches it.
- Replace `observer == .corrected` with `isCorrected`, and remove uses of
  `colorState` and `Wind.Speed.kph`.

### Added

- METARs and TAFs are parsed under a published standard, `ReportStandard`: `.faa`
  (US), `.icao` (most of the world) or `.canada`. `standard` on `METAR`, `TAF` and
  `TAF.Group` tells which.
- `StandardCodedRepresentable`, the protocol for reports that are parsed and
  written under a standard, to which `METAR`, `TAF` and `TAF.Group` conform.
- `ReportSource.aviationWeatherCenter` parses ICAO METARs from
  aviationweather.gov, which moves `COR` from before the station to after the
  time.
- `METAR.isMissing` for a `NIL` METAR, `METAR.correctionLetter` for Canadian
  corrections (`CCA`), and `METAR.minimumVisibility` for the lowest visibility and
  its direction (`6000 2000N`), as a `DirectionalVisibility`.
- Winds with a missing direction or speed (`///05KT`, `240//KT`, `/////KT`) and
  speeds above the reportable maximum (`P99KT`, `P49MPS`), with
  `Wind.Direction`, `Wind.Speed.Unit`, `Wind.Speed.unit` and
  `Wind.Speed.isLowerBound`.
- `R20/////` runway visual ranges, `R12/P6000FT/U` tendencies and `WS RWY16` wind
  shear.
- `TAF.status` for a missing (`NIL`) or cancelled (`CNL`) forecast.
- `METARFormatting` format styles for `ReportStandard`, `TAF.Status` and
  `DirectionalVisibility`.
- `TAF.Group.volcanicAsh` for the ash layers of military TAFs (`VA100200`), with a
  formatter.
- `isTemperatureMinusZero` and `isDewpointMinusZero` on `METAR`,
  `isTemperatureMinusZero` on `METAR.SeaSurface` and `isMinusZero` on
  `TAF.Temperature` tell `M00`, just below zero, from `00`.
- A US forecast can have cumulonimbus in a vertical visibility (`VV004CB`), and spray
  (`PY`).
- `Condition.clearBelow(_:)` for the `CLR BLO 250` of Canadian automated stations.
- `Condition.FormatStyle.standard`, which tells whether `CLR` means clear below 12,000 feet
  (US) or 25,000 feet (Canada).
- **BREAKING:** `Error.unexpectedGroup(_:)` names the first group that has no
  place in a report.
- **BREAKING:** `Error.missingGroup(_:)` names a group that the standard requires. An
  ICAO METAR needs wind, visibility, clouds, temperature and pressure, with slashes for
  what was not observed. The initial forecast and `FM` groups of a TAF need wind and
  visibility.

### Changed

- **BREAKING:** `decode-metar` and `decode-taf` require `--standard faa|icao|canada`.
  With `--all`, they decode the stations that use that standard, not only those
  starting with `K`.
- **BREAKING:** `METAR.from(string:on:as:source:)` and `METAR.init(coded:as:)`
  require a standard and accept only its forms. Out-of-order groups, `M` for a
  missing group, and groups of another standard throw. `lenientRemarks` is gone.
- **BREAKING:** `TAF.from(string:on:as:source:)`, `TAF.init(coded:as:)` and
  `TAF.Group.init(coded:as:)` require a standard and accept only its forms. US
  forecasts have an NWS form and a military one, which cannot be mixed. Text that no
  form has a place for throws instead of becoming a group remark.
- **BREAKING:** `METAR.from(xml:as:)` and `TAF.from(xml:as:)` require a standard and
  parse the raw text of each entry, so they give everything that text has, and
  nothing from the other elements of the entry. An entry without raw text fails
  with `badFormat`.
- **BREAKING:** `METAR`, `TAF` and `TAF.Group` encode as
  `{"standard": "icao", "text": "METAR …"}` instead of as a bare string, which no
  longer decodes.
- **BREAKING:** `TAF.originCalendarDate` and `TAF.originDate` are not optional. A TAF
  without its time of issue throws.
- **BREAKING:** `Condition.indefinite` has a second associated value, `type`.
- **BREAKING:** `METAR`, `TAF` and `TAF.Group` no longer conform to
  `CodedRepresentable`.
- `METAR.codedString`, `TAF.codedString` and `TAF.Group.codedString` write each
  report in the order and spelling of its standard.
- **BREAKING:** Military TAF altimeter settings are only accepted in inches
  (`QNH2992INS`), not in hectopascals (`QNH1013HPA`).
- **BREAKING:** An unobserved runway state needs all six slashes after the runway
  (`R33///////`); one with five is rejected.
- `TAF.codedString` writes the temperatures of an ICAO forecast before its changes, and
  `RMK` only in Canadian forecasts.
- **BREAKING:** The remarks of an ICAO METAR are one `.unknown` remark instead of
  being decoded with US rules.
- **BREAKING:** `METAR.recentWeather` is optional: `nil` means it could not be
  observed (`RE//`).
- **BREAKING:** `Wind` has the new cases `unknownDirection` and `unknownSpeed`, and
  `Wind.Speed` has `aboveKnots` and `aboveMPS`.
- **BREAKING:** Coded component types accept only spellings some standard allows.
  Runway visual ranges are written with four digits (`R01L/0600FT`), and metric
  ones cannot be a range.
- **BREAKING:** `Wind.calm` has an associated value, `unit`, which defaults to
  knots. Calm winds are equal whatever their unit.
- **BREAKING:** `10SM` in a Canadian METAR is exactly 10 miles (`.equal`), since
  greater distances are reported there. In a US METAR it is still at least 10, and so it
  is in a `Visibility` that is coded or encoded on its own, which has no standard.
- **BREAKING:** `Wind.variable` has a third associated value, `gust`.
- **BREAKING:** `Weather.phenomena` is an array in reported order, dominant type
  first, instead of a set. `-SNRA` and `-RASN` are different values, and each is
  written back as it was reported.
- **BREAKING:** `METAR.weather` is `nil` for weather that could not be observed
  (`//`), which `codedString` writes back, and empty when no weather was
  reported.
- **BREAKING:** `NCD` parses as the new `Condition.noCloudDetected` instead of
  `.clear`, which is now only `CLR`.
- **BREAKING:** Cloud groups with unobserved parts are kept instead of skipped.
  The heights in `Condition` are optional (`FEW///`, `VV///`),
  `Condition.unknownAmount(_:type:)` is a layer without an amount (`///015`,
  `//////CB`), and `CeilingType.notObserved` is an unobserved cloud type
  (`OVC009///`, previously a `nil` type).
- **BREAKING:** A `////` visibility parses as `Visibility.notRecorded` instead of
  `nil`, and is written as `////` instead of `////SM`.
- **BREAKING:** TAF probabilities are `TAF.Group.Period.Probability` (`.thirty` or
  `.forty`) instead of `UInt8`, and `Period.temporary` has a second associated
  value, `probability`. Other `PROB` values throw `invalidPeriod`.
- **BREAKING:** `TAF.Group.weather` is `nil` when the group does not mention
  weather, and empty for `NSW`, which `codedString` writes back.
- **BREAKING:** `CAVOK` in a TAF is `conditions == [.cavok]`, as in a METAR, and is
  written back as `CAVOK`. It is no longer accepted as a coded `Visibility`.
- **BREAKING:** `TAF.during(_:)` keeps the conditions of a `BECMG` group after its
  period ends, until an `FM` group replaces them or another `BECMG` group changes
  them. `TEMPO` and `PROB` groups apply on top of them. In US military forecasts, wind
  shear ends with the next `BECMG` group.
- **BREAKING:** `TAF.Temperature.type` is not optional.
- **BREAKING:** Hour 24 is only accepted at the end of a TAF period. `2424/2524` and
  `FM242400` throw `invalidPeriod`; they are written `2500/2524` and `FM250000`.
- **BREAKING:** A coded `Windshear` is a height, a direction and a speed in knots, as every
  standard writes it. Gusts, `VRB`, `MPS` and slashes throw `invalidWindshear`.
- **BREAKING:** Only a coded `Visibility` in feet can be a range. `1000V2000` and
  `10SMV1/2SM` throw `invalidVisibility`.
- **BREAKING:** `Wind.Speed.init(coded:)` requires two digits, or three for 100 and above.
  `Wind.init(coded:)` rejects a range of directions beyond 360 degrees.
- `METAR.from(xml:as:)` and `TAF.from(xml:as:)` end with a failure if the XML is malformed
  or cut off, instead of ending as if it were whole.
- `TAF.Group.Period.init(coded:)` and `TAF.Group.init(coded:as:)` resolve dates to the
  month that puts them closest to the current date, instead of the current month.

### Removed

- **BREAKING:** `Weather.Intensity.vicinityLight` and `.vicinityHeavy`. No standard
  allows an intensity with `VC`.
- **BREAKING:** `Visibility.Value.statuteMilesDecimal`, which only XML parsing used.
- **BREAKING:** `METAR.ColorState`, its formatter, `METAR.colorState` and
  `METAR.Trend.Forecast.colorState`. Color states are not part of any of the
  standards.
- **BREAKING:** `lenientRemarks`.
- **BREAKING:** `METAR.Observer.corrected`; use `METAR.isCorrected`.
- **BREAKING:** `Wind.Speed.kph`, and the `KPH` and `KTS` spellings.

### Fixed

- `TAF.during(_:)` includes icing, turbulence, volcanic ash, `WSCONDS` and altimeter
  settings.
- `TAF.covers(_:)` no longer traps on a TAF that doesn't start with a valid period.
- Dates in a TAF that crosses the end of a month or year resolve to the right month. `FM`
  groups, periods, temperatures and `NEXT`, `NO AMDS AFT` and `WND … AFT` remarks that
  began on the 1st used to resolve to the start of the month of issue, and those of a
  decoded TAF could throw `invalidPeriod` when the current month had another length.
- `NEXT`, `NO AMDS AFT` and `WND … AFT` remarks resolve against the date of the report
  instead of the current date.
- Reports issued at 00:00Z on the 1st resolve to that month instead of the next one, and
  remark times at the start of an hour or day (`RAB00`) to that hour or day.
- Winds aloft that are valid in the month after they were issued resolve to that month.
- The partial weather descriptor is coded `PR`, so `PRFG` (partial fog) parses as
  `Weather.Descriptor.partial` instead of failing the report. The nonexistent
  `PA` code is no longer accepted.
- Gusts on variable winds (`VRB20G35KT`) are kept, written back by `codedString`
  and formatted, including in aviationweather.gov XML.
- Two variable winds without a heading range are only equal if their speeds are.
- `VCSH` parses as showers in the vicinity with no `phenomena`, rather than as
  showers of rain, and is written back as `VCSH`.
- Weather followed by `//` or `NSW`, and cloud layers followed by `SKC`, `CLR`,
  `NCD` or `NSC`, are rejected; the groups before them used to be dropped.
- `Visibility.codedString` writes `10SM`, `9999` and four-digit metres (`0800`),
  rather than `P10SM`, `P9999` and `800`.
- ICAO TAFs with `PROB30 TEMPO` or `PROB40 TEMPO` groups parse instead of
  throwing `invalidPeriod`.
- `TAF.during(_:)` lets `NSW` and `CAVOK` clear earlier weather.
- A TAF period that ends at midnight is written as hour 24 of the day before
  (`2406/2424`), and one that ends at hour 24 in the next month (`3118/0124`)
  parses instead of throwing `invalidPeriod`.
- A TAF period that ends before it starts always throws `invalidPeriod`. Unless it
  ended at hour 24, it used to be extended into the next month, so
  `TEMPO 2321/2302` lasted 29 days.
- Temperatures and dew points just below zero are written back as `M00` instead of
  `00`.
- `00000MPS` parses as `Wind.calm` and is written back in meters per second.
- A trend until midnight is written back as `TL2400` instead of `TL0000`, which is no
  longer accepted.
- A runway friction coefficient of 0 (`R24/110500`) is accepted.
- The change in a `Remark.pressureTendency` is positive for characteristic 0 and
  negative for 5, instead of the reverse.
- Times in peak wind, wind shift, precipitation, thunderstorm and tornado remarks
  resolve to the last such time as of the report, rather than to later in the same
  day or hour. A correction time after midnight resolves to the day after the report.
- A remark with an impossible value (`PK WND 28045/99`, `TSB2561`) is `.unknown` instead of
  failing the report.
- A report issued on a day that the reference month does not have, such as the 31st when it
  is read on the 1st of November, resolves to the closest month that has it.
- Wind shear above 65,500 feet (`WS999/24040KT`), digits of other scripts (`A29٩2`) and
  remarks with very long numbers no longer crash.
- `Weather.init(coded:)` accepts weather that only forecasts can have (`FZSG`), and
  `Visibility.Value.init(coded:)` accepts `10SM` and `9999`.
- `METARFormatting` describes `TCU` as towering cumulus instead of towering cumulonimbus, and
  says when no part of a runway state was observed (`R24///////`).
- A maintenance remark (`$`) between two words no longer joins them.
- A word that only starts like a temperature and dewpoint remark (`T00041249METAR`) is
  `.unknown` as a whole, instead of a temperature with a missing dewpoint and the rest.
- Remarks with several directions keep all of them. Those after a `+`, a `/` or a range
  were dropped (`VIRGA E+NW`, `TCU S/SW`, `LTG DSNT E-SE AND W`), and a range that starts
  or ends with `ALQDS` crashed.
- A visibility with a fraction that is not less than one or not in lowest terms (`3/2SM`,
  `2/4SM`) is rejected instead of being written back as another one.
- A visibility or hailstone size remark with a fraction that is not less than one
  (`VIS E 11/2`) is `.unknown` instead of 5½ miles.
- A sea-surface report with an unobserved wave height is written back as
  `W12/H///`, so it remains a wave height.

## [5.1.1] - 2026-12-15

### Fixed

- TAF temperature groups (`TX`/`TN`) followed by another token are no longer
  dropped, and that token is parsed in place rather than taken as a remark: in
  `TX33/1506Z TN24/1521Z TEMPO 1506/1512`, both temperatures are kept and the
  `TEMPO` group is a temporary change, not a plain range (#26).
- Temperatures on both sides of a change group are all kept, and temperature
  tokens are not included in the next group's `text`.
- A TAF ending in `TEMPO`, `BECMG` or `PROBnn` without a period throws
  `invalidPeriod` instead of crashing.

## [5.1.0] - 2026-12-13

### Added

- ICAO trend forecasts are parsed into `METAR.trends`: `NOSIG`, `BECMG` and
  `TEMPO` groups with `FM`/`TL`/`AT` times, wind, visibility, weather,
  conditions (including `CAVOK`) and colour state (#16).
- ICAO supplementary information after the QNH is parsed into
  `METAR.recentWeather` (`RERA`), `METAR.runwayWindshear` (`WS R21`,
  `WS ALL RWY`), `METAR.seaSurface` (`W15/S2`, `W12/H75`), `METAR.runwayStates`
  (`R22/690323`, `R24L/CLRD62`, `R/SNOCLO`) and `METAR.colorState` (NATO colour
  states such as `BLU` or `BLACKWHT`).
- `METAR.isCorrected` reports whether a METAR or SPECI is a correction (`COR`),
  independent of `AUTO`. `COR` is accepted after the report type
  (`METAR COR EGLL …`) and after the time, alone or with `AUTO` in either order
  (#15).
- `RunwayVisibility.tendency` holds the past tendency (`U`, `D`, `N`) at the end
  of an ICAO runway visual range group (`R12/1100U`).
- `METARFormatting` format styles for `METAR.Trend`, `METAR.RunwayWindshear`,
  `METAR.SeaSurface`, `METAR.RunwayState` and `METAR.ColorState`, and
  `decode-metar` prints the new fields.

### Changed

- A `NOSIG` in the body of a METAR (before `RMK`) is a trend, never a remark, in
  both strict and lenient modes. `Remark.nosig` is still produced for `NOSIG`
  written after `RMK`.
- `METAR.codedString` writes `COR` before `AUTO` after the timestamp, and the new
  supplementary and trend groups between the altimeter and `RMK`.
- `RunwayVisibility.codedString` writes metric values in the ICAO form: four
  zero-padded digits with no unit (`R17L/0800`, was `R17L/800M`). Values in feet
  keep the `FT` suffix.

### Deprecated

- `METAR.Observer.corrected`: use `METAR.isCorrected`. The parser no longer
  produces this case.

### Fixed

- METARs with both `COR` and `AUTO` no longer fail to parse (#15), and the AUTO
  flag is no longer lost on corrected reports from aviationweather.gov XML.
- ICAO METARs with a trend forecast or supplementary groups after the altimeter
  no longer fail with `badFormat` in strict mode (#16), and lenient parsing no
  longer misreads `TEMPO`/`BECMG` contents as remarks.
- ICAO runway visual range groups without a unit (`R26/0800`, `R14L/P2000`,
  `R10/M0050`) parse as metres instead of rejecting the whole METAR.
- Unobserved-data slash groups from automated stations no longer fail the
  METAR. A cloud layer whose type could not be observed (`FEW020///`) parses with
  a `nil` type; cloud groups without an amount or height (`//////`, `///015`,
  `FEW///`, `VV///`, `///CB`) are skipped; and a `////` visibility parses as
  `nil`.

## [5.0.0] - 2026-10-28

### Changed

- **BREAKING:** `CodedRepresentable.init(coded:)` requires `throws(Error)`, so
  a type outside the package that conforms with an untyped `throws`
  initializer must declare `throws(SwiftMETAR.Error)` instead.
- Every throwing API now declares its error type: `throws(Error)` replaces
  untyped `throws` across the parsers and on public entry points such as
  `METAR.from(string:on:)`, `TAF.from(string:on:)`, and
  `CodedRepresentable.init(coded:)`. Callers need no changes — `catch` blocks
  that matched `SwiftMETAR.Error` keep working, and exhaustive `catch` over the
  enum's cases is now possible without a fallback clause.
- Case-set regexes (`Weather.Phenomenon`, `Remark.Coverage`, and the other
  `RawRepresentable` code sets) are built with RegexBuilder and cached per type
  instead of being assembled as a pattern string and recompiled on every access.
- ISO 8601 timestamps in aviationweather.gov XML are parsed with
  `Date.ISO8601FormatStyle` rather than `ISO8601DateFormatter`.

### Security

- Strict memory safety (SE-0458) is enabled across every target.

## [4.1.0] - 2026-09-14

### Changed

- Swift 6.3 is now the minimum toolchain; the manifest declares
  `swift-tools-version: 6.3`, so Swift 6.0 through 6.2 can no longer resolve the
  package. The supported language modes are unchanged, so consumers can still
  build in Swift 5 or Swift 6 mode.
- Raised dependency floors: swift-numberkit 2.6.1, swift-argument-parser 1.8.2,
  swift-docc-plugin 1.5.0, and BuildableMacro 1.1.0.

### Fixed

- Compass directions in remarks were mis-parsed, intermittently, and differently
  in every process. The direction pattern was built by joining the keys of a
  `Dictionary`, whose order is unspecified and which Swift seeds per process, and
  regex alternation matches leftmost-first — so wherever a one-letter
  abbreviation landed ahead of a two-letter one it prefixes, the longer
  abbreviation could never match its second letter: `SE` parsed as `.south`, `NE`
  as `.north`. Sampling that join across processes found every run producing a
  different order and every order containing at least one such shadowing pair, so
  some direction was always being read wrong — only which one varied from run to
  run. Alternatives are now ordered longest-first, which both removes the
  shadowing and makes the pattern deterministic. This affected every remark that
  carries a direction, including lightning (`LTG DSNT NE`), thunderstorm
  location, sector visibility, observed precipitation, significant clouds, and
  tornadic activity.

## [4.0.0] - 2026-08-19

### Changed

- **Breaking:** weather types now serialize through `Codable` as their coded
  METAR/TAF text rather than structured JSON. Each converted type conforms to the
  new `CodedRepresentable` protocol — exposing a canonical `codedString` and an
  `init(coded:)` — and encodes/decodes as a single coded string. A `Wind` becomes
  `"03015KT"`, a `Weather` `"+TSRA"`, an `Altimeter` `"A2992"`, a `TAF.Group` its
  coded group, and a `METAR`/`TAF` its full flat coded report. This composes, so
  `Codable` can serialize a whole report or any subcomponent through one
  mechanism. JSON archives produced by 3.x will no longer decode.
- Converted types: `Wind`, `Wind.Speed`, `Visibility` (and `Visibility.Value`),
  `Weather`, `Condition`, `Altimeter`, `Windshear`, `RunwayVisibility`, `Icing`,
  `Turbulence`, `WindsAloftEntry`, `WindsAloft`, `TAF.Group.Period`, `TAF.Group`,
  `TAF`, `METAR`, and every `Remark` case (e.g. `Remark.seaLevelPressure` becomes
  `"SLP132"`, `Remark.peakWinds` becomes `"PK WND 28045/1547"`). Within a full
  `METAR`/`TAF`, remarks are still preserved verbatim via the report's remarks
  text; a standalone `Remark` now also encodes as its coded string. `WindsAloft`
  encodes as the raw bulletin text when present, regenerating a re-parseable
  fixed-width bulletin otherwise. Some coded forms are canonical rather than
  byte-identical (direction sets, missing-value sentinels, and remark date/period
  fields resolved from context re-encode to one canonical spelling).
- **Breaking:** `WindsAloftEntry.lightAndVariable` now carries the temperature
  reported at its altitude: `case lightAndVariable(temperature: Int8?)`. Pattern
  matches that bind the case or compare it with `==` must be updated;
  `temperatureMeasurement` now returns a value for a light and variable entry
  that reports one.

### Added

- `CodedRepresentable` protocol providing single-value coded-string `Codable`,
  plus `codedString` and `init(coded:)` on all converted types.
- A synchronous decode path for `METAR`/`TAF`/`TAF.Group` (used by `Codable`)
  that leaves the async `from(string:)` parsers unchanged. Parser regexes are
  shared as `static let` storage (compiled once) so neither path recompiles them.

### Fixed

- The winds aloft `FOR USE` period, which is given only as times of day, was
  resolved by searching forward from the start of the valid day, so it could
  never begin before that day: `VALID 130000Z FOR USE 2100-0600Z` resolved to
  132100Z–140600Z instead of 122100Z–130600Z. The period is now anchored at or
  before the product's valid time (NWS TIN 05-54). This also corrects a `FOR
  USE` period ending at `0000` landing a day late, which stretched the 06Z
  bulletin's `FOR USE 1500-0000Z` into a 33-hour interval; the resulting
  interval can no longer be empty or inverted.
- Requesting a single region from the AWC data API returns the bulletin with its
  WMO header line replaced by a notice naming the source bulletin (e.g.
  `(Extracted from FBUS33 KWNO 121359)`). The header parser rejected that line,
  so every regional request failed with “Couldn't parse Winds Aloft product.”
- A light and variable winds aloft group carrying a temperature (`9900-10`)
  decoded as a 990° wind at 0 knots. The `9900` indicator is a prefix, not a
  whole group — temperatures are reported at every altitude above 3,000 ft — but
  it was matched against the entire group, so those forms fell through to the
  wind formats. The whole-group match on `990000` had also been discarding its
  temperature.
- Winds aloft direction figures outside 00–36 and the 51–86 high-wind range now
  throw `Error.invalidWindsAloftGroup` instead of decoding to impossible
  directions (e.g. `9912` as 990°).

## [3.2.1] - 2026-07-15

### Fixed

- `Altimeter` encoded the inHg discriminator as `"inHq"` while decoding `"inHg"`,
  so inHg altimeters could not round-trip through `Codable`.
- `Remark.heightMeasurement` returned `nil` for a `variableSkyCondition` remark
  even though its ceiling height was documented as available; it now surfaces
  that height when the remark carries one.
- `Remark.Direction.RangeFormatStyle` collapsed a lone direction (e.g. `LTG DSNT
  NE`) to “all quadrants”; only a set containing all eight compass points now
  does so.
- `Remark.Direction.RangeFormatStyle` produced fragmented direction output (e.g.
  “north, east, and northeast” instead of “north through east”) because
  consolidation depended on `Set` iteration order; points are now sorted
  clockwise from north before merging.

## [3.2.0] - 2026-07-06

### Added

- Linux support for the core `SwiftMETAR` library and the `decode-winds-aloft`
  CLI. Conditional `FoundationNetworking`/`FoundationXML` imports and a
  `String(localized:)` shim cover the platform gaps. The `METARFormatting`
  module and the `decode-metar`/`decode-taf` CLIs remain Apple-only, as they
  rely on `Measurement.FormatStyle`, which open-source Foundation does not
  provide; all targets still build on Apple platforms.

## [3.1.0] - 2026-06-26

### Changed

- Adopted Swift's Approachable Concurrency upcoming-feature flags
  (`NonisolatedNonsendingByDefault` and `InferIsolatedConformances`),
  aligning the package's async execution semantics with modern Swift 6
  defaults. No public API signatures changed: the async `from(string:)`
  parsers and the `from(xml:)` `AsyncStream` producers behave the same
  from a caller's perspective.
- Dropped the now-redundant `@preconcurrency` qualifier from
  `import RegexBuilder` across all parser files. Sendability of the
  cached, actor-confined compiled regexes is still provided by the
  package's `Regex: @retroactive @unchecked Sendable` conformance, which
  is retained until the standard library conforms `Regex` to `Sendable`
  itself.

## [3.0.1] - 2026-05-14

### Changed

- Pinned `BuildableMacro` dependency to tagged version `1.0.0` instead of
  `main` branch, so SwiftMETAR can be consumed as a stable-versioned
  dependency.

## [3.0.0] - 2026-03-20

### Added

- XML parsing for METARs and TAFs from aviationweather.gov cache files.
  - `METAR.from(xml:)` and `TAF.from(xml:)` return `AsyncStream<Result<..., Error>>`
    for resilient batch parsing with per-entry error handling.
- Winds aloft parsing.

### Changed

- CLI tools (`decode-metar`, `decode-taf`) now support `--format xml` and
  `--output json` options.
- Log messages in CLI tools now go to stderr to keep JSON output clean.
- Updated to Swift 6.2.
- Added swift-format for code formatting.

### Fixed

- Fixed CSV parsing for updated aviationweather.gov format (quoted raw text,
  separate station_id column).
- Fixed handling of TAF periods where the end date comes before the start date
  (e.g., crossing month boundaries).

## [2.0.1] - 2025-08-20

### Fixed

- Better handling of pressure tendency remarks ("5 group").
  - Pressure change value is negated for downwards trends.
  - Localized string fixed to indicate pressure value is a change.

## [2.0.0] - 2025-01-18

This version introduces Swift 6 language support and concurrency mode.

### Added

- Swift 6 language support and concurrency mode.
  - `METAR`, `TAF`, and associated objects all now `Sendable`.
  - `parse` functions are now `async`.
- Adds `METARFormatting` library for locale-aware METAR and TAF formatting.
  - Adds DecodeMETAR and DecodeTAF CLI tools to demonstrate formatting library.
  - Adds documentation for METARFormatting.
- `Group` now includes the raw text as `text`.

### Changed

- `NSLocalizedString` usages removed in favor of xcstrings catalogs and
  `String(localized:)`
- Added `Visibility.notRecorded` case to differentiate "VSNO" from "M".
- Minimum OS versions advanced.
- Added some utility functions to `Weather` and `Remark`.
- Made `Remark.Urgency` sortable.

### Fixed

- More lenient parsing of direction ranges.
- Removed unused `Error` case.
- Fixed handling of TAF periods that cross month boundaries.
- Documentation fixes.

### Internal Changes

- Uses new `RegexBuilder` API instead of `NSRegularExpression`.
  - `METAR`, `TAF`, and `Remark` parsers are now actors.

### Removed

- Removes METARGauntlet as the functionality is now included in the new CLI
  tools.

## [1.0.0] - 2024-04-03

Initial release.
