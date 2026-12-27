// Generate the original Day Pass mark at every size directly with Core Graphics.
import AppKit

let root = URL(fileURLWithPath: "Apple/Assets.xcassets")
let folder = root.appendingPathComponent("AppIcon.appiconset")
let info: [String: Any] = ["version": 1, "author": "xcode"]
func save(_ object: [String: Any], at base: URL) throws {
  try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]).write(
    to: base.appendingPathComponent("Contents.json"))
}
try save(["info": info], at: root)
var images: [[String: String]] = []
func draw(size: Int, scale: Int, mac: Bool) throws {
  let w = size * scale
  let file = (mac ? "Mac" : "Phone") + "-\(size)@\(scale)x.png"
  let c = CGContext(
    data: nil, width: w, height: w, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: (mac ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!
  c.scaleBy(x: CGFloat(w) / 1024, y: CGFloat(w) / 1024)
  let ink = CGColor(red: 0.075, green: 0.07, blue: 0.15, alpha: 1)
  if mac {
    c.translateBy(x: 86, y: 86)
    c.scaleBy(x: 0.832, y: 0.832)
    c.addPath(
      CGPath(
        roundedRect: CGRect(x: 0, y: 0, width: 1024, height: 1024), cornerWidth: 212,
        cornerHeight: 212, transform: nil))
    c.clip()
  }
  c.setFillColor(ink)
  c.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
  c.translateBy(x: 512, y: 512)
  c.rotate(by: 0.32)
  func pass(_ color: CGColor, _ y: CGFloat) {
    c.setFillColor(color)
    c.addPath(
      CGPath(
        roundedRect: CGRect(x: -352, y: y - 212, width: 704, height: 424), cornerWidth: 64,
        cornerHeight: 64, transform: nil))
    c.fillPath()
    c.setFillColor(ink)
    for x in [-352, 352] {
      c.fillEllipse(in: CGRect(x: CGFloat(x - 54), y: y - 54, width: 108, height: 108))
    }
  }
  pass(CGColor(red: 0.99, green: 0.37, blue: 0.25, alpha: 1), -40)
  pass(CGColor(red: 1, green: 0.78, blue: 0.27, alpha: 1), 16)
  for y in stride(from: -182, through: 214, by: 66) {
    c.fillEllipse(in: CGRect(x: 153, y: y, width: 24, height: 38))
  }
  for x in [-176, -32] { c.fillEllipse(in: CGRect(x: x, y: 22, width: 63, height: 108)) }
  c.setLineWidth(32)
  c.setLineCap(.round)
  c.setStrokeColor(ink)
  c.move(to: CGPoint(x: -170, y: -49))
  c.addQuadCurve(to: CGPoint(x: 27, y: -49), control: CGPoint(x: -74, y: -152))
  c.strokePath()
  let image = NSBitmapImageRep(cgImage: c.makeImage()!)
  try image.representation(using: .png, properties: [:])!.write(
    to: folder.appendingPathComponent(file))
  var item = ["idiom": mac ? "mac" : "universal", "size": "\(size)x\(size)", "filename": file]
  if mac { item["scale"] = "\(scale)x" } else { item["platform"] = "ios" }
  images.append(item)
}
for size in [16, 32, 128, 256, 512] {
  for scale in 1...2 { try draw(size: size, scale: scale, mac: true) }
}
try draw(size: 1024, scale: 1, mac: false)
try save(["info": info, "images": images], at: folder)
