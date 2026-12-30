import AppKit
import SwiftUI

@main
@MainActor
struct RewardRenders {
  static let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

  static func main() throws {
    for frame in 0...60 {
      let motion = ChestMotion(Double(frame) / 60)
      precondition((0...1).contains(motion.lid))
      precondition(motion.top >= -32)
      precondition(motion.size > 0 && motion.size <= 90)
      if frame <= 10 { precondition(motion.top > 145) }
      if frame == 60 { precondition(motion.centerY + motion.size / 2 < 66) }
    }
    try render("arrival", frames: 45, columns: 9, width: 144, height: 270) { n in
      ChestScene(taps: 0, contact: 1, reveal: 0, item: nil, reduced: false, age: Double(n) / 60)
    }
    try render("knocks", frames: 54, columns: 9, width: 144, height: 270) { n in
      ChestScene(
        taps: n / 18 + 1, contact: Double(n % 18) / 60, reveal: 0, item: nil, reduced: false,
        age: 1 + Double(n) / 60)
    }
    try render("chest", frames: 61, columns: 8, width: 164, height: 300) { n in
      ChestScene(taps: 4, contact: Double(n) / 60, reveal: Double(n) / 60, item: .boost5, reduced: false)
    }
    try render("forge", frames: 91, columns: 8, width: 191, height: 96) { n in
      ForgeScene(seconds: 550, elapsed: Double(n) / 60)
    }
    try render("conversion", frames: 59, columns: 6, width: 262, height: 149) { n in
      ConversionScene(before: 30000, seconds: 180, phase: Double(n) / 60 / 0.96)
    }
    try render("items", frames: Prize.allCases.count, columns: 7, width: 132, height: 141) { n in
      let item = Prize.allCases[n]
      VStack {
        PrizeIcon(item: item, size: 76, active: item == .next3)
        Text(item.title).font(.caption.bold()).multilineTextAlignment(.center)
      }
    }
    print("PASS SwiftUI reward contact sheets at 60 fps in \(directory.path)")
  }

  static func render<Content: View>(
    _ name: String, frames: Int, columns: Int, width: CGFloat, height: CGFloat,
    @ViewBuilder content: @escaping (Int) -> Content
  ) throws {
    let rows = (frames + columns - 1) / columns
    let grid = VStack(spacing: 0) {
      ForEach(0..<rows, id: \.self) { row in
        HStack(spacing: 0) {
          ForEach(0..<columns, id: \.self) { column in
            let n = row * columns + column
            if n < frames {
              content(n).frame(width: width, height: height)
                .overlay(alignment: .topLeading) {
                  Text(String(n)).font(.caption.monospacedDigit()).padding(3)
                }
                .clipped()
            } else {
              Color.clear.frame(width: width, height: height)
            }
          }
        }
      }
    }
    .background(Color.ink)
    .environment(\.colorScheme, .dark)
    let renderer = ImageRenderer(content: grid)
    guard let cg = renderer.cgImage else { fatalError("Failed to render \(name)") }
    precondition(cg.width == Int(width) * columns && cg.height == Int(height) * rows)
    let bitmap = NSBitmapImageRep(cgImage: cg)
    let data = try requireData(bitmap.representation(using: .png, properties: [:]))
    try data.write(to: directory.appendingPathComponent(name + ".png"), options: .atomic)
  }

  static func requireData(_ data: Data?) throws -> Data {
    guard let data else { throw CocoaError(.fileWriteUnknown) }
    return data
  }
}
