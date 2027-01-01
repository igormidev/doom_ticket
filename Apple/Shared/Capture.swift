@preconcurrency import AVFoundation
import CoreImage
import ImageIO
import SwiftUI

/// A bounded, ordered sample of the recording. Preserve both ends and
/// thin the most densely covered part as duration grows.
struct EvidenceSamples {
    private(set) var frames: [(time: TimeInterval, bytes: Data)] = []
    mutating func append(_ data: Data, at time: TimeInterval) {
        guard time.isFinite, time >= 0, time > (frames.last?.time ?? -1) else { return }
        frames.append((time, data))
        if frames.count > 12 {
            let index = (1..<(frames.count - 1)).min { lhs, rhs in
                span(lhs) < span(rhs)
            }!
            frames.remove(at: index)
        }
    }
    private func span(_ index: Int) -> TimeInterval { frames[index + 1].time - frames[index - 1].time }
}

/// Render fresh JPEGs without copying capture metadata or GPS.
struct EvidenceJPEG {
    private let context = CIContext(options: [.cacheIntermediates: false])
    func encode(_ image: CIImage, photo: Bool) -> Data? {
        let longest = max(image.extent.width, image.extent.height)
        guard !image.extent.isInfinite, !image.extent.isEmpty, longest.isFinite, longest > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        // The connection has already positioned the pixels. Core Image would
        // otherwise also copy EXIF orientation, camera details and GPS tags.
        let pixels = image.settingProperties([:])
        for (edge, quality) in [(photo ? 1440.0 : 960.0, 0.80), (photo ? 1024.0 : 860.0, 0.68), (720.0, 0.55)] {
            let scale = min(1, edge / longest)
            let scaled = pixels.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            let options: [CIImageRepresentationOption: Any] = [
                CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): quality
            ]
            if let data = context.jpegRepresentation(of: scaled, colorSpace: space, options: options),
               !data.isEmpty, data.count <= 1_048_576 { return data }
        }
        return nil
    }
}

/// An automatic fallback must not overwrite the user's last successful switch.
struct EvidenceLensChoice {
    typealias Position = AVCaptureDevice.Position
    static let key = "capture.camera.position"
    let preferred: Position
    private let switching: Bool

    init(switchingFrom current: Position? = nil, defaults: UserDefaults = .standard) {
        switching = current != nil
        if let current {
            preferred = current == .front ? .back : .front
        } else {
            preferred = defaults.string(forKey: Self.key) == "back" ? .back : .front
        }
    }

    var order: [Position] { [preferred, preferred == .front ? .back : .front] }

    func confirm(_ actual: Position, defaults: UserDefaults = .standard) {
        guard switching, actual == preferred else { return }
        defaults.set(actual == .front ? "front" : "back", forKey: Self.key)
    }

    // Older SDKs expose a landscape-oriented video data output by default.
    // The sensor-to-landscape angle itself varies between front camera models.
    static func portraitAngle(landscape: CGFloat) -> CGFloat {
        (landscape + 90).truncatingRemainder(dividingBy: 360)
    }
}

/// A request can end while permission, a session start, or JPEG encoding is
/// in flight. Invalidate it synchronously before enqueuing the next operation.
final class EvidenceRequests: @unchecked Sendable {
    private let lock = NSLock()
    private var generation = 0

    @discardableResult func advance() -> Int {
        lock.withLock {
            generation += 1
            return generation
        }
    }

    func accepts(_ token: Int) -> Bool {
        lock.withLock { generation == token }
    }
}

