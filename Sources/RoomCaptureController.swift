import SwiftUI
import UIKit
import RoomPlan

/// Shared state between the RoomPlan camera view and the SwiftUI controls.
final class ScanModel: ObservableObject {
    enum Phase { case scanning, processing, review }

    @Published var phase: Phase = .scanning
    @Published var walls = 0
    @Published var doors = 0
    @Published var windows = 0
    @Published var objects = 0
    @Published var tip = "Point at the line where a wall meets the floor."
    @Published var room: CapturedRoom?
    @Published var problem: String?

    weak var controller: RoomCaptureController?

    func finish() {
        phase = .processing
        controller?.stop()
    }
}

final class RoomCaptureController: UIViewController, RoomCaptureViewDelegate, RoomCaptureSessionDelegate {
    private var captureView: RoomCaptureView!
    private var running = false
    var model: ScanModel?

    override func viewDidLoad() {
        super.viewDidLoad()
        captureView = RoomCaptureView(frame: view.bounds)
        captureView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        captureView.captureSession.delegate = self
        captureView.delegate = self
        view.addSubview(captureView)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !running else { return }
        running = true
        UIApplication.shared.isIdleTimerDisabled = true
        captureView.captureSession.run(configuration: RoomCaptureSession.Configuration())
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stop()
    }

    func stop() {
        UIApplication.shared.isIdleTimerDisabled = false
        guard running else { return }
        running = false
        captureView.captureSession.stop()
    }

    // MARK: RoomCaptureViewDelegate

    func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: Error?) -> Bool {
        true
    }

    func captureView(didPresent processedResult: CapturedRoom, error: Error?) {
        DispatchQueue.main.async { [weak self] in
            guard let model = self?.model else { return }
            if processedResult.walls.isEmpty {
                model.problem = error?.localizedDescription ?? "No walls were found. Scan again, slowly, and keep the wall edges in view."
            } else {
                model.room = processedResult
            }
            model.phase = .review
        }
    }

    // MARK: RoomCaptureSessionDelegate

    func captureSession(_ session: RoomCaptureSession, didUpdate room: CapturedRoom) {
        let counts = (room.walls.count, room.doors.count, room.windows.count, room.objects.count)
        DispatchQueue.main.async { [weak self] in
            guard let model = self?.model else { return }
            (model.walls, model.doors, model.windows, model.objects) = counts
        }
    }

    func captureSession(_ session: RoomCaptureSession, didProvide instruction: RoomCaptureSession.Instruction) {
        let tip: String
        switch instruction {
        case .moveCloseToWall: tip = "Move closer to the wall."
        case .moveAwayFromWall: tip = "Step back from the wall."
        case .slowDown: tip = "Slow down."
        case .turnOnLight: tip = "Too dark. Turn on more light."
        case .lowTexture: tip = "Plain surface. Include a corner, a door, or furniture in the view."
        case .normal: tip = "Good. Keep moving along the walls, and look up and down."
        @unknown default: tip = "Keep moving slowly along the walls."
        }
        DispatchQueue.main.async { [weak self] in self?.model?.tip = tip }
    }

    func captureSession(_ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: Error?) {
        guard let error else { return }
        let text = error.localizedDescription
        DispatchQueue.main.async { [weak self] in
            self?.model?.problem = text
            self?.model?.phase = .review
        }
    }
}

struct RoomCaptureContainer: UIViewControllerRepresentable {
    let model: ScanModel

    func makeUIViewController(context: Context) -> RoomCaptureController {
        let controller = RoomCaptureController()
        controller.model = model
        model.controller = controller
        return controller
    }

    func updateUIViewController(_ controller: RoomCaptureController, context: Context) {}
}
