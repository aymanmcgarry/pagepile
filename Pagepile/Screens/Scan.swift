@preconcurrency import AVFoundation
import PagepileCore
import SwiftUI

/// Steps 3 to 5. The camera is asked for here, and nowhere else.
struct ScanView: View {
    enum Access { case asking, allowed, refused }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Binding var path: [AddFlow.Step]
    @State var access = Access.asking
    @State private var found: (isbn: String, book: Book?)?

    var body: some View {
        switch access {
        case .asking: Color.ink.ignoresSafeArea().task { await ask() }
        case .refused: refused
        case .allowed: scanner
        }
    }

    private func ask() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: access = .allowed
        case .notDetermined: access = await AVCaptureDevice.requestAccess(for: .video) ? .allowed : .refused
        default: access = .refused
        }
    }

    private var scanner: some View {
        ZStack {
            BarcodeCamera(paused: found != nil) { code in
                guard found == nil, let isbn = ISBN.normalize(code) else { return }
                Task {
                    let entry = await model.catalog?.book(isbn: isbn)
                    guard found == nil else { return }
                    found = (isbn, entry?.book(on: .wantToRead, isbn: isbn))
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                }
            }
            .ignoresSafeArea()
            RoundedRectangle(cornerRadius: 22).strokeBorder(.white, lineWidth: 5).frame(width: 290, height: 168).accessibilityHidden(true)
            VStack {
                TopBar(title: "Scan the barcode", icon: "chevron.left", label: "Back", ink: .white, fill: .white) { dismiss() }
                Spacer()
                if let found { result(found.isbn, found.book) }
                Button("Type it in instead") { path.append(.type("")) }.buttonStyle(PlainWords(color: .white))
            }
            .background { LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom).ignoresSafeArea().allowsHitTesting(false) }
        }
        .background(Color.ink)
        .darkScreen()
    }

    private func result(_ isbn: String, _ book: Book?) -> some View {
        HStack(spacing: 14) {
            if let book { CoverView(book: book, width: 50) }
            VStack(alignment: .leading, spacing: 2) {
                Text(book?.title ?? "Not in our list yet").hanken(18, .bold).foregroundStyle(Color.ink).lineLimit(2)
                Text(book.map { [$0.author, $0.pages?.pages].compactMap { $0 }.joined(separator: ", ") } ?? "Type the title and we’ll save the barcode.")
                    .hanken(15).foregroundStyle(Color.quiet).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 0) {
                Button {
                    if let book { path.append(.shelf(book)) } else { path.append(.type("isbn:" + isbn)) }
                } label: {
                    Text(book == nil ? "Type it" : "Add").hanken(17, .bold).foregroundStyle(.white).padding(.horizontal, 18).frame(minHeight: 44)
                        .background(Color.brand, in: RoundedRectangle(cornerRadius: 12))
                }
                Button("Rescan") { found = nil }.buttonStyle(PlainWords(size: 15))
            }
        }
        .padding(12).background(.white, in: RoundedRectangle(cornerRadius: 16)).padding(.horizontal, 16)
    }

    private var refused: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack(alignment: .top) {
                Color(hex: 0xFFD02E).ignoresSafeArea()
                Image(systemName: "barcode").resizable().scaledToFit().frame(width: 190).foregroundStyle(Color.ink)
                    .overlay { Capsule().fill(Color(hex: 0xFF4A26)).frame(width: 240, height: 14).rotationEffect(.degrees(-32)) }
                    .frame(maxHeight: .infinity).accessibilityHidden(true)
                TopBar(icon: "chevron.left", label: "Back", fill: .white) { dismiss() }
            }
            .frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 14) {
                Text("No camera, no problem").headline(40)
                Text("Search or type any book instead. You can turn the camera on later in Settings.").hanken(17).foregroundStyle(Color.quiet)
                Spacer(minLength: 10)
                Button("Search for a book") { path = [] }.buttonStyle(.main)
                Button("Open iPhone Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .buttonStyle(.soft)
            }
            .padding(20)
        }
        .background(Color.white)
        .lightScreen()
    }
}

private struct BarcodeCamera: UIViewRepresentable {
    let paused: Bool
    let found: (String) -> Void

    func makeCoordinator() -> Reader { Reader() }

    func makeUIView(context: Context) -> Preview {
        let view = Preview()
        view.preview.session = context.coordinator.session
        view.preview.videoGravity = .resizeAspectFill
        context.coordinator.start()
        return view
    }

    func updateUIView(_ view: Preview, context: Context) { context.coordinator.found = paused ? nil : found }

    static func dismantleUIView(_ view: Preview, coordinator: Reader) { coordinator.stop() }

    final class Preview: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    final class Reader: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
        let session = AVCaptureSession()
        /// Only touched on the main queue.
        var found: ((String) -> Void)?
        private let queue = DispatchQueue(label: "camera")

        func start() {
            queue.async { [self] in
                guard session.inputs.isEmpty, let camera = AVCaptureDevice.default(for: .video),
                      let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input) else { return }
                session.beginConfiguration()
                session.addInput(input)
                let output = AVCaptureMetadataOutput()
                if session.canAddOutput(output) {
                    session.addOutput(output)
                    output.setMetadataObjectsDelegate(self, queue: .main)
                    output.metadataObjectTypes = output.availableMetadataObjectTypes.filter { $0 == .ean13 }
                }
                session.commitConfiguration()
                if camera.isAutoFocusRangeRestrictionSupported, (try? camera.lockForConfiguration()) != nil {
                    camera.autoFocusRangeRestriction = .near
                    camera.unlockForConfiguration()
                }
                session.startRunning()
            }
        }

        func stop() { queue.async { [self] in session.stopRunning() } }

        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard let code = (objects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
            found?(code)
        }
    }
}
