import SwiftUI
import XCTest
@testable import RollingNumbers

final class ExpiryCounterTests: XCTestCase {
  func testCountdownUsesTotalHoursAndNeverWrapsOrShowsNegativeTime() {
    for (time, expected) in [
      (-1, "00:00:00"), (0, "00:00:00"), (59, "00:00:59"), (60, "00:01:00"),
      (3599, "00:59:59"), (3600, "01:00:00"), (86_400, "24:00:00"),
      (360_000, "100:00:00"), (3_600_000, "1000:00:00"),
    ] {
      let frame = ExpiryFrame(from: time, to: time, progress: 0.5)
      XCTAssertEqual(frame.label, expected)
      XCTAssertEqual(frame.cells.map(\.current).joined().trimmingCharacters(in: .whitespaces), expected)
      XCTAssertTrue(frame.cells.allSatisfy { $0.next == nil && $0.fraction == 0 })
    }
  }

  func testExtensionSpinsEveryVisibleDigitAndLandsOnTheRequestedTime() {
    let start = 47 * 3600 + 59 * 60 + 59
    for hours in [48, 168] {
      let end = start + hours * 3600
      let frames = (0...93).map { ExpiryFrame(from: start, to: end, progress: Double($0) / 93) }
      XCTAssertEqual(frames.first?.label, "47:59:59")
      XCTAssertEqual(frames.last?.label, "\(47 + hours):59:59")
      XCTAssertEqual(Set(frames.map { $0.cells.count }), [9])
      for index in 0..<9 {
        let reel = frames.map { $0.cells[index] }
        if [3, 6].contains(index) {
          XCTAssertTrue(reel.allSatisfy { $0.current == ":" && $0.next == nil })
        } else if index == 0 && hours == 48 {
          XCTAssertTrue(reel.allSatisfy { $0.current == " " && $0.next == nil })
        } else {
          XCTAssertGreaterThan(Set(reel.map(\.current)).count, 2)
          for cell in reel {
            XCTAssertTrue((0...1).contains(cell.fraction))
            if [4, 7].contains(index) {
              XCTAssertLessThan(Int(cell.current) ?? 10, 6)
            }
          }
          // Between adjacent 60 Hz frames the old lower digit must become
          // the new upper digit when the reel crosses a cell boundary.
          for (old, new) in zip(reel, reel.dropFirst()) {
            if old.current == new.current {
              XCTAssertGreaterThanOrEqual(new.fraction, old.fraction)
            } else {
              XCTAssertEqual(old.next, new.current)
            }
          }
        }
      }
    }
  }

  func testBoundariesDoNotJumpOrAnnounceIntermediateNumbers() {
    let end = 216 * 3600
    let start = 48 * 3600
    for p in [-Double.infinity, .nan, 0, 0.0000001, 0.9999999, 1, .infinity] {
      let frame = ExpiryFrame(from: start, to: end, progress: p)
      XCTAssertEqual(frame.label, p >= 1 ? "216:00:00" : "48:00:00")
      let nearest = frame.cells.map { $0.fraction > 0.5 ? ($0.next ?? $0.current) : $0.current }
      XCTAssertEqual(nearest.joined(), p > 0.5 ? "216:00:00" : " 48:00:00")
    }
  }

  @MainActor func testRenderedWidthAndFontStayStableAcrossThreeDigitTransition() async throws {
    func image(
      _ start: Int, _ end: Int, _ p: Double, size: CGFloat = 24,
      color: Color = .red
    ) throws -> CGImage {
      let renderer = ImageRenderer(content:
        ExpiryCounter(from: start * 3600, to: end * 3600, progress: p)
          .font(.system(size: size, weight: .bold)).foregroundStyle(color)
      )
      renderer.scale = 2
      return try XCTUnwrap(renderer.cgImage)
    }
    let initial = try image(48, 48, 1)
    let final = try image(216, 216, 1)
    XCTAssertGreaterThan(initial.width, initial.height * 3)
    XCTAssertGreaterThan(try image(48, 48, 1, size: 36).width, initial.width)
    for p in [0.0, 0.02, 0.5, 0.95, 1.0] {
      let frame = try image(48, 216, p)
      XCTAssertEqual(frame.width, initial.width)
      XCTAssertEqual(frame.height, initial.height)
    }
    func pixels(_ image: CGImage) throws -> Data {
      try XCTUnwrap(image.dataProvider?.data) as Data
    }
    XCTAssertTrue(try pixels(initial).contains { $0 != 0 })
    XCTAssertEqual(try pixels(image(48, 216, 0)), try pixels(initial))
    XCTAssertEqual(try pixels(image(48, 216, 1)), try pixels(final))
    XCTAssertNotEqual(try pixels(image(48, 48, 1, color: .blue)), try pixels(initial))
    XCTAssertNotEqual(try pixels(initial), try pixels(final))
    if EnvironmentValues().accessibilityReduceMotion {
      XCTAssertEqual(try pixels(image(48, 216, 0.5)), try pixels(initial))
    } else {
      XCTAssertEqual(try pixels(image(48, 216, 0.0000001)), try pixels(initial))
      XCTAssertEqual(try pixels(image(48, 216, 0.9999999)), try pixels(final))
      XCTAssertNotEqual(try pixels(image(48, 216, 0.5)), try pixels(initial))
    }
  }
}
