import SwiftUI
import PhotosUI
import ImageIO

@MainActor
final class BrandProfile: ObservableObject {
    @Published private(set) var design = QuoteDesign()
    private let file = URL.applicationSupportDirectory.appending(path: "TeklifTasarimi.json")
    private var readable = true

    init() {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            design = try JSONDecoder().decode(QuoteDesign.self, from: Data(contentsOf: file)).unsigned
        } catch { readable = false }
    }

    func save(_ value: QuoteDesign) -> Bool {
        guard readable else { return false }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(value.unsigned).write(to: file, options: [.atomic, .completeFileProtection])
            design = value.unsigned
            return true
        } catch { return false }
    }
}

struct DesignEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var design: QuoteDesign
    let profile: Bool
    let apply: (QuoteDesign) -> Bool
    @State private var drawing = false
    @State private var failed = false
    @State private var loadingLogo = false
    @State private var loadingSignature = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Şablon", selection: $design.template) {
                        ForEach(QuoteTemplate.allCases) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented)
                    switch design.template {
                    case .modern: Label("Zümrüt yeşili ve sade çizgiler", systemImage: "rectangle.split.2x1")
                    case .corporate: Label("Lacivert başlık ve mavi vurgular", systemImage: "rectangle.topthird.inset.filled")
                    case .classic: Label("Bordo başlık ve klasik yazı", systemImage: "textformat")
                    }
                } header: { Text("PDF şablonu") }
                Section {
                    ArtworkPicker(label: "Logo", image: $design.logo, loading: $loadingLogo)
                } header: { Text("İşletme logosu") } footer: {
                    Text(profile ? "Seçtiğin logo ve şablon bu iPhone’da yeni teklifler için kullanılır."
                         : "Değişiklikler yalnızca bu teklif için geçerli.")
                }
                if !profile {
                    Section {
                        ArtworkPicker(label: "İmza", image: $design.signature, loading: $loadingSignature)
                        Button { drawing = true } label: { Label("İmza çiz", systemImage: "signature") }
                            .disabled(loadingSignature)
                    } header: { Text("Yetkili imzası") } footer: {
                        Text("İmza görseli sadece bu teklifle saklanır. Nitelikli elektronik imza değildir.")
                    }
                }
            }
            .navigationTitle(profile ? "Varsayılan tasarım" : "PDF tasarımı")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uygula") {
                        if apply(design) { dismiss() } else { failed = true }
                    }.disabled(loadingLogo || loadingSignature)
                }
            }
            .sheet(isPresented: $drawing) { SignatureSheet { design.signature = $0 } }
            .alert("Tasarım kaydedilemedi", isPresented: $failed) {
                Button("Tamam", role: .cancel) {}
            } message: { Text("Dosya erişimini ve iPhone’daki boş alanı kontrol et.") }
        }
    }
}

private struct ArtworkPicker: View {
    let label: String
    @Binding var image: Data?
    @Binding var loading: Bool
    @State private var selection: PhotosPickerItem?
    @State private var failed = false

    var body: some View {
        if let image, let photo = UIImage(data: image) {
            Image(uiImage: photo).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: 88)
                .padding(8).background(.white, in: RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel(label)
        }
        PhotosPicker(selection: $selection, matching: .images) {
            Label(label + (image == nil ? " ekle" : " değiştir"), systemImage: "photo")
        }
        .disabled(loading)
        .task(id: selection) {
            guard let selected = selection else { return }
            loading = true; failed = false
            defer { loading = false; selection = nil }
            do {
                guard let data = try await selected.loadTransferable(type: Data.self),
                      let png = await Self.preview(data) else { failed = true; return }
                if !Task.isCancelled { image = png }
            } catch { if !Task.isCancelled { failed = true } }
        }
        if loading { ProgressView("Görsel hazırlanıyor") }
        if image != nil {
            Button(label == "Logo" ? "Logoyu kaldır" : "İmzayı kaldır", role: .destructive) { image = nil }
                .disabled(loading)
        }
        if failed { Text("Görsel açılamadı. Başka bir fotoğraf seç.").font(.caption).foregroundStyle(.red) }
    }

    // Decode at a bounded size, normalize orientation and strip source metadata.
    nonisolated private static func preview(_ data: Data) async -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 800
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage).pngData()
    }
}

private struct SignatureSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (Data) -> Void
    @State private var strokes: [[CGPoint]] = []
    @State private var current: [CGPoint] = []
    private let ink = UIColor(red: 0.06, green: 0.16, blue: 0.35, alpha: 1)

    private func path(_ points: [CGPoint], size: CGSize) -> CGPath {
        let path = CGMutablePath()
        let scaled = points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
        path.addLines(between: scaled)
        return path
    }

    private func save() {
        let size = CGSize(width: 900, height: 350)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let png = UIGraphicsImageRenderer(size: size, format: format).pngData { renderer in
            let cg = renderer.cgContext
            cg.setStrokeColor(ink.cgColor)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.setLineWidth(5)
            for stroke in strokes {
                cg.addPath(path(stroke, size: size))
                cg.strokePath()
            }
        }
        onSave(png)
        dismiss()
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Parmağınla beyaz alana imza at.").foregroundStyle(.secondary)
                GeometryReader { bounds in
                    Canvas { ctx, size in
                        for line in strokes + [current] where line.count > 1 {
                            ctx.stroke(Path(path(line, size: size)), with: .color(Color(uiColor: ink)),
                                       style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        }
                    }
                    .background(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                        let x = value.location.x / max(bounds.size.width, 1)
                        let y = value.location.y / max(bounds.size.height, 1)
                        current.append(CGPoint(x: min(1, max(0, x)), y: min(1, max(0, y))))
                    }.onEnded { _ in
                        if current.count > 1 { strokes.append(current) }
                        current = []
                    })
                }.aspectRatio(900.0 / 350.0, contentMode: .fit)
                HStack {
                    Button("Geri al") { _ = strokes.popLast() }
                    Spacer()
                    Button("Temizle", role: .destructive) { strokes.removeAll() }
                }.disabled(strokes.isEmpty)
                Spacer()
            }
            .padding().background(Brand.background)
            .navigationTitle("İmza çiz").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Kullan") { save() }.disabled(strokes.isEmpty) }
            }
        }
        .interactiveDismissDisabled(!strokes.isEmpty)
    }
}
