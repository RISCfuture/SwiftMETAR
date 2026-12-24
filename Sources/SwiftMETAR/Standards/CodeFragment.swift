import RegexBuilder

/**
 Pieces of the code forms that the standards share, for building
 ``GroupPattern``s. They are computed so that each one is built inside the
 pattern that uses it, under `LockedRegex`'s construction lock.
 */
enum CodeFragment {

  /// A direction in degrees, `000` through `360`.
  static var direction: Regex<Substring> { #/(?:[0-2][0-9]{2}|3[0-5][0-9]|360)/# }

  /// A wind speed: two digits, or three when it is 100 or more.
  static var speed: Regex<Substring> { #/(?:[1-9][0-9]{2}|[0-9]{2})/# }

  /// The extremes of a varying wind direction (`180V250`).
  static var directionRange: Regex<Substring> {
    Regex {
      direction
      "V"
      direction
    }
  }

  /// A runway designator, `01` through `36` with an optional side.
  static var runway: Regex<Substring> { #/(?:0[1-9]|[12][0-9]|3[0-6])[LCR]?/# }

  /// A time of day, `0000` through `2359`.
  static var timeOfDay: Regex<Substring> { #/(?:[01][0-9]|2[0-3])[0-5][0-9]/# }

  /// A temperature in whole degrees Celsius, with `M` for minus.
  static var temperature: Regex<Substring> { #/M?[0-9]{2}/# }

  /// A visibility of a whole number of statute miles, without its unit.
  static var wholeMiles: Regex<Substring> { #/(?:0|[1-9][0-9]{0,2})/# }

  /// The whole part of a mixed number of statute miles, with the space after it.
  static var wholeMilesBeforeFraction: Regex<Substring> { #/[1-9][0-9]? /# }

  /// A half, or an odd number of quarters or eighths of a statute mile, without its unit.
  static var fractionOfMile: Regex<Substring> { #/(?:1/2|[13]/4|[1357]/8)/# }

  /// A runway visual range in feet with its unit, or the range it varies in.
  static var runwayVisualRangeInFeet: Regex<Substring> {
    #/[MP]?[0-9]{4}(?:V[MP]?[0-9]{4})?FT/#
  }

  /// Surface winds in knots, all of whose parts were observed.
  static var windInKnots: Regex<Substring> {
    Regex {
      ChoiceOf {
        direction
        "VRB"
      }
      speed
      Optionally {
        "G"
        speed
      }
      "KT"
      Optionally {
        " "
        directionRange
      }
    }
  }
  /// Low-level wind shear: the height it reaches in hundreds of feet, and the wind
  /// there.
  static var windshear: Regex<Substring> {
    Regex {
      #/WS[0-9]{3}//#
      direction
      speed
      "KT"
    }
  }

  /// A temperature extreme, and the day and hour it is forecast for.
  static var temperatureExtreme: Regex<Substring> {
    Regex {
      #/T[XN]/#
      temperature
      #/\/(?:0[1-9]|[12][0-9]|3[01])(?:[01][0-9]|2[0-4])Z/#
    }
  }
}
