import SwiftUI
import RoomPlan

struct HomeView: View {
    @EnvironmentObject private var store: ScanStore
    @State private var showGuide = false
    @State private var showScan = false
    @State private var path: [SavedScan] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    if RoomCaptureSession.isSupported {
                        Button {
                            showGuide = true
                        } label: {
                            Label("Scan a room", systemImage: "viewfinder")
                                .font(.title3.bold())
                                .frame(maxWidth: .infinity, minHeight: 52)
                        }
                        .buttonStyle(.borderedProminent)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    } else {
                        Text("This device has no LiDAR scanner. Room scanning needs an iPhone Pro (12 Pro or later) or an iPad Pro with LiDAR.")
                    }
                }
                Section("Saved rooms") {
                    if store.scans.isEmpty {
                        Text("No rooms yet. Your first scan takes about 2 minutes.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.scans) { scan in
                        NavigationLink(value: scan) {
                            VStack(alignment: .leading) {
                                Text(scan.name).font(.headline)
                                Text(scan.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        offsets.map { store.scans[$0] }.forEach(store.delete)
                    }
                }
            }
            .navigationTitle("Room Scanner")
            .navigationDestination(for: SavedScan.self) { ResultView(scan: $0) }
            .sheet(isPresented: $showGuide) {
                GuideView {
                    showGuide = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { showScan = true }
                }
            }
            .fullScreenCover(isPresented: $showScan) {
                ScanView { saved in
                    showScan = false
                    if let saved { path = [saved] }
                }
            }
        }
    }
}

struct GuideView: View {
    let start: () -> Void

    private let steps: [(String, String, String)] = [
        ("lightbulb", "Prepare", "Turn on the lights. Open the curtains. Close the doors. Move people and pets out."),
        ("figure.stand", "Start at a corner", "Stand 1 to 2 m from a wall. Hold the phone upright at chest height."),
        ("arrow.triangle.2.circlepath", "Go around once", "Move slowly along the walls. Keep the white lines on screen following the edges."),
        ("arrow.up.and.down", "Look up and down", "At every wall, tilt to see where it meets the floor and the ceiling."),
        ("checkmark.circle", "Close the loop", "End where you started. Check the small 3D model for gaps, then tap Finish.")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Before you scan").font(.largeTitle.bold())
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(steps, id: \.1) { step in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: step.0)
                                .font(.title2)
                                .frame(width: 34)
                                .foregroundStyle(.tint)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(step.1).font(.headline)
                                Text(step.2)
                            }
                        }
                    }
                    Text("Large mirrors and glass walls can confuse the scanner. Cover them if you can.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Button(action: start) {
                Text("Start scanning").font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
    }
}