/// Session configuration, capture callbacks and samples share a single
/// serial queue. Only the published presentation state is updated on main.
private final class EvidenceCamera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Phase: Equatable {
        case opening, denied, unavailable, preview, recording, photo, interrupted, stopped
    }
    @Published private(set) var phase: Phase = .opening
    @Published private(set) var seconds = 0
    @Published private(set) var photo: Data?
    @Published private(set) var session = AVCaptureSession()
    #if os(iOS)
    @Published private(set) var canFlip = false
    @Published private(set) var isFront = true
    #endif
    private let queue = DispatchQueue(label: "DoomTicket.Camera", qos: .userInitiated)
    private let jpeg = EvidenceJPEG()
    private let requests = EvidenceRequests()
    private enum Mode { case off, opening, live, shutter, filming }
    private var mode = Mode.off
    private struct Stream {
        let token: Int
        let session: AVCaptureSession
        let output: AVCaptureVideoDataOutput
        let device: AVCaptureDevice
        let choice: EvidenceLensChoice
        let canFlip: Bool
    }
    private var stream: Stream?
    private var firstTime: Double?
    private var lastTime: Double?
    private var elapsed = 0
    private var samples = EvidenceSamples()

    @MainActor private func begin() -> Int {
        let token = requests.advance()
        phase = .opening
        photo = nil
        seconds = 0
        #if os(iOS)
        canFlip = false
        #endif
        return token
    }

    @MainActor func open() async {
        let token = begin()
        let permission = AVCaptureDevice.authorizationStatus(for: .video)
        var allowed = permission == .authorized
        if permission == .notDetermined { allowed = await AVCaptureDevice.requestAccess(for: .video) }
        guard !Task.isCancelled, requests.accepts(token) else { return }
        guard allowed else { phase = .denied; return }
        queue.async { self.prepare(token, choice: EvidenceLensChoice()) }
    }

    #if os(iOS)
    @MainActor func flip() {
        guard phase == .preview, canFlip else { return }
        let choice = EvidenceLensChoice(switchingFrom: isFront ? .front : .back)
        let token = begin()
        queue.async { self.prepare(token, choice: choice) }
    }
    #endif

    private func prepare(_ token: Int, choice: EvidenceLensChoice) {
        guard requests.accepts(token) else { return }
        stop()
        #if os(iOS)
        var devices = choice.order.compactMap { position in
            AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
                ?? AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: position)
                ?? (position == .front
                    ? AVCaptureDevice.default(.builtInTrueDepthCamera, for: .video, position: .front)
                    : nil)
        }
        if devices.isEmpty, let device = AVCaptureDevice.default(for: .video) { devices = [device] }
        #else
        let devices = [AVCaptureDevice.default(for: .video)].compactMap { $0 }
        #endif
        start(devices[...], token: token, choice: choice, canFlip: devices.count > 1)
    }

    private func start(_ candidates: ArraySlice<AVCaptureDevice>, token: Int,
                       choice: EvidenceLensChoice, canFlip: Bool) {
        var remaining = candidates
        while let device = remaining.popFirst() {
            guard requests.accepts(token) else { return }
            guard let input = try? AVCaptureDeviceInput(device: device) else { continue }
            // New connections isolate late buffers and runtime errors from the previous lens.
            let session = AVCaptureSession()
            if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
            guard session.canAddInput(input) else { continue }
            session.addInput(input)
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            guard session.canAddOutput(output) else { continue }
            session.addOutput(output)
            #if os(iOS)
            guard let connection = output.connection(with: .video) else { continue }
            let angle: CGFloat
            #if compiler(>=6.4)
            if #available(iOS 27.0, *) {
                let rotation = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
                angle = rotation.videoRotationAngleRelative(toDeviceOrientation: .portrait)
            } else {
                angle = EvidenceLensChoice.portraitAngle(landscape: connection.videoRotationAngle)
            }
            #else
            angle = EvidenceLensChoice.portraitAngle(landscape: connection.videoRotationAngle)
            #endif
            if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = device.position == .front
            }
            #endif
            output.setSampleBufferDelegate(self, queue: queue)
            stream = Stream(token: token, session: session, output: output, device: device,
                            choice: choice, canFlip: canFlip)
            mode = .opening
            session.startRunning()
            guard session.isRunning, requests.accepts(token) else { stop(); continue }
            watch(output, fallback: remaining)
            return
        }
        publish(.unavailable, token: token)
    }

    private func watch(_ output: AVCaptureVideoDataOutput, fallback: ArraySlice<AVCaptureDevice>) {
        let last = lastTime
        queue.asyncAfter(deadline: .now() + 4) { [weak self, weak output] in
            guard let self, let output, let stream, stream.output === output,
                  requests.accepts(stream.token), mode != .off else { return }
            if last == lastTime {
                let retry = mode == .opening && !fallback.isEmpty
                stop()
                if retry {
                    start(fallback, token: stream.token, choice: stream.choice, canFlip: stream.canFlip)
                } else {
                    publish(.interrupted, token: stream.token)
                }
                return
            }
            watch(output, fallback: [])
        }
    }

    @MainActor func capture(video: Bool) {
        guard phase == .preview else { return }
        #if os(iOS)
        canFlip = false
        #endif
        queue.async {
            guard self.mode == .live, let stream = self.stream, self.requests.accepts(stream.token) else { return }
            self.mode = video ? .filming : .shutter
            if video { self.publish(.recording, token: stream.token) }
        }
    }

    func finish(_ handoff: @escaping ([Data], Int) -> Void) {
        queue.async {
            guard self.mode == .filming, self.elapsed >= 1, let stream = self.stream else {
                DispatchQueue.main.async { handoff([], 0) }
                return
            }
            let seconds = self.elapsed
            let frames = self.samples.frames.map(\.bytes)
            self.stop()
            self.publish(.stopped, token: stream.token)
            DispatchQueue.main.async {
                guard self.requests.accepts(stream.token) else { handoff([], 0); return }
                handoff(frames, seconds)
            }
        }
    }

    @MainActor func close(interrupted: Bool = false) {
        requests.advance()
        if phase == .preview || phase == .recording || phase == .opening {
            phase = interrupted ? .interrupted : .stopped
        }
        #if os(iOS)
        canFlip = false
        #endif
        queue.async { self.stop() }
    }

    private func stop() {
        mode = .off
        samples = EvidenceSamples()
        firstTime = nil
        lastTime = nil
        elapsed = 0
        guard let previous = stream else { return }
        stream = nil
        previous.output.setSampleBufferDelegate(nil, queue: nil)
        if previous.session.isRunning { previous.session.stopRunning() }
        previous.session.removeOutput(previous.output)
        for input in previous.session.inputs { previous.session.removeInput(input) }
    }

    private func publish(_ phase: Phase, token: Int, photo: Data? = nil) {
        DispatchQueue.main.async {
            guard self.requests.accepts(token) else { return }
            self.photo = photo
            self.phase = phase
        }
    }

    private func endFrame(_ stream: Stream, photo: Data? = nil) {
        mode = .off
        // Stop outside the delegate callback, and only the session that produced this frame.
        queue.async {
            guard self.stream?.output === stream.output else { return }
            self.stop()
            self.publish(photo == nil ? .interrupted : .photo, token: stream.token, photo: photo)
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let stream, output === stream.output, requests.accepts(stream.token), mode != .off,
              let pixels = CMSampleBufferGetImageBuffer(buffer) else { return }
        let now = CMSampleBufferGetPresentationTimeStamp(buffer).seconds
        guard now.isFinite else { return }
        if mode == .filming, let lastTime, now < lastTime || now - lastTime > 3 {
            endFrame(stream)
            return
        }
        lastTime = now
        if mode == .opening {
            mode = .live
            DispatchQueue.main.async {
                guard self.requests.accepts(stream.token) else { return }
                self.session = stream.session
                #if os(iOS)
                self.isFront = stream.device.position == .front
                self.canFlip = stream.canFlip
                stream.choice.confirm(stream.device.position)
                #endif
                self.phase = .preview
            }
            return
        }
        if mode == .shutter {
            endFrame(stream, photo: jpeg.encode(CIImage(cvPixelBuffer: pixels), photo: true))
            return
        }
        guard mode == .filming else { return }
        if firstTime == nil { firstTime = now }
        let duration = now - (firstTime ?? now)
        guard duration >= 0, duration <= 86_400 else { endFrame(stream); return }
        if Int(duration) != elapsed {
            elapsed = Int(duration)
            let seconds = elapsed
            DispatchQueue.main.async {
                if self.requests.accepts(stream.token) { self.seconds = seconds }
            }
        }
        guard duration - (samples.frames.last?.time ?? -1) >= 0.5 else { return }
        guard let data = jpeg.encode(CIImage(cvPixelBuffer: pixels), photo: false) else {
            endFrame(stream)
            return
        }
        samples.append(data, at: duration)
    }
}

