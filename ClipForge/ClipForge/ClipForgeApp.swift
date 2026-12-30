import SwiftUI
import PhotosUI
import AVFoundation
import AVKit
import UniformTypeIdentifiers

@main
struct ClipForgeApp: App {
    var body: some Scene {
        WindowGroup { EditorView() }
    }
}

private enum Ink {
    static let canvas = Color(red: 0.055, green: 0.065, blue: 0.078)
    static let panel = Color(red: 0.105, green: 0.12, blue: 0.14)
    static let muted = Color(red: 0.53, green: 0.58, blue: 0.62)
    static let lime = Color(red: 0.74, green: 0.96, blue: 0.24)
    static let cyan = Color(red: 0.23, green: 0.83, blue: 0.91)
}

struct EditorView: View {
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var isPickerPresented = false
    @State private var clips: [ClipAsset] = []
    @State private var selectedClipID: UUID?
    @State private var selectedTool = "Клипы"
    @State private var isExporting = false
    @State private var exportURL: URL?
    @State private var errorText: String?
    @State private var brightness: Double = 0
    @State private var contrast: Double = 1
    @State private var saturation: Double = 1

    private let tools = ["Клипы", "Цвет", "Текст", "Переход", "Звук"]
    private var selectedClip: ClipAsset? { clips.first { $0.id == selectedClipID } }
    private var totalSeconds: Double { clips.reduce(0) { $0 + $1.duration } }

