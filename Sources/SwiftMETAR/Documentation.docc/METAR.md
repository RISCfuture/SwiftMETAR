# ``SwiftMETAR/METAR``

## Topics

### Parsing

- ``from(string:on:as:source:)``
- ``init(coded:as:)``
- ``from(xml:as:)``

### Properties

- ``standard``
- ``text``
- ``codedString``
- ``calendarDate``
- ``date``

### Issuer

- ``issuance-swift.property``
- ``stationID``
- ``observer-swift.property``
- ``isCorrected``
- ``correctionLetter``
- ``isMissing``

### Conditions

- ``wind``
- ``visibility``
- ``minimumVisibility``
- ``runwayVisibility``
- ``weather``
- ``conditions``
- ``temperature``
- ``temperatureMeasurement``
- ``isTemperatureMinusZero``
- ``dewpoint``
- ``dewpointMeasurement``
- ``isDewpointMinusZero``
- ``altimeter``

### Supplementary Information

- ``recentWeather``
- ``runwayWindshear-swift.property``
- ``seaSurface-swift.property``
- ``runwayStates``

### Trend

- ``trends``

### Remarks

- ``remarks``
- ``remarksString``

### Associated Types

- ``Issuance-swift.enum``
- ``Observer-swift.enum``
- ``RunwayWindshear-swift.enum``
- ``SeaSurface-swift.struct``
- ``RunwayState``
- ``Trend-swift.enum``
