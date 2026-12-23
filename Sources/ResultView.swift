import SwiftUI
import RoomPlan
import QuickLook

struct ResultView: View {
    @EnvironmentObject private var store: ScanStore
    @Environment(\.dismiss) private var dismiss
    let scan: SavedScan

    @State private var plan: FloorPlan?
    @State private var failed = false
    @State private var preview: URL?
    @State private var planImage: URL?
    @State private var table: URL?
    @State private var confirmDelete = false
    @State private var renaming = false
    @State private var name = ""

    var body: some View {
        List {
            if let plan {
                Section {
                    FloorPlanView(plan: plan)
                        .frame(height: 340)
                        .listRowInsets(EdgeInsets())
                    if hasModel {
                        Button { preview = store.modelURL(scan) } label: {
                            Label("View in 3D and AR", systemImage: "cube").font(.headline)
                        }
                    } else {
                        Text("The 3D file is missing, but the measurements are saved.")
                    }
                } footer: {
                    Text("Lengths in meters. Orange: door. Blue: window. Check important sizes with a tape measure.")
                }
                Section("Room") {
                    if let area = plan.floorArea { row("Floor area", String(format: "%.1f m2", area)) }
                    row("Highest wall", String(format: "%.2f m", plan.wallHeight))
                    row("Wall area without openings", String(format: "%.1f m2", plan.wallArea))
                }
                surfaces("Walls", "Wall", plan.walls)
                surfaces("Doors", "Door", plan.doors)
                surfaces("Windows", "Window", plan.windows)
                if !plan.items.isEmpty {
                    Section("Furniture: width x depth x height") {
                        ForEach(plan.items) { item in
                            row(item.name, String(format: "%.2f x %.2f x %.2f m", item.size.x, item.size.z, item.size.y))
                        }
                    }
                }
                Section("Share or save") {
                    if hasModel {
                        ShareLink(item: store.modelURL(scan)) { Label("3D model (USDZ)", systemImage: "cube") }
                    }
                    if let planImage {
                        ShareLink(item: planImage) { Label("Floor plan (PNG)", systemImage: "square.split.bottomrightquarter") }
                    }
                    if let table {
                        ShareLink(item: table) { Label("Measurements (CSV)", systemImage: "tablecells") }
                    }
                }
            } else if failed {
                Text("This scan could not be opened.")
            } else {
                ProgressView()
            }
            Section {
                Button("Rename") { name = scan.name; renaming = true }
                Button("Delete this room", role: .destructive) { confirmDelete = true }
            }
        }
        .navigationTitle(store.scans.first { $0.id == scan.id }?.name ?? scan.name)
        .navigationBarTitleDisplayMode(.inline)
        .quickLookPreview($preview)
        .confirmationDialog("Delete this room and its files?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { store.delete(scan); dismiss() }
        }
        .alert("Rename room", isPresented: $renaming) {
            TextField("Room name", text: $name)
            Button("Save") { if !name.isEmpty { store.rename(scan, to: name) } }
            Button("Cancel", role: .cancel) {}
        }
        .onAppear(perform: load)
    }

    private var hasModel: Bool { FileManager.default.fileExists(atPath: store.modelURL(scan).path) }

    private func row(_ title: String, _ value: String) -> some View {
        LabeledContent(title) { Text(value).monospacedDigit() }
    }

    @ViewBuilder private func surfaces(_ title: String, _ single: String, _ list: [FloorPlan.Segment]) -> some View {
        if !list.isEmpty {
            Section("\(title): width x height") {
                ForEach(Array(list.enumerated()), id: \.element.id) { index, s in
                    row("\(single) \(index + 1)", String(format: "%.2f x %.2f m", s.length, s.height))
                }
            }
        }
    }

    private func load() {
        guard plan == nil else { return }
        guard let room = store.room(scan) else { failed = true; return }
        let result = FloorPlan(room)
        plan = result
        let dir = store.folder(scan)
        let csvURL = dir.appendingPathComponent("measurements.csv")
        if (try? result.csv.write(to: csvURL, atomically: true, encoding: .utf8)) != nil { table = csvURL }
        let renderer = ImageRenderer(content: FloorPlanView(plan: result).frame(width: 900, height: 900))
        renderer.scale = 2
        let pngURL = dir.appendingPathComponent("floor-plan.png")
        if let data = renderer.uiImage?.pngData(), (try? data.write(to: pngURL)) != nil { planImage = pngURL }
    }
}
