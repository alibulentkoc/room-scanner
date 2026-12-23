import SwiftUI
import RoomPlan
import AVFoundation

struct ScanView: View {
    @EnvironmentObject private var store: ScanStore
    @StateObject private var model = ScanModel()
    @State private var allowed: Bool?
    @State private var name = "Room"
    @State private var confirmCancel = false
    let done: (SavedScan?) -> Void

    var body: some View {
        Group {
            switch allowed {
            case true?:
                scanner
            case false?:
                VStack(spacing: 16) {
                    Text("Camera access is off").font(.title2.bold())
                    Text("Open Settings, allow the camera for Room Scanner, then scan again.")
                        .multilineTextAlignment(.center)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Close") { done(nil) }
                }
                .padding()
            case nil:
                ProgressView()
            }
        }
        .task { allowed = await AVCaptureDevice.requestAccess(for: .video) }
    }

    private var scanner: some View {
        ZStack {
            RoomCaptureContainer(model: model).ignoresSafeArea()
            VStack {
                HStack {
                    Button("Cancel") { confirmCancel = true }
                        .buttonStyle(.bordered)
                        .background(.regularMaterial, in: Capsule())
                    Spacer()
                }
                if model.phase == .scanning {
                    Text(model.tip)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
                Spacer()
                controls
            }
            .padding()
        }
        .confirmationDialog("Discard this scan?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Discard", role: .destructive) { done(nil) }
        }
    }

    @ViewBuilder private var controls: some View {
        switch model.phase {
        case .scanning:
            VStack(spacing: 10) {
                HStack {
                    count("Walls", model.walls)
                    count("Doors", model.doors)
                    count("Windows", model.windows)
                    count("Objects", model.objects)
                }
                Button { model.finish() } label: {
                    Text(model.walls < 3 ? "Keep scanning, find more walls" : "Finish")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.walls < 3)
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        case .processing:
            ProgressView("Building the room...")
                .padding(20)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        case .review:
            VStack(spacing: 10) {
                if let problem = model.problem {
                    Text(problem).multilineTextAlignment(.center)
                }
                if let room = model.room {
                    TextField("Room name", text: $name).textFieldStyle(.roundedBorder)
                    Button { save(room) } label: {
                        Text("Save and see results").font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button("Close") { done(nil) }.buttonStyle(.borderedProminent)
                }
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private func count(_ title: String, _ value: Int) -> some View {
        VStack {
            Text("\(value)").font(.title2.bold()).monospacedDigit()
            Text(title).font(.caption)
        }
        .frame(maxWidth: .infinity)
    }

    private func save(_ room: CapturedRoom) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            done(try store.save(room, name: trimmed.isEmpty ? "Room" : trimmed))
        } catch {
            model.problem = "The 3D file could not be written: \(error.localizedDescription). Measurements are kept under Saved rooms if they were stored."
        }
    }
}
