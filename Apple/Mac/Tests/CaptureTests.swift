import CoreImage
import ImageIO
import SwiftUI

@main
struct CaptureTests {
    static func main() throws {
        let codec = EvidenceJPEG()
        let noise = CIFilter(name: "CIRandomGenerator")!.outputImage!
        for (width, height, photo) in [(3840, 2160, true), (1080, 1920, false), (120, 90, true)] {
            let input = noise.cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
            let jpeg = codec.encode(input, photo: photo)!
            precondition(jpeg.count <= 1_048_576 && jpeg.starts(with: [0xff, 0xd8]))
            let source = CGImageSourceCreateWithData(jpeg as CFData, nil)!
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
            precondition(max(image.width, image.height) <= (photo ? 1440 : 960))
            let ratio = Double(image.width) / Double(image.height)
            precondition(abs(ratio - Double(width) / Double(height)) < 0.01)
            let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
            precondition(info[kCGImagePropertyGPSDictionary] == nil)
            print("PASS JPEG", width, height, "->", image.width, image.height, jpeg.count, "bytes")
        }
        precondition(codec.encode(noise, photo: false) == nil)
        for count in [3, 12, 13, 1200, 36000] {
            var samples = EvidenceSamples()
            for i in 0..<count {
                samples.append(Data(String(i).utf8), at: Double(i) * 0.5)
                precondition(samples.frames.count <= 12)
            }
            samples.append(Data(), at: .nan)
            samples.append(Data(), at: 0)
            let kept = samples.frames.map { Int(String(decoding: $0.bytes, as: UTF8.self))! }
            precondition(kept.count == min(12, count) && kept == kept.sorted())
            precondition(kept.first == 0 && kept.last == count - 1)
            print("PASS ordered samples", count, "->", kept.count)
        }
    }
}
