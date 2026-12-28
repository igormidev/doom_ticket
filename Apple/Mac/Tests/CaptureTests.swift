import CoreImage
import ImageIO
import SwiftUI

@main
struct CaptureTests {
    static func checkLensSelection() {
        let domain = "DoomTicket.CameraTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }

        let initial = EvidenceLensChoice(defaults: defaults)
        precondition(initial.order == [.front, .back])
        initial.confirm(.back, defaults: defaults)
        precondition(defaults.string(forKey: EvidenceLensChoice.key) == nil)
        let toBack = EvidenceLensChoice(switchingFrom: .front, defaults: defaults)
        precondition(toBack.order == [.back, .front])
        toBack.confirm(.front, defaults: defaults)
        precondition(defaults.string(forKey: EvidenceLensChoice.key) == nil)
        toBack.confirm(.back, defaults: defaults)
        precondition(defaults.string(forKey: EvidenceLensChoice.key) == "back")

        let reopened = EvidenceLensChoice(defaults: defaults)
        precondition(reopened.order == [.back, .front])
        reopened.confirm(.front, defaults: defaults)
        precondition(EvidenceLensChoice(defaults: defaults).preferred == .back)
        let toFront = EvidenceLensChoice(switchingFrom: .back, defaults: defaults)
        precondition(toFront.order == [.front, .back])
        toFront.confirm(.front, defaults: defaults)
        precondition(defaults.string(forKey: EvidenceLensChoice.key) == "front")

        precondition(EvidenceLensChoice.portraitAngle(landscape: 0) == 90)
        precondition(EvidenceLensChoice.portraitAngle(landscape: 270) == 0)
        let requests = EvidenceRequests()
        let first = requests.advance()
        let flip = requests.advance()
        precondition(!requests.accepts(first) && requests.accepts(flip))
        requests.advance() // close while a frame is being encoded
        precondition(!requests.accepts(flip))
        let retake = requests.advance()
        precondition(!requests.accepts(first) && !requests.accepts(flip) && requests.accepts(retake))
        print("PASS camera preference, fallback, portrait angles and stale requests")
    }

    static func main() throws {
        checkLensSelection()
        let codec = EvidenceJPEG()
        let noise = CIFilter(name: "CIRandomGenerator")!.outputImage!
        for (width, height, photo) in [(3840, 2160, true), (720, 1280, true), (1080, 1920, false), (120, 90, true)] {
            let input = noise.cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
                .settingProperties([
                    kCGImagePropertyGPSDictionary as String: [
                        kCGImagePropertyGPSLatitude as String: 0, kCGImagePropertyGPSLatitudeRef as String: "N"
                    ],
                    kCGImagePropertyExifDictionary as String: [kCGImagePropertyExifUserComment as String: "test"],
                    kCGImagePropertyOrientation as String: 3
                ])
            let jpeg = codec.encode(input, photo: photo)!
            precondition(jpeg.count <= 1_048_576 && jpeg.starts(with: [0xff, 0xd8]))
            let source = CGImageSourceCreateWithData(jpeg as CFData, nil)!
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
            precondition(max(image.width, image.height) <= (photo ? 1440 : 960))
            let ratio = Double(image.width) / Double(image.height)
            precondition(abs(ratio - Double(width) / Double(height)) < 0.01)
            let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
            precondition(info[kCGImagePropertyGPSDictionary] == nil)
            let exif = info[kCGImagePropertyExifDictionary] as? [CFString: Any]
            precondition(exif?[kCGImagePropertyExifUserComment] == nil)
            precondition((info[kCGImagePropertyOrientation] as? Int ?? 1) == 1)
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
