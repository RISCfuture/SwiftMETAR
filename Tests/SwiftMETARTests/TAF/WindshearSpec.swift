import Foundation
import Testing

@testable import SwiftMETAR

@Suite
struct WindshearTests {
  @Test
  func `emits canonical coded strings`() {
    #expect(
      Windshear(height: 2000, wind: .direction(240, speed: .knots(25))).codedString
        == "WS020/24025KT"
    )
    #expect(
      Windshear(height: 500, wind: .direction(100, speed: .knots(130))).codedString
        == "WS005/100130KT"
    )
  }

  @Test(arguments: [
    Windshear(height: 2000, wind: .direction(240, speed: .knots(25))),
    Windshear(height: 65_500, wind: .direction(100, speed: .knots(130)))
  ])
  func `round trips coded string`(_ windshear: Windshear) throws {
    #expect(try Windshear(coded: windshear.codedString) == windshear)
  }

  @Test(arguments: [
    "WS656/24040KT", "WS020//////KT", "WS020/24005MPS", "WS020/VRB10KT", "WS020/24040G50KT",
    "WS020/24040KT 180V240"
  ])
  func `rejects what no standard writes`(_ coded: String) {
    #expect(throws: SwiftMETAR.Error.invalidWindshear(coded)) { try Windshear(coded: coded) }
  }

  @Test
  func `round trips through Codable`() throws {
    let windshear = Windshear(height: 2000, wind: .direction(240, speed: .knots(25)))
    let encoder = JSONEncoder()
    encoder.outputFormatting = .withoutEscapingSlashes
    let data = try encoder.encode(windshear)

    #expect(String(data: data, encoding: .utf8) == #""WS020/24025KT""#)
    #expect(try JSONDecoder().decode(Windshear.self, from: data) == windshear)
  }
}
