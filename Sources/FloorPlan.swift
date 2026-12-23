import SwiftUI
import RoomPlan
import simd

/// A 2D plan computed from the RoomPlan result. Units are meters, seen from above.
struct FloorPlan {
    struct Segment: Identifiable {
        let id = UUID()
        let a: CGPoint
        let b: CGPoint
        let height: Double
        var length: Double { hypot(b.x - a.x, b.y - a.y) }
    }

    struct Item: Identifiable {
        let id = UUID()
        let name: String
        let corners: [CGPoint]
        let size: SIMD3<Float>
    }

    var walls: [Segment] = []
    var doors: [Segment] = []
    var windows: [Segment] = []
    var openings: [Segment] = []
    var items: [Item] = []
    var bounds: CGRect = .zero
    var floorArea: Double?

    var wallHeight: Double { walls.map(\.height).max() ?? 0 }
    var wallArea: Double {
        let gross = walls.reduce(0) { $0 + $1.length * $1.height }
        let holes = (doors + windows + openings).reduce(0) { $0 + $1.length * $1.height }
        return max(0, gross - holes)
    }

    init(_ room: CapturedRoom) {
        // Turn the plan so the longest wall is horizontal.
        var angle = 0.0
        if let longest = room.walls.max(by: { $0.dimensions.x < $1.dimensions.x }) {
            let axis = longest.transform.columns.0
            angle = -atan2(Double(axis.z), Double(axis.x))
        }
        func flat(_ p: SIMD4<Float>) -> CGPoint {
            let x = Double(p.x), y = Double(p.z)
            return CGPoint(x: x * cos(angle) - y * sin(angle), y: x * sin(angle) + y * cos(angle))
        }
        func segment(_ s: CapturedRoom.Surface) -> Segment {
            let half = s.dimensions.x / 2
            return Segment(a: flat(s.transform * SIMD4<Float>(-half, 0, 0, 1)),
                           b: flat(s.transform * SIMD4<Float>(half, 0, 0, 1)),
                           height: Double(s.dimensions.y))
        }
        walls = room.walls.map(segment)
        doors = room.doors.map(segment)
        windows = room.windows.map(segment)
        openings = room.openings.map(segment)
        items = room.objects.map { object in
            let x = object.dimensions.x / 2, z = object.dimensions.z / 2
            let local: [SIMD4<Float>] = [SIMD4(-x, 0, -z, 1), SIMD4(x, 0, -z, 1), SIMD4(x, 0, z, 1), SIMD4(-x, 0, z, 1)]
            return Item(name: FloorPlan.label(String(describing: object.category)),
                        corners: local.map { flat(object.transform * $0) },
                        size: object.dimensions)
        }
        let points = (walls + openings).flatMap { [$0.a, $0.b] } + items.flatMap(\.corners)
        if let first = points.first {
            bounds = points.dropFirst().reduce(CGRect(origin: first, size: .zero)) {
                $0.union(CGRect(origin: $1, size: .zero))
            }
        }
        let area = room.floors.reduce(0.0) { $0 + FloorPlan.area($1) }
        floorArea = area > 0 ? area : nil
    }

    private static func area(_ floor: CapturedRoom.Surface) -> Double {
        let c = floor.polygonCorners
        guard c.count >= 3 else { return Double(floor.dimensions.x * floor.dimensions.y) }
        var sum = SIMD3<Float>(0, 0, 0)
        for i in 1..<(c.count - 1) { sum += simd_cross(c[i] - c[0], c[i + 1] - c[0]) }
        return Double(simd_length(sum)) / 2
    }

    /// "washerDryer" becomes "Washer dryer".
    private static func label(_ raw: String) -> String {
        let spaced = raw.reduce(into: "") { text, ch in
            if ch.isUppercase { text += " " + ch.lowercased() } else { text.append(ch) }
        }
        return spaced.prefix(1).uppercased() + spaced.dropFirst()
    }

    var csv: String {
        func f(_ v: Double) -> String { String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), v) }
        var rows = ["type,number,length_m,height_m,depth_m"]
        for (name, list) in [("wall", walls), ("door", doors), ("window", windows), ("opening", openings)] {
            for (i, s) in list.enumerated() { rows.append("\(name),\(i + 1),\(f(s.length)),\(f(s.height)),") }
        }
        for (i, item) in items.enumerated() {
            rows.append("\(item.name.lowercased()),\(i + 1),\(f(Double(item.size.x))),\(f(Double(item.size.y))),\(f(Double(item.size.z)))")
        }
        return rows.joined(separator: "\n") + "\n"
    }
}

struct FloorPlanView: View {
    let plan: FloorPlan

    var body: some View {
        Canvas { context, size in
            let margin: CGFloat = 34
            let scale = min((size.width - 2 * margin) / max(plan.bounds.width, 0.5),
                            (size.height - 2 * margin) / max(plan.bounds.height, 0.5))
            func map(_ p: CGPoint) -> CGPoint {
                CGPoint(x: size.width / 2 + (p.x - plan.bounds.midX) * scale,
                        y: size.height / 2 + (p.y - plan.bounds.midY) * scale)
            }
            func line(_ s: FloorPlan.Segment) -> Path {
                Path { $0.move(to: map(s.a)); $0.addLine(to: map(s.b)) }
            }
            for item in plan.items {
                let path = Path { $0.addLines(item.corners.map(map)); $0.closeSubpath() }
                context.fill(path, with: .color(.gray.opacity(0.18)))
                context.stroke(path, with: .color(.gray), lineWidth: 1)
                let x = item.corners.map(\.x).reduce(0, +) / 4, y = item.corners.map(\.y).reduce(0, +) / 4
                context.draw(Text(item.name).font(.system(size: 9)).foregroundColor(.gray), at: map(CGPoint(x: x, y: y)))
            }
            for s in plan.walls { context.stroke(line(s), with: .color(.black), style: StrokeStyle(lineWidth: 6, lineCap: .round)) }
            for s in plan.openings { context.stroke(line(s), with: .color(.white), lineWidth: 7) }
            for s in plan.doors { context.stroke(line(s), with: .color(.orange), lineWidth: 7) }
            for s in plan.windows { context.stroke(line(s), with: .color(.blue), lineWidth: 7) }
            // Wall lengths, placed on the outer side of each wall.
            for s in plan.walls where s.length > 0.4 {
                let a = map(s.a), b = map(s.b)
                let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                let len = max(hypot(b.x - a.x, b.y - a.y), 1)
                var n = CGPoint(x: -(b.y - a.y) / len, y: (b.x - a.x) / len)
                if n.x * (mid.x - size.width / 2) + n.y * (mid.y - size.height / 2) < 0 { n = CGPoint(x: -n.x, y: -n.y) }
                context.draw(Text(String(format: "%.2f", s.length)).font(.system(size: 12, weight: .semibold)).foregroundColor(.black),
                             at: CGPoint(x: mid.x + n.x * 18, y: mid.y + n.y * 18))
            }
        }
        .background(Color.white)
    }
}
