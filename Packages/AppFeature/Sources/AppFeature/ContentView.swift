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
                .overlay {
                    BoxesOverlay(
                        objects: model.objects,
                        imageSize: model.imageSize,
                        contentMode: model.selectedImage == nil ? .fill : .fit
                    )
                }
                .ignoresSafeArea()
            ObjectsPanel(objects: model.objects, errorMessage: model.errorMessage)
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
                    description: Text("Pick a photo to find objects in it.")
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
        await model.analyze(image: image)
    }
}

enum BoxPalette {
    static let colors: [Color] = [.yellow, .green, .cyan, .pink, .orange]

    static func color(for index: Int) -> Color {
        colors[abs(index) % colors.count]
    }
}

private func confidenceText(_ object: DetectedObject) -> String {
    guard let confidence = object.classification?.confidence else { return object.title }
    return "\(object.title) \(Int((confidence * 100).rounded()))%"
}

private struct BoxesOverlay: View {
    let objects: [DetectedObject]
    let imageSize: CGSize
    let contentMode: BoxGeometry.ContentMode

    var body: some View {
        GeometryReader { proxy in
            ForEach(objects) { object in
                let rect = BoxGeometry.viewRect(
                    for: object.boundingBox,
                    imageSize: imageSize,
                    viewSize: proxy.size,
                    contentMode: contentMode
                )
                let color = BoxPalette.color(for: object.id)
                RoundedRectangle(cornerRadius: 8)
                    .stroke(color, lineWidth: 3)
                    .overlay(alignment: .topLeading) {
                        Text(confidenceText(object))
                            .font(.caption.bold())
                            .foregroundStyle(.black)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(color, in: Capsule())
                            .padding(6)
                    }
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            }
        }
        .allowsHitTesting(false)
        .animation(.easeOut(duration: 0.2), value: objects)
    }
}

private struct ObjectsPanel: View {
    let objects: [DetectedObject]
    let errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            } else if objects.isEmpty {
                Text("Looking for objects…").foregroundStyle(.secondary)
            } else {
                ForEach(objects) { object in
                    HStack {
                        Circle()
                            .fill(BoxPalette.color(for: object.id))
                            .frame(width: 12, height: 12)
                        Text(object.title)
                        Spacer()
                        if let confidence = object.classification?.confidence {
                            Text(confidence, format: .percent.precision(.fractionLength(0)))
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
