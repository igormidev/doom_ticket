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
        for (edge, quality) in [(photo ? 1440.0 : 960.0, 0.80), (photo ? 1024.0 : 860.0, 0.68), (720.0, 0.55)] {
            let scale = min(1, edge / longest)
            let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            let options: [CIImageRepresentationOption: Any] = [
                CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): quality
            ]
            if let data = context.jpegRepresentation(of: scaled, colorSpace: space, options: options),
               !data.isEmpty, data.count <= 1_048_576 { return data }
        }
        return nil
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
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "DoomTicket.Camera", qos: .userInitiated)
    private let jpeg = EvidenceJPEG()
    private enum Mode { case off, opening, live, shutter, filming }
    private var mode = Mode.off
    private var epoch = 0
    private var firstTime: Double?
    private var lastTime: Double?
    private var elapsed = 0
    private var samples = EvidenceSamples()

    @MainActor func open() async {
        phase = .opening
        photo = nil
        seconds = 0
        let permission = AVCaptureDevice.authorizationStatus(for: .video)
        var allowed = permission == .authorized
        if permission == .notDetermined { allowed = await AVCaptureDevice.requestAccess(for: .video) }
        guard !Task.isCancelled else { return }
        guard allowed else { phase = .denied; return }
        queue.async { self.prepare() }
    }

    private func prepare() {
        stop()
        #if os(iOS)
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(for: .video)
        #else
        let device = AVCaptureDevice.default(for: .video)
        #endif
        guard let device, let input = try? AVCaptureDeviceInput(device: device) else {
            publish(.unavailable)
            return
        }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        session.beginConfiguration()
        if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
        guard session.canAddInput(input) else {
            session.commitConfiguration()
            publish(.unavailable)
            return
        }
        session.addInput(input)
        guard session.canAddOutput(output) else {
            session.removeInput(input)
            session.commitConfiguration()
            publish(.unavailable)
            return
        }
        session.addOutput(output)
        #if os(iOS)
        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
        #endif
        session.commitConfiguration()
        mode = .opening
        session.startRunning()
        guard session.isRunning else { stop(); publish(.unavailable); return }
        watch(epoch: epoch)
    }

    private func watch(epoch token: Int) {
        let last = lastTime
        queue.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self, epoch == token, mode != .off else { return }
            guard last != lastTime else { stop(); publish(.interrupted); return }
            watch(epoch: token)
        }
    }

    func capture(video: Bool) {
        queue.async {
            guard self.mode == .live else { return }
            self.mode = video ? .filming : .shutter
            if video { self.publish(.recording) }
        }
    }

    func finish(_ handoff: @escaping ([Data], Int) -> Void) {
        queue.async {
            guard self.mode == .filming, self.elapsed >= 1 else {
                DispatchQueue.main.async { handoff([], 0) }
                return
            }
            let seconds = self.elapsed
            let frames = self.samples.frames.map(\.bytes)
            self.stop()
            self.publish(.stopped)
            DispatchQueue.main.async { handoff(frames, seconds) }
        }
    }

    func close(interrupted: Bool = false) {
        queue.async {
            guard self.mode != .off else { return }
            self.stop()
            self.publish(interrupted ? .interrupted : .stopped)
        }
    }

    private func stop() {
        epoch += 1
        mode = .off
        samples = EvidenceSamples()
        firstTime = nil
        lastTime = nil
        elapsed = 0
        if session.isRunning { session.stopRunning() }
        for output in session.outputs {
            (output as? AVCaptureVideoDataOutput)?.setSampleBufferDelegate(nil, queue: nil)
            session.removeOutput(output)
        }
        for input in session.inputs { session.removeInput(input) }
    }

    private func publish(_ phase: Phase, photo: Data? = nil) {
        DispatchQueue.main.async {
            self.photo = photo
            self.phase = phase
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard mode != .off, let pixels = CMSampleBufferGetImageBuffer(buffer) else { return }
        let now = CMSampleBufferGetPresentationTimeStamp(buffer).seconds
        guard now.isFinite else { return }
        if mode == .filming, let lastTime, now < lastTime || now - lastTime > 3 {
            close(interrupted: true)
            return
        }
        lastTime = now
        if mode == .opening {
            mode = .live
            publish(.preview)
            return
        }
        if mode == .shutter {
            let data = jpeg.encode(CIImage(cvPixelBuffer: pixels), photo: true)
            mode = .off
            queue.async {
                self.stop()
                self.publish(data == nil ? .interrupted : .photo, photo: data)
            }
            return
        }
        guard mode == .filming else { return }
        if firstTime == nil { firstTime = now }
        let duration = now - (firstTime ?? now)
        guard duration >= 0, duration <= 86_400 else { close(interrupted: true); return }
        if Int(duration) != elapsed {
            elapsed = Int(duration)
            let seconds = elapsed
            DispatchQueue.main.async { self.seconds = seconds }
        }
        guard duration - (samples.frames.last?.time ?? -1) >= 0.5 else { return }
        guard let data = jpeg.encode(CIImage(cvPixelBuffer: pixels), photo: false) else {
            close(interrupted: true)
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
        layer.videoGravity = .resizeAspect
        layer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        view.layer = layer
        view.wantsLayer = true
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
}
#else
private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }
    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        let layer = view.layer as! AVCaptureVideoPreviewLayer
        layer.session = session
        layer.videoGravity = .resizeAspect
        if let connection = layer.connection, connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
        return view
    }
    func updateUIView(_ view: Surface, context: Context) {}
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
    @State private var problem: String?
    private var video: Bool { goal.kind == "video" }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label(goal.title, systemImage: video ? "video.fill" : "camera.fill")
                    .font(.system(.title3, design: .rounded, weight: .bold)).lineLimit(2)
                Spacer()
                Button(L("Cancel", "Cancelar"), role: .cancel) { dismiss() }
                    .disabled(sending)
            }
            Text(goal.question).foregroundStyle(.secondary).lineLimit(3)
            ZStack {
                Color.black
                if sending {
                    ProgressView(video ? L("Reviewing…", "Analisando…") : L("Uploading…", "Enviando…"))
                        .tint(.white).foregroundStyle(.white)
                } else {
                    preview
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(alignment: .topLeading) {
                if camera.phase == .recording && !sending {
                    Label(clockText(Double(camera.seconds)), systemImage: "record.circle.fill")
                        .font(.body.monospacedDigit().weight(.semibold)).padding(10)
                        .foregroundStyle(.white).background(.red, in: Capsule()).padding(10)
                }
            }
            Text(notice).font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let problem { Text(problem).font(.callout).foregroundStyle(.red).lineLimit(3) }
            HStack {
                Spacer()
                if !sending { controls }
                Spacer()
            }.controlSize(.large)
        }
        .padding(22)
        #if os(macOS)
        .frame(width: 600, height: 580)
        #endif
        .interactiveDismissDisabled(sending || camera.phase == .recording)
        .task(id: attempt) {
            #if os(iOS)
            if video { return }
            #endif
            await camera.open()
        }
        .onDisappear { camera.close() }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.runtimeErrorNotification,
                                                        object: camera.session)) { _ in camera.close(interrupted: true) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { camera.close(interrupted: true) }
        }
        #if os(macOS)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.willSleepNotification)) { _ in
            camera.close(interrupted: true)
        }
        #endif
    }

    private var notice: String {
        if video {
            return L("Stop to send up to 12 frames to your AI provider immediately. No movie or audio is saved. Closing this sheet discards the session.",
                     "Ao parar, até 12 quadros são enviados ao seu provedor de IA na hora. Nenhum vídeo ou áudio é salvo. Fechar esta tela descarta a sessão.")
        }
        return L("Your compressed photo goes to the server, then to your AI provider via the Mac. The server deletes the photo after a decision.",
                 "A foto compactada vai ao servidor e, pelo Mac, ao seu provedor de IA. O servidor apaga a foto após a decisão.")
    }

    @ViewBuilder private var preview: some View {
        if video && platform != "mac" {
            Text(L("Use the Mac webcam for this goal.", "Use a câmera do Mac para este hábito.")).foregroundStyle(.white)
        } else {
            switch camera.phase {
            case .opening: ProgressView().tint(.white)
            case .preview, .recording: CameraPreview(session: camera.session)
            case .photo:
                if let data = camera.photo, let image = CIImage(data: data),
                   let cg = CIContext().createCGImage(image, from: image.extent) {
                    Image(decorative: cg, scale: 1).resizable().scaledToFit()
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
                    }.buttonStyle(.borderedProminent)
                }.foregroundStyle(.white).multilineTextAlignment(.center).padding()
            case .stopped:
                Label(L("The recording has ended. Start a new one to try again.",
                        "A gravação terminou. Inicie uma nova para tentar de novo."),
                      systemImage: "video.slash").foregroundStyle(.white).padding()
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
                Button {
                    camera.capture(video: video)
                } label: {
                    Label(video ? L("Start recording", "Iniciar gravação") : L("Take photo", "Tirar foto"),
                          systemImage: video ? "record.circle" : "camera")
                }.buttonStyle(.borderedProminent)
            case .recording:
                Button(L("Stop and review", "Parar e analisar")) {
                    sending = true
                    camera.finish { frames, seconds in
                        guard seconds > 0, !frames.isEmpty else { sending = false; return }
                        send(frames, seconds: seconds)
                    }
                }.buttonStyle(.borderedProminent).tint(.red).disabled(camera.seconds < 1)
            case .photo:
                Button(L("Retake", "Refazer"), action: retry)
                Button(L("Send photo", "Enviar foto")) {
                    if let data = camera.photo { send([data], seconds: 0) }
                }.buttonStyle(.borderedProminent)
            case .unavailable, .denied, .interrupted, .stopped:
                Button(L("Try again", "Tentar de novo"), action: retry)
            }
        }
    }

    private func retry() { problem = nil; attempt += 1 }

    private func send(_ images: [Data], seconds: Int) {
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
