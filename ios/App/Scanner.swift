import SwiftUI
import AVFoundation
import UIKit

struct ScannerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var error: String?
    let onCode: (String) -> Void
    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                if let error { Image(systemName: "camera.fill").font(.largeTitle); Text(error).multilineTextAlignment(.center).padding(); Button("Close") { dismiss() } }
                else { CameraPreview(onCode: onCode, onError: { error = $0 }).clipShape(RoundedRectangle(cornerRadius: 18)).padding(); Text("Point the camera at the classroom QR code.").font(.callout).padding() }
            }.navigationTitle("Scan attendance").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}
struct CameraPreview: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    let onError: (String) -> Void
    func makeUIViewController(context: Context) -> CameraController { let controller = CameraController(); controller.onCode = onCode; controller.onError = onError; return controller }
    func updateUIViewController(_ controller: CameraController, context: Context) {}
    static func dismantleUIViewController(_ controller: CameraController, coordinator: ()) { controller.stop() }
}
final class CameraController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?; var onError: ((String) -> Void)?
    private let capture = AVCaptureSession(); private let queue = DispatchQueue(label: "examguard.camera"); private var preview: AVCaptureVideoPreviewLayer?; private var delivered = false; private var stopped = false
    override func viewDidLoad() { super.viewDidLoad(); view.backgroundColor = .black
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: configure()
        case .notDetermined: AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in DispatchQueue.main.async { if granted { self?.configure() } else { self?.onError?("Camera permission denied. Enable it in Settings or paste a code.") } } }
        default: onError?("Camera unavailable or permission denied. Paste a code instead.")
        }
    }
    private func configure() {
        guard !stopped else { return }
        guard let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device) else { onError?("No camera available. Paste a code instead."); return }
        let output = AVCaptureMetadataOutput(); capture.beginConfiguration()
        guard capture.canAddInput(input), capture.canAddOutput(output) else { capture.commitConfiguration(); onError?("Unable to configure camera."); return }
        capture.addInput(input); capture.addOutput(output); output.setMetadataObjectsDelegate(self, queue: .main)
        guard output.availableMetadataObjectTypes.contains(.qr) else { capture.commitConfiguration(); onError?("QR scanning unavailable."); return }
        output.metadataObjectTypes = [.qr]; capture.commitConfiguration()
        let layer = AVCaptureVideoPreviewLayer(session: capture); layer.videoGravity = .resizeAspectFill; view.layer.addSublayer(layer); preview = layer; layer.frame = view.bounds
        queue.async { [capture] in capture.startRunning() }
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); preview?.frame = view.bounds }
    func stop() { stopped = true; queue.async { [capture] in if capture.isRunning { capture.stopRunning() } } }
    override func viewWillDisappear(_ animated: Bool) { super.viewWillDisappear(animated); stop() }
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !delivered, !stopped, let value = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }; delivered = true; stop(); onCode?(value)
    }
}