#if os(macOS)
private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.masksToBounds = true
        layer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        view.layer = layer
        view.wantsLayer = true
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {
        guard let layer = view.layer as? AVCaptureVideoPreviewLayer, layer.session !== session else { return }
        layer.session = session
    }
}
#else
private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }
    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        view.clipsToBounds = true
        return view
    }
    func updateUIView(_ view: Surface, context: Context) {
        let layer = view.layer as! AVCaptureVideoPreviewLayer
        if layer.session !== session { layer.session = session }
        layer.videoGravity = .resizeAspectFill
        // Match the actual pixel buffer projection, including front-camera mirroring.
        guard let preview = layer.connection,
              let output = session.outputs.first?.connection(with: .video) else { return }
        if preview.isVideoRotationAngleSupported(output.videoRotationAngle) {
            preview.videoRotationAngle = output.videoRotationAngle
        }
        if preview.isVideoMirroringSupported {
            preview.automaticallyAdjustsVideoMirroring = false
            preview.isVideoMirrored = output.isVideoMirrored
        }
    }
}
#endif

struct CaptureView: View {
    let goal: Goal
    let submit: ([Data], Int) async throws -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var camera = EvidenceCamera()
    @State private var attempt = 0
    @State private var sending = false
    @State private var details = false
    @State private var problem: String?
    private var video: Bool { goal.kind == "video" }

