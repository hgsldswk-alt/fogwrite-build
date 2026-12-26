import Photos
import PhotosUI
import SwiftUI

@main
struct FogWriteApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct Glass: UIViewRepresentable {
    let view: GlassView

    func makeUIView(context: Context) -> GlassView { view }

    func updateUIView(_ uiView: GlassView, context: Context) {}
}

@MainActor
final class GlassModel: ObservableObject {
    let view = GlassView(frame: .zero)
    @Published var words = String(localized: "想你了")
    @Published var touched = false
    @Published var dollShown = true
    @Published var saved = false

    init() {
        view.onTouch = { [weak self] in
            self?.touched = true
            self?.saved = false
        }
    }

    func write() {
        touched = true
        saved = false
        view.write(words)
    }

    func toggleDoll() {
        dollShown.toggle()
        view.doll.isHidden = !dollShown
    }

    func save() {
        guard let image = view.snapshot() else { return }
        Self.store(image) { [weak self] success in
            Task { @MainActor in self?.saved = success }
        }
    }

    nonisolated private static func store(_ image: UIImage, done: @escaping @Sendable (Bool) -> Void) {
        PHPhotoLibrary.shared().performChanges {
            _ = PHAssetChangeRequest.creationRequestForAsset(from: image)
        } completionHandler: { success, _ in
            done(success)
        }
    }
}

struct ContentView: View {
    @StateObject private var model = GlassModel()
    @StateObject private var recorder = Recorder()
    @State private var scenery: PhotosPickerItem?
    @State private var figure: PhotosPickerItem?
    @FocusState private var typing: Bool

    private let ink = Color(red: 0.14, green: 0.16, blue: 0.25)

    var body: some View {
        ZStack {
            Glass(view: model.view)
                .ignoresSafeArea()
                .accessibilityIdentifier("glass")
            VStack(spacing: 8) {
                if recorder.recording {
                    HStack {
                        Spacer()
                        Button { recorder.toggle() } label: { chip("停止录制", hot: true).frame(width: 120) }
                            .accessibilityIdentifier("stop")
                    }
                } else if !model.touched {
                    Text("手指在玻璃上写字")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.45), in: Capsule())
                }
                Spacer()
                if !recorder.recording { controls }
            }
            .padding(12)
        }
        .preferredColorScheme(.light)
        .onChange(of: scenery) { _, item in pick(item, asFigure: false) }
        .onChange(of: figure) { _, item in pick(item, asFigure: true) }
    }

    private var controls: some View {
        VStack(spacing: 8) {
            if let clip = recorder.clip {
                HStack(spacing: 8) {
                    ShareLink(item: clip) { chip("分享视频", hot: true) }
                    Button { recorder.clip = nil } label: { chip("关闭") }
                }
            }
            HStack(spacing: 8) {
                TextField("写个名字或一句话", text: $model.words)
                    .focused($typing)
                    .submitLabel(.done)
                    .foregroundStyle(ink)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(Color.white.opacity(0.94), in: Capsule())
                    .accessibilityIdentifier("words")
                Button {
                    typing = false
                    model.write()
                } label: { chip("帮我写").frame(width: 110) }
                    .accessibilityIdentifier("write")
            }
            HStack(spacing: 8) {
                PhotosPicker(selection: $scenery, matching: .images) { chip("换背景") }
                    .accessibilityIdentifier("scenery")
                PhotosPicker(selection: $figure, matching: .images) { chip("放我的娃") }
                    .accessibilityIdentifier("figure")
                Button { model.view.breathe() } label: { chip("哈口气") }
                    .accessibilityIdentifier("breath")
            }
            HStack(spacing: 8) {
                Button {
                    typing = false
                    recorder.toggle()
                } label: { chip("录一段", hot: true) }
                    .accessibilityIdentifier("record")
                Button { model.save() } label: { chip(model.saved ? "已存到相册" : "存图") }
                    .accessibilityIdentifier("save")
                Button { model.toggleDoll() } label: { chip(model.dollShown ? "收起娃" : "显示娃") }
                    .accessibilityIdentifier("doll")
            }
        }
    }

    private func chip(_ title: LocalizedStringKey, hot: Bool = false) -> some View {
        Text(title)
            .font(.subheadline.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .foregroundStyle(hot ? Color.white : ink)
            .background(hot ? Color(red: 1, green: 0.48, blue: 0.35) : Color.white.opacity(0.9), in: Capsule())
    }

    private func pick(_ item: PhotosPickerItem?, asFigure: Bool) {
        guard let item else { return }
        Task { @MainActor in
            defer {
                if asFigure { figure = nil } else { scenery = nil }
            }
            guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return }
            if asFigure {
                let cut = await Task.detached(priority: .userInitiated) { Cutout.subject(from: image) ?? image }.value
                model.view.use(figure: cut)
                model.dollShown = true
            } else {
                model.view.use(background: image)
            }
        }
    }
}
