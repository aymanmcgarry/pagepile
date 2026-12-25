@preconcurrency import AVFoundation
import BookstrataCore
import SwiftUI

/// Steps 3 to 5. Says what the camera is for, then iPhone asks.
struct ScanView: View {
    enum Access {
        case asking, allowed, refused

        static var current: Access {
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: .allowed
            case .notDetermined: .asking
            default: .refused
            }
        }

        static func ask() async -> Access { await AVCaptureDevice.requestAccess(for: .video) ? .allowed : .refused }
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Binding var path: [AddFlow.Step]
    @Binding var access: Access
    @State private var found: (isbn: String, book: Book?)?

    var body: some View {
        switch access {
        case .asking: CameraQuestion(icon: "barcode", title: String(localized: "Point it at the barcode"), text: String(localized: "It’s on the back of the book. The camera reads the number and fills in the title and author. Nothing is recorded.")) { access = $0 }
        case .refused: refused
        case .allowed: scanner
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
                TopBar(title: String(localized: "Scan the barcode"), icon: "chevron.backward", label: String(localized: "Back"), ink: .white, fill: .white) { dismiss() }
                Spacer()
                if let found { result(found.isbn, found.book) }
                Button("Type it in instead") { path.append(.type("")) }.buttonStyle(PlainWords(color: .white))
            }
            .background { LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom).ignoresSafeArea().allowsHitTesting(false) }
        }
        .background(Color.ink)
    }

    private func result(_ isbn: String, _ book: Book?) -> some View {
        HStack(spacing: 14) {
            if let book { CoverView(book: book, width: 50) }
            VStack(alignment: .leading, spacing: 2) {
                Text(book?.title ?? String(localized: "Not in our list yet")).hanken(18, .bold).foregroundStyle(Color.ink).lineLimit(2)
                Text(book.map { [$0.author, $0.pages?.pages].compactMap { $0 }.listed } ?? String(localized: "Type the title and we’ll save the barcode."))
                    .hanken(15).foregroundStyle(Color.quiet).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 0) {
                Button {
                    if let book { path.append(.shelf(book)) } else { path.append(.type("isbn:" + isbn)) }
                } label: {
                    Text(book == nil ? String(localized: "Type it") : String(localized: "Add")).hanken(17, .bold).foregroundStyle(.white).padding(.horizontal, 18).frame(minHeight: 44)
                        .background(Color.brand, in: RoundedRectangle(cornerRadius: 12))
                }
                Button("Rescan") { found = nil }.buttonStyle(PlainWords(size: 15))
            }
        }
        .padding(12).background(.white, in: RoundedRectangle(cornerRadius: 16)).padding(.horizontal, 16)
    }

    private var refused: some View {
        ScrollsWhenHuge {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .top) {
                    Color(hex: 0xFFD02E).edgeToEdge.padding(.top, -200)
                    Image(systemName: "barcode").resizable().scaledToFit().frame(width: 190).foregroundStyle(Color.ink)
                        .overlay { Capsule().fill(Color(hex: 0xFF4A26)).frame(width: 240, height: 14).rotationEffect(.degrees(-32)) }
                        .frame(maxHeight: .infinity).accessibilityHidden(true)
                    TopBar(icon: "chevron.backward", label: String(localized: "Back"), fill: .white) { dismiss() }
                }
                .frame(minHeight: 220, maxHeight: .infinity)
                VStack(alignment: .leading, spacing: 14) {
                    Text("No camera, no problem").headline(40).fixedSize(horizontal: false, vertical: true)
                    Text("Search or type any book instead. You can turn the camera on later in Settings.").hanken(17).foregroundStyle(Color.quiet)
                        .fixedSize(horizontal: false, vertical: true).padding(.bottom, 24)
                    Button("Search for a book") { path = [] }.buttonStyle(.main)
                    Button("Open iPhone Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    .buttonStyle(.soft)
                }
                .padding(20)
            }
        }
        .background(Color.white)
        .lightScreen()
    }
}

/// Comes before iPhone's own camera question. It has one button, because Apple wants its question to follow.
struct CameraQuestion: View {
    let icon: String
    let title: String
    let text: String
    let answered: (ScanView.Access) -> Void

    var body: some View {
        ScrollsWhenHuge {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    Color(hex: 0xFFD02E).edgeToEdge.padding(.top, -200)
                    Image(systemName: icon).resizable().scaledToFit().frame(width: 190).foregroundStyle(Color.ink).accessibilityHidden(true)
                }
                .frame(minHeight: 200, maxHeight: .infinity)
                VStack(alignment: .leading, spacing: 14) {
                    Text(title).headline(40).fixedSize(horizontal: false, vertical: true)
                    Text(text).hanken(17).foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
                    Button("Continue") { Task { answered(await ScanView.Access.ask()) } }.buttonStyle(.main).padding(.top, 10)
                }
                .padding(20)
            }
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