    var body: some View {
        ZStack {
            // Crop only the viewfinder. The review still receives the entire JPEG.
            Color(white: 0.09)
                .overlay { preview }
                .clipped()
                .overlay {
                    LinearGradient(stops: [
                        .init(color: .black.opacity(0.65), location: 0),
                        .init(color: .clear, location: 0.24),
                        .init(color: .clear, location: 0.58),
                        .init(color: .black.opacity(0.82), location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                    .allowsHitTesting(false)
                }
                .ignoresSafeArea()
            VStack(spacing: 12) {
                header
                if camera.phase == .recording && !sending {
                    Label(clockText(Double(camera.seconds)), systemImage: "record.circle.fill")
                        .font(.body.monospacedDigit().weight(.semibold)).padding(10)
                        .background(.red, in: Capsule())
                }
                Spacer(minLength: 0)
                if let problem {
                    Text(problem).font(.callout).lineLimit(3)
                        .padding(12).background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 14))
                } else if camera.phase == .preview || camera.phase == .photo {
                    Button { details = true } label: {
                        Text(goal.question).font(.callout.weight(.medium)).lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .shadow(radius: 3)
                    }.accessibilityHint(L("Read the full question and privacy details.", "Leia a pergunta completa e saiba como a imagem é usada."))
                }
                Group {
                    if sending {
                        ProgressView(video ? L("Reviewing…", "Analisando…") : L("Uploading…", "Enviando…"))
                            .tint(.white)
                    } else {
                        controls
                    }
                }.frame(maxWidth: .infinity, minHeight: 78)
                if camera.phase == .photo && !sending {
                    Text(L("Your Mac or agent can review this photo. Deleted after a decision.",
                           "O Mac ou o agente pode analisar a foto. Ela será apagada após a decisão."))
                        .font(.footnote).foregroundStyle(.white.opacity(0.9))
                } else if video {
                    Text(notice).font(.footnote)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12).padding(.bottom, 18)
            .foregroundStyle(.white).buttonStyle(.plain)
            .multilineTextAlignment(.center)
        }
        #if os(macOS)
        .frame(width: 640, height: 510)
        #endif
        .alert(goal.title, isPresented: $details) {
            Button("OK") {}
        } message: {
            Text(goal.question + "\n\n" + notice)
        }
        .interactiveDismissDisabled(sending || camera.phase == .recording)
        .task(id: attempt) {
            #if os(iOS)
            if video { return }
            #endif
            await camera.open()
        }
        .onDisappear { camera.close() }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.runtimeErrorNotification)
            .receive(on: DispatchQueue.main)) { note in
            guard camera.phase == .preview || camera.phase == .recording,
                  (note.object as? AVCaptureSession) === camera.session else { return }
            camera.close(interrupted: true)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { camera.close(interrupted: true) }
        }
        #if os(macOS)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.willSleepNotification)) { _ in
            camera.close(interrupted: true)
        }
        #endif
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button(role: .cancel) { dismiss() } label: {
                circle("xmark")
            }.disabled(sending)
            .accessibilityLabel(L("Close", "Fechar"))
            .accessibilityIdentifier("capture.close")
            Text(goal.title)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .lineLimit(2).frame(maxWidth: .infinity).shadow(radius: 3)
            Button { details = true } label: {
                circle("info")
            }
            .accessibilityLabel(L("Review criteria and privacy", "Critério de análise e privacidade"))
        }
    }

    private func circle(_ symbol: String, size: CGFloat = 44) -> some View {
        Image(systemName: symbol).font(.system(size: size * 0.39, weight: .semibold))
            .frame(width: size, height: size)
            .background(.black.opacity(0.44), in: Circle())
            .overlay { Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1) }
            .contentShape(Circle())
    }

    private var notice: String {
        if video {
            return L("Stop to send up to 12 frames to your AI provider. No video or audio is saved.",
                     "Ao parar, até 12 quadros vão para a IA. Nenhum vídeo ou áudio é salvo.")
        }
        return L("Your compressed photo goes to the server, where your Mac or a connected agent can retrieve it for review. The server deletes the photo after a decision.",
                 "A foto compactada vai ao servidor para análise pela IA do Mac ou por um agente conectado. O servidor apaga a foto após a decisão.")
    }

    @ViewBuilder private var preview: some View {
        if video && platform != "mac" {
            Text(L("Use the Mac webcam for this goal.", "Use a câmera do Mac para este hábito.")).foregroundStyle(.white)
        } else {
            switch camera.phase {
            case .opening: ProgressView().tint(.white)
            case .preview, .recording: CameraPreview(session: camera.session)
            case .photo:
                if let data = camera.photo {
                    CapturedStill(data: data)
                }
            case .denied:
                VStack(spacing: 16) {
                    Image(systemName: "camera.fill").font(.largeTitle)
                    Text(L("Allow camera access for Doom Ticket in Privacy & Security → Camera.",
                           "Autorize o Doom Ticket em Privacidade e Segurança → Câmera."))
                    Button(L("Open Settings", "Abrir Ajustes")) {
                        #if os(macOS)
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                            NSWorkspace.shared.open(url)
                        }
                        #else
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        #endif
                    }.buttonStyle(.borderedProminent).foregroundStyle(.black)
                }.foregroundStyle(.white).multilineTextAlignment(.center).padding()
            case .stopped:
                if !sending {
                    Label(L("The recording has ended. Start a new one to try again.",
                            "A gravação terminou. Inicie uma nova para tentar de novo."),
                          systemImage: "video.slash").foregroundStyle(.white).padding()
                }
            case .unavailable, .interrupted:
                Label(L("Camera unavailable or interrupted. Check your camera and try again.",
                        "Câmera indisponível ou interrompida. Verifique a câmera e tente de novo."),
                      systemImage: "video.slash").foregroundStyle(.white).padding()
            }
        }
    }

    @ViewBuilder private var controls: some View {
        if !(video && platform != "mac") {
            switch camera.phase {
            case .opening: EmptyView()
            case .preview:
                Button { camera.capture(video: video) } label: {
                    Circle().fill(video ? Color.red : .white)
                        .padding(6).overlay { Circle().strokeBorder(.white, lineWidth: 3) }
                        .frame(width: 74, height: 74).contentShape(Circle())
                }
                .accessibilityLabel(video ? L("Start recording", "Iniciar gravação") : L("Take photo", "Tirar foto"))
                .accessibilityIdentifier("capture.shutter")
                .frame(maxWidth: .infinity)
                #if os(iOS)
                .overlay(alignment: .trailing) {
                    if camera.canFlip {
                        Button { camera.flip() } label: {
                            circle("arrow.triangle.2.circlepath.camera.fill", size: 56)
                        }
                        .accessibilityLabel(L("Switch camera", "Virar câmera"))
                        .accessibilityValue(camera.isFront ? L("front", "frontal") : L("back", "traseira"))
                        .accessibilityIdentifier("capture.flip")
                        .padding(.trailing, 12)
                    }
                }
                #endif
            case .recording:
                Button(L("Stop and review", "Parar e analisar")) {
                    sending = true
                    camera.finish { frames, seconds in
                        guard seconds > 0, !frames.isEmpty else { sending = false; return }
                        send(frames, seconds: seconds)
                    }
                }.buttonStyle(.borderedProminent).tint(.red).controlSize(.large).disabled(camera.seconds < 1)
            case .photo:
                HStack(spacing: 12) {
                    Button(action: retry) {
                        Text(L("Retake", "Refazer")).frame(maxWidth: .infinity, minHeight: 50)
                            .background(.black.opacity(0.5), in: Capsule())
                            .overlay { Capsule().strokeBorder(.white.opacity(0.4)) }
                    }.accessibilityIdentifier("capture.retake")
                    Button {
                        if let data = camera.photo { send([data], seconds: 0) }
                    } label: {
                        Label(L("Send", "Enviar"), systemImage: "arrow.up")
                            .foregroundStyle(.black).frame(maxWidth: .infinity, minHeight: 50)
                            .background(.tint, in: Capsule())
                    }.accessibilityLabel(L("Send photo", "Enviar foto"))
                        .accessibilityIdentifier("capture.send")
                }.font(.headline).frame(maxWidth: 420)
            case .unavailable, .denied, .interrupted, .stopped:
                Button(L("Try again", "Tentar de novo"), action: retry)
                    .buttonStyle(.bordered).controlSize(.large)
            }
        }
    }

    private func retry() { problem = nil; attempt += 1 }

    private func send(_ images: [Data], seconds: Int) {
        guard !sending || video else { return }
        sending = true
        problem = nil
        Task {
            do {
                try await submit(images, seconds)
                dismiss()
            } catch {
                problem = error.localizedDescription
                sending = false
            }
        }
    }
}

private struct CapturedStill: View {
    let data: Data
    @State private var image: CGImage?
    var body: some View {
        GeometryReader { geometry in
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
            }
        }.task {
            image = await EvidenceImage.decode(data)
        }
    }
}

enum EvidenceImage {
    // ImageIO downsamples during decoding, off the UI thread. Never write evidence to disk.
    static func decode(_ data: Data, maxEdge: Int = 1440) async -> CGImage? {
        guard !Task.isCancelled,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxEdge,
            kCGImageSourceShouldCacheImmediately: true
        ] as CFDictionary)
    }
}
