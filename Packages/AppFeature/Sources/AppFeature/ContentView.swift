import PhotosUI
import SwiftUI

public struct ContentView: View {
    @State private var model = CameraViewModel()
    @State private var pickerItem: PhotosPickerItem?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    public init() {}

    public var body: some View {
        ZStack(alignment: .bottom) {
            background
                .ignoresSafeArea()
            ResultsPanel(results: model.results, errorMessage: model.errorMessage)
                .padding()
        }
        .overlay(alignment: .topTrailing) { toolbar.padding() }
        .task { await model.start() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: Task { await model.start() }
            case .background: model.stop()
            default: break
            }
        }
        .onChange(of: pickerItem) { _, item in
            Task { await loadPhoto(item) }
        }
    }

    @ViewBuilder
    private var background: some View {
        if let image = model.selectedImage {
            Color.black.overlay {
                Image(uiImage: image).resizable().scaledToFit()
            }
        } else {
            switch model.status {
            case .idle, .running:
                CameraPreview(session: model.camera.session)
            case .denied:
                ContentUnavailableView {
                    Label("Camera access needed", systemImage: "camera.fill")
                } description: {
                    Text("Allow camera access in Settings, or pick a photo instead.")
                } actions: {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            case .unavailable:
                ContentUnavailableView(
                    "Camera unavailable",
                    systemImage: "camera.slash",
                    description: Text("Pick a photo to classify it.")
                )
            }
        }
    }

    private var toolbar: some View {
        HStack {
            if model.selectedImage != nil {
                Button {
                    pickerItem = nil
                    Task { await model.clearPhoto() }
                } label: {
                    Label("Live camera", systemImage: "camera")
                }
            }
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label("Pick photo", systemImage: "photo.on.rectangle")
            }
        }
        .buttonStyle(.borderedProminent)
    }

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard
            let item,
            let data = try? await item.loadTransferable(type: Data.self),
            let image = UIImage(data: data)
        else { return }
        await model.classify(image: image)
    }
}

private struct ResultsPanel: View {
    let results: [Classification]
    let errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            } else if results.isEmpty {
                Text("Point the camera at something…").foregroundStyle(.secondary)
            } else {
                // Rows are keyed by position, not by label: results change several
                // times per second, and keying by label would fade rows in and out
                // on top of each other. Labels swap instantly; values animate.
                ForEach(Array(results.enumerated()), id: \.offset) { _, result in
                    HStack {
                        Text(result.label)
                            .contentTransition(.identity)
                        Spacer()
                        Text(result.confidence, format: .percent.precision(.fractionLength(0)))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(result.confidence)))
                    }
                    ProgressView(value: Double(result.confidence))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .animation(.easeOut(duration: 0.2), value: results)
    }
}