    var body: some View {
        ZStack {
            Ink.canvas.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                preview
                timeline
                toolShelf
                bottomBar
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: selectedItems) { _, items in Task { await importItems(items) } }
        .photosPicker(isPresented: $isPickerPresented, selection: $selectedItems, maxSelectionCount: 12, matching: .videos)
        .alert("Не удалось выполнить действие", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("Понятно", role: .cancel) { errorText = nil }
        } message: { Text(errorText ?? "") }
        .sheet(item: Binding(get: { exportURL.map(ExportDocument.init) }, set: { exportURL = $0?.url })) { document in
            ShareSheet(items: [document.url])
                .presentationDetents([.medium, .large])
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {} label: { Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white).frame(width: 42, height: 42).background(Ink.panel, in: Circle()) }
            VStack(alignment: .leading, spacing: 2) {
                Text("Новый проект").font(.system(size: 16, weight: .semibold))
                Text(clips.isEmpty ? "Добавьте видео, чтобы начать" : "\(clips.count) клипа · \(timecode(totalSeconds))")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.muted)
            }
            Spacer()
            Button { Task { await exportMovie() } } label: {
                HStack(spacing: 6) { if isExporting { ProgressView().tint(Ink.canvas) } else { Image(systemName: "arrow.up.right") }; Text(isExporting ? "Рендер" : "Экспорт") }
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(Ink.canvas).padding(.horizontal, 15).frame(height: 40).background(Ink.lime, in: Capsule())
            }.disabled(clips.isEmpty || isExporting)
        }.padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 13)
    }

    private var preview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18).fill(Color.black)
            if let clip = selectedClip {
                VideoPlayer(player: AVPlayer(url: clip.url))
                    .aspectRatio(contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 18))
            } else {
                VStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 17).fill(Ink.panel).frame(width: 66, height: 66).rotationEffect(.degrees(-8))
                        Image(systemName: "film.stack").font(.system(size: 27, weight: .light)).foregroundStyle(Ink.lime)
                    }
                    Text("Кадр появится здесь").font(.system(size: 15, weight: .semibold))
                    Text("Импортируйте видео из медиатеки").font(.system(size: 12)).foregroundStyle(Ink.muted)
                    PhotosPicker(selection: $selectedItems, maxSelectionCount: 12, matching: .videos) {
                        Label("Выбрать видео", systemImage: "plus").font(.system(size: 13, weight: .bold)).foregroundStyle(Ink.canvas).padding(.horizontal, 17).frame(height: 40).background(Ink.lime, in: Capsule())
                    }.padding(.top, 2)
                }
            }
            VStack { HStack { Spacer(); Text("9:16").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.8)).padding(.horizontal, 9).padding(.vertical, 6).background(.black.opacity(0.48), in: Capsule()) }; Spacer() }.padding(12)
        }
        .frame(height: 250).padding(.horizontal, 18)
    }

    private var timeline: some View {
        VStack(spacing: 13) {
            HStack {
                Text("ТАЙМЛАЙН").font(.system(size: 10, weight: .bold)).tracking(1.2).foregroundStyle(Ink.muted)
                Spacer()
                Text(timecode(totalSeconds)).font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(.white.opacity(0.78))
                    Button { isPickerPresented = true } label: { Image(systemName: "plus").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.canvas).frame(width: 27, height: 27).background(Ink.lime, in: Circle()) }
                        .accessibilityLabel("Добавить видео")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    if clips.isEmpty {
                        Button { isPickerPresented = true } label: {
                            HStack(spacing: 9) { Image(systemName: "plus.rectangle"); Text("Добавить клипы") }.font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.muted).frame(width: 165, height: 66).background(Ink.panel.opacity(0.75), in: RoundedRectangle(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(.white.opacity(0.12)))
                        }
                    } else {
                        ForEach(clips) { clip in
                            ClipTile(clip: clip, active: selectedClipID == clip.id) { selectedClipID = clip.id }
                        }
                    }
                }.padding(.vertical, 2)
            }
            HStack(spacing: 5) { ForEach(0..<36, id: \.self) { i in Capsule().fill(i % 5 == 0 ? Ink.muted.opacity(0.7) : Ink.muted.opacity(0.25)).frame(width: 1, height: i % 5 == 0 ? 8 : 4) } }
                .frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .leading) { Rectangle().fill(Ink.lime).frame(width: 2, height: 17).offset(y: -2) }
        }.padding(.top, 18).padding(.horizontal, 18).padding(.bottom, 15)
    }

    @ViewBuilder private var toolShelf: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 0) {
                ForEach(tools, id: \.self) { tool in
                    Button { selectedTool = tool } label: {
                        VStack(spacing: 8) {
                            Image(systemName: icon(for: tool)).font(.system(size: 17, weight: .medium))
                            Text(tool).font(.system(size: 10, weight: .semibold))
                            Capsule().fill(selectedTool == tool ? Ink.lime : .clear).frame(width: 21, height: 2)
                        }.foregroundStyle(selectedTool == tool ? Ink.lime : Ink.muted).frame(maxWidth: .infinity)
                    }
                }
            }
            if selectedTool == "Цвет" {
                VStack(spacing: 10) {
                    SliderRow(title: "Яркость", value: $brightness, range: -0.5...0.5)
                    SliderRow(title: "Контраст", value: $contrast, range: 0.5...1.8)
                    SliderRow(title: "Насыщенность", value: $saturation, range: 0...2)
                }.padding(.horizontal, 3)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 9) {
                        switch selectedTool {
                        case "Клипы":
                            effectChip("Добавить клип", icon: "plus", selected: false) { isPickerPresented = true }
                            effectChip("Разделить", icon: "scissors", selected: false) { errorText = "Выберите точку разреза на таймлайне. Разделение будет доступно после добавления маркера воспроизведения." }
                            effectChip("Удалить", icon: "trash", selected: false) { if let id = selectedClipID { clips.removeAll { $0.id == id }; selectedClipID = clips.first?.id } }
                        case "Текст":
                            effectChip("Заголовок", icon: "textformat", selected: false) { errorText = "Текстовые титры добавим в следующей версии." }
                            effectChip("Субтитры", icon: "captions.bubble", selected: false) { errorText = "Добавление субтитров будет доступно в следующей версии." }
                        case "Переход":
                            effectChip("Растворение", icon: "circle.lefthalf.filled", selected: false) { errorText = "Переходы между клипами добавим в следующей версии." }
                            effectChip("Вспышка", icon: "sun.max", selected: false) { errorText = "Переходы между клипами добавим в следующей версии." }
                        case "Звук":
                            effectChip("Музыка", icon: "music.note", selected: false) { errorText = "Импорт аудио будет доступен в следующей версии." }
                            effectChip("Громкость", icon: "speaker.wave.2", selected: false) { errorText = "Выберите клип, чтобы настроить громкость." }
                        default:
                            ForEach(["Оригинал", "Плёнка", "Холодный", "Тёплый", "Моно", "Закат"], id: \.self) { name in effectChip(name, icon: "circle.lefthalf.filled", selected: name == "Оригинал") { } }
                        }
                    }
                }
            }
        }.padding(.top, 15).padding(.horizontal, 18).padding(.bottom, 12).background(Ink.panel.opacity(0.45))
    }

    private var bottomBar: some View {
        HStack {
            Button {} label: { Image(systemName: "arrow.uturn.backward").font(.system(size: 16, weight: .medium)).foregroundStyle(Ink.muted).frame(width: 42, height: 42) }
            Button {} label: { Image(systemName: "arrow.uturn.forward").font(.system(size: 16, weight: .medium)).foregroundStyle(Ink.muted.opacity(0.5)).frame(width: 42, height: 42) }
            Spacer()
            Text("1080p · 30 к/с").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.muted)
            Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(Ink.muted)
        }.padding(.horizontal, 14).padding(.vertical, 4)
    }

    private func effectChip(_ title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) { Image(systemName: icon).font(.system(size: 12, weight: .medium)); Text(title).font(.system(size: 11, weight: .semibold)) }
                .foregroundStyle(selected ? Ink.lime : .white.opacity(0.78)).padding(.horizontal, 12).frame(height: 34).background(selected ? Ink.lime.opacity(0.12) : Ink.panel, in: Capsule())
                .overlay(Capsule().stroke(selected ? Ink.lime.opacity(0.42) : .white.opacity(0.07), lineWidth: 1))
        }
    }

    private func icon(for tool: String) -> String {
        switch tool { case "Клипы": "film"; case "Цвет": "slider.horizontal.3"; case "Текст": "textformat"; case "Переход": "square.2.layers.3d"; default: "waveform" }
    }
    private func timecode(_ seconds: Double) -> String { let n = max(0, Int(seconds.rounded(.down))); return String(format: "%02d:%02d", n / 60, n % 60) }

    @MainActor private func importItems(_ items: [PhotosPickerItem]) async {
        for item in items {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else { continue }
                let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? "mov"
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("clip-\(UUID().uuidString).\(ext)")
                try data.write(to: url, options: .atomic)
                let asset = AVURLAsset(url: url)
                let duration = try await asset.load(.duration).seconds
                let clip = ClipAsset(url: url, duration: duration.isFinite ? duration : 0)
                clips.append(clip)
                if selectedClipID == nil { selectedClipID = clip.id }
            } catch { errorText = "Не удалось импортировать видео: \(error.localizedDescription)" }
        }
        selectedItems = []
    }

    @MainActor private func exportMovie() async {
        guard !clips.isEmpty else { return }
        isExporting = true
        defer { isExporting = false }
        do {
            let composition = AVMutableComposition()
            guard let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw ExportError.track }
            let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
            var cursor = CMTime.zero
            var renderSize = CGSize(width: 1080, height: 1920)
            for clip in clips {
                let asset = AVURLAsset(url: clip.url)
                let duration = try await asset.load(.duration)
                guard let source = try await asset.loadTracks(withMediaType: .video).first else { continue }
                try videoTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: source, at: cursor)
                if let sourceAudio = try await asset.loadTracks(withMediaType: .audio).first { try? audioTrack?.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: sourceAudio, at: cursor) }
                let naturalSize = try await source.load(.naturalSize)
                let transform = try await source.load(.preferredTransform)
                let oriented = CGRect(origin: .zero, size: naturalSize).applying(transform)
                renderSize = CGSize(width: abs(oriented.width), height: abs(oriented.height))
                cursor = CMTimeAdd(cursor, duration)
            }
            let output = FileManager.default.temporaryDirectory.appendingPathComponent("ClipForge-\(UUID().uuidString).mp4")
            guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else { throw ExportError.exporter }
            exporter.outputURL = output
            exporter.outputFileType = .mp4
            exporter.shouldOptimizeForNetworkUse = true
            let instruction = AVMutableVideoCompositionInstruction()
            instruction.timeRange = CMTimeRange(start: .zero, duration: composition.duration)
            let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
            let firstAsset = AVURLAsset(url: clips[0].url)
            if let firstTrack = try await firstAsset.loadTracks(withMediaType: .video).first {
                let size = try await firstTrack.load(.naturalSize)
                let transform = try await firstTrack.load(.preferredTransform)
                let transformed = CGRect(origin: .zero, size: size).applying(transform)
                let offset = CGAffineTransform(translationX: -transformed.minX, y: -transformed.minY)
                layer.setTransform(transform.concatenating(offset), at: .zero)
            }
            instruction.layerInstructions = [layer]
            let videoComposition = AVMutableVideoComposition()
            videoComposition.renderSize = renderSize
            videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
            videoComposition.instructions = [instruction]
            exporter.videoComposition = videoComposition
            try await exporter.export(to: output, as: .mp4)
            exportURL = output
        } catch { errorText = "Экспорт не завершился: \(error.localizedDescription)" }
    }
}

