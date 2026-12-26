import BookstrataCore
import PhotosUI
import SwiftUI

/// What the reader is typing, before it becomes a book.
struct Draft: Codable, Equatable {
    var title = ""
    var author = ""
    var pages = ""
    /// Nil lets the app choose from the title.
    var cover: Int?
    var photo: String?

    var isComplete: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init(title: String) { self.title = title }

    init(_ book: Book) {
        title = book.title
        author = book.author
        pages = book.pages.map { $0.formatted(.number.grouping(.never)) } ?? ""
        cover = book.cover
        photo = book.photo
    }

    // A new book that is only half typed is kept until it is added or left on purpose.
    private static let key = "halfTypedBook"
    static var kept: Draft? { UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Draft.self, from: $0) } }
    static func forget() { UserDefaults.standard.removeObject(forKey: key) }
    func keep() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Draft.key) }

    func book(isbn: String? = nil) -> Book {
        Book(title: title, author: author, pages: Int(typed: pages), isbn: isbn, shelf: .wantToRead, cover: cover, photo: photo)
    }
}

struct BookFields: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: Draft
    @State private var picked: PhotosPickerItem?
    @State private var takingPhoto = false
    @State private var camera = ScanView.Access.current

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 20) {
                CoverView(book: draft.book(), width: 104)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Cover").hanken(16, .bold)
                    if draft.photo == nil {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button { takePhoto() } label: { small(String(localized: "Take a photo of it")) }
                        }
                        PhotosPicker(selection: $picked, matching: .images) { small(String(localized: "Choose a photo")) }
                    } else {
                        Button { draft.photo = nil } label: { small(String(localized: "Use a drawn cover")) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if draft.photo == nil { colors }
            Field(label: String(localized: "Title"), text: $draft.title)
            Field(label: String(localized: "Author (optional)"), text: $draft.author)
            Field(label: String(localized: "Pages (optional)"), text: $draft.pages, number: true)
        }
        .foregroundStyle(Color.ink)
        .onChange(of: draft.pages) { _, new in
            let digits = String(new.filter(\.isNumber).prefix(5))
            if digits != new { draft.pages = digits }
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { use(image) } else { model.problem = String(localized: "That photo didn’t open.") }
                picked = nil
            }
        }
        .fullScreenCover(isPresented: $takingPhoto) {
            if camera == .allowed {
                CameraPhoto { if let image = $0 { use(image) }; takingPhoto = false }.ignoresSafeArea()
            } else {
                CameraQuestion(icon: "camera.fill", title: String(localized: "Photograph your copy"), text: String(localized: "The photo becomes the book’s cover in your stack. It stays on your iPhone.")) { answer in
                    camera = answer
                    if answer == .refused { takingPhoto = false }
                }
            }
        }
    }

    private func takePhoto() {
        camera = .current
        if camera == .refused {
            model.problem = String(localized: "The camera is off for this app. Turn it on in iPhone Settings, or choose a photo instead.")
        } else {
            takingPhoto = true
        }
    }

    private func use(_ image: UIImage) {
        do { draft.photo = try model.photos.save(image) } catch { model.problem = String(localized: "That photo didn’t save. Your iPhone may be out of space.") }
    }

    private func small(_ title: String) -> some View {
        Text(title).hanken(16, .bold).foregroundStyle(Color.ink).frame(maxWidth: .infinity, minHeight: 46).background(Color.panel, in: RoundedRectangle(cornerRadius: 12))
    }

    private var colors: some View {
        let current = draft.book().coverIndex
        return ScrollViewReader { row in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Design.all.indices, id: \.self) { index in
                        Button { draft.cover = index } label: {
                            Circle().fill(Design.all[index].band).frame(width: 40, height: 40).padding(5)
                                .overlay { if index == current { Circle().strokeBorder(Color.brand, lineWidth: 3) } }
                        }
                        .accessibilityLabel("Cover \(index + 1)").accessibilityAddTraits(index == current ? .isSelected : [])
                    }
                }
            }
            .scrollClipDisabled()
            .onAppear { row.scrollTo(current, anchor: .center) }
            .onChange(of: current) { _, new in withAnimation { row.scrollTo(new, anchor: .center) } }
        }
    }
}

/// Apple's own camera screen, for one cover photo.
private struct CameraPhoto: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let done: (UIImage?) -> Void
        init(done: @escaping (UIImage?) -> Void) { self.done = done }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
