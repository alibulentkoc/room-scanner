import Foundation
import RoomPlan

struct SavedScan: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    let date: Date
}

/// Each scan is a folder in Documents, so it is also visible in the Files app.
@MainActor
final class ScanStore: ObservableObject {
    @Published private(set) var scans: [SavedScan] = []

    private let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Scans", isDirectory: true)

    init() {
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        reload()
    }

    func folder(_ scan: SavedScan) -> URL {
        root.appendingPathComponent(scan.id.uuidString, isDirectory: true)
    }

    func modelURL(_ scan: SavedScan) -> URL {
        folder(scan).appendingPathComponent("room.usdz")
    }

    func room(_ scan: SavedScan) -> CapturedRoom? {
        guard let data = try? Data(contentsOf: folder(scan).appendingPathComponent("room.json")) else { return nil }
        return try? JSONDecoder().decode(CapturedRoom.self, from: data)
    }

    func save(_ room: CapturedRoom, name: String) throws -> SavedScan {
        let scan = SavedScan(id: UUID(), name: name, date: Date())
        let dir = folder(scan)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // Save the raw measurements first. They survive even if the 3D export fails.
        try JSONEncoder().encode(room).write(to: dir.appendingPathComponent("room.json"))
        try writeInfo(scan)
        reload()
        try room.export(to: modelURL(scan), exportOptions: .mesh)
        return scan
    }

    func rename(_ scan: SavedScan, to name: String) {
        var copy = scan
        copy.name = name
        try? writeInfo(copy)
        reload()
    }

    func delete(_ scan: SavedScan) {
        try? FileManager.default.removeItem(at: folder(scan))
        reload()
    }

    private func writeInfo(_ scan: SavedScan) throws {
        try JSONEncoder().encode(scan).write(to: folder(scan).appendingPathComponent("info.json"))
    }

    private func reload() {
        let dirs = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        scans = dirs.compactMap { dir in
            guard let data = try? Data(contentsOf: dir.appendingPathComponent("info.json")) else { return nil }
            return try? JSONDecoder().decode(SavedScan.self, from: data)
        }
        .sorted { $0.date > $1.date }
    }
}