private struct ClipAsset: Identifiable {
    let id = UUID()
    let url: URL
    let duration: Double
}

private struct ClipTile: View {
    let clip: ClipAsset
    let active: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: 9).fill(Color(red: 0.15, green: 0.22, blue: 0.21))
                HStack(spacing: 3) { ForEach(0..<9, id: \.self) { i in RoundedRectangle(cornerRadius: 2).fill([Color(red: 0.3, green: 0.45, blue: 0.39), Color(red: 0.22, green: 0.34, blue: 0.33), Color(red: 0.39, green: 0.42, blue: 0.26)][i % 3]).frame(width: 18, height: CGFloat(27 + (i % 4) * 5)) } }.frame(maxWidth: .infinity, maxHeight: .infinity)
                Text(String(format: "%.0f сек", clip.duration)).font(.system(size: 9, weight: .bold)).foregroundStyle(.white).padding(5).background(.black.opacity(0.52), in: Capsule()).padding(5)
            }.frame(width: 112, height: 66).clipShape(RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).stroke(active ? Ink.lime : .clear, lineWidth: 2))
        }.buttonStyle(.plain)
    }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var body: some View {
        HStack(spacing: 10) {
            Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.8)).frame(width: 90, alignment: .leading)
            Slider(value: $value, in: range).tint(Ink.lime)
            Text(String(format: "%.1f", value)).font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(Ink.muted).frame(width: 30, alignment: .trailing)
        }
    }
}

private struct ExportDocument: Identifiable {
    let id = UUID()
    let url: URL
    init(url: URL) { self.url = url }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

private enum ExportError: LocalizedError {
    case track, exporter
    var errorDescription: String? { switch self { case .track: "Не удалось создать видеодорожку."; case .exporter: "Не удалось запустить видеокодировщик." } }
}
