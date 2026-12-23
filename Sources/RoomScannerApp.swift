import SwiftUI

@main
struct RoomScannerApp: App {
    @StateObject private var store = ScanStore()

    var body: some Scene {
        WindowGroup {
            HomeView().environmentObject(store)
        }
    }
}
