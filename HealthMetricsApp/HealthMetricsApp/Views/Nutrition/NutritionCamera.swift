@preconcurrency import AVFoundation
import SwiftUI
import UIKit

/// Teil 16 · Kamera für den Barcode-Scan (AVFoundation, EAN-13/EAN-8/UPC-E; UPC-A kommt als EAN-13 mit
/// führender 0). Meldet den ersten Treffer samt Lage im Vorschaubild und pausiert dann, bis `resume()`.
// `@unchecked Sendable`: Die Session wird nur auf der eigenen seriellen Warteschlange konfiguriert und
// gestartet, alle übrigen Zustände nur auf dem Main-Thread (Delegate ebenfalls auf `.main`).
final class BarcodeCamera: NSObject, ObservableObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
    enum Status {
        case idle, running, denied, unavailable
    }

    @Published private(set) var status: Status = .idle
    @Published private(set) var torchOn = false
    @Published private(set) var hasTorch = false

    let session = AVCaptureSession()
    /// Treffer: Code und Rahmen im Koordinatensystem der Vorschau.
    var onDetect: ((String, CGRect?) -> Void)?
    weak var previewLayer: AVCaptureVideoPreviewLayer?

    private let queue = DispatchQueue(label: "hm.barcode.session")
    private var configured = false
    private var paused = false
    private var device: AVCaptureDevice?

    @MainActor
    func start() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else { status = .denied; return }
        default:
            status = .denied
            return
        }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            status = .unavailable
            return
        }
        self.device = device
        hasTorch = device.hasTorch
        paused = false
        let session = session
        let alreadyConfigured = configured
        configured = true
        let ok: Bool = await withCheckedContinuation { continuation in
            queue.async { [weak self] in
                guard let self else { continuation.resume(returning: false); return }
                if !alreadyConfigured {
                    session.beginConfiguration()
                    session.sessionPreset = .high
                    guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
                        session.commitConfiguration()
                        continuation.resume(returning: false)
                        return
                    }
                    session.addInput(input)
                    let output = AVCaptureMetadataOutput()
                    guard session.canAddOutput(output) else {
                        session.commitConfiguration()
                        continuation.resume(returning: false)
                        return
                    }
                    session.addOutput(output)
                    output.setMetadataObjectsDelegate(self, queue: .main)
                    output.metadataObjectTypes = [.ean13, .ean8, .upce].filter { output.availableMetadataObjectTypes.contains($0) }
                    session.commitConfiguration()
                    // Nahbereich: Barcodes sind klein und nah – Autofokus darauf einschränken.
                    if (try? device.lockForConfiguration()) != nil {
                        if device.isAutoFocusRangeRestrictionSupported { device.autoFocusRangeRestriction = .near }
                        device.unlockForConfiguration()
                    }
                }
                if !session.isRunning { session.startRunning() }
                continuation.resume(returning: true)
            }
        }
        status = ok ? .running : .unavailable
    }

    func stop() {
        setTorch(false)
        let session = session
        queue.async {
            if session.isRunning { session.stopRunning() }
        }
    }

    func pause() { paused = true }

    func resume() { paused = false }

    func setTorch(_ on: Bool) {
        guard let device, device.hasTorch, (try? device.lockForConfiguration()) != nil else { return }
        device.torchMode = on ? .on : .off
        device.unlockForConfiguration()
        torchOn = on
    }

    // Läuft auf der Hauptwarteschlange (siehe `setMetadataObjectsDelegate`).
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !paused,
              let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let code = object.stringValue, code.count >= 8 else { return }
        paused = true
        let rect = previewLayer?.transformedMetadataObject(for: object)?.bounds
        onDetect?(code, rect)
    }
}

/// Live-Bild der Kamera (füllt die Fläche).
struct CameraPreview: UIViewRepresentable {
    let camera: BarcodeCamera

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.backgroundColor = .black
        view.previewLayer.session = camera.session
        view.previewLayer.videoGravity = .resizeAspectFill
        camera.previewLayer = view.previewLayer
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}

/// Foto aufnehmen (Systemkamera). Liefert `nil` bei Abbrechen.
struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (UIImage?) -> Void

    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = Self.isAvailable ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onImage: (UIImage?) -> Void

        init(onImage: @escaping (UIImage?) -> Void) { self.onImage = onImage }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onImage(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onImage(nil)
        }
    }
}

/// Vier abgerundete Ecken des Scan-Rahmens.
struct ScanCorners: Shape {
    var length: CGFloat = 30
    var radius: CGFloat = 16

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let l = min(length, rect.width / 2, rect.height / 2)
        let r = min(radius, l)
        // oben links
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + l))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + l, y: rect.minY))
        // oben rechts
        path.move(to: CGPoint(x: rect.maxX - l, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + l))
        // unten rechts
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - l))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - l, y: rect.maxY))
        // unten links
        path.move(to: CGPoint(x: rect.minX + l, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - r), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - l))
        return path
    }
}
