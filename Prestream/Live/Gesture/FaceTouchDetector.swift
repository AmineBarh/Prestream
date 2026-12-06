//
//  FaceTouchDetector.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//

import AVFoundation
import Observation
import Vision

/// Watches the camera for a hand on your face (chin, mouth, cheek or ear)
/// held for half a second: a natural "let me think" gesture that sends the
/// question. Everything runs on this Mac; no frame is kept or sent anywhere.
/// macOS lets Zoom, Teams or Meet use the camera at the same time.
@Observable
final class FaceTouchDetector {
    enum State: Equatable { case off, watching, failed(String) }

    private(set) var state: State = .off
    /// True while a hand is on your face (before it has been held long enough).
    private(set) var isTouching = false

    @ObservationIgnored var onTouch: (() -> Void)?
    @ObservationIgnored private var session: AVCaptureSession?
    @ObservationIgnored private var processor: FrameProcessor?

    func start() async {
        guard session == nil else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else { return fail("Camera access was declined.") }
        default:
            return fail("Prestream can't use the camera. Allow it in System Settings › Privacy & Security › Camera.")
        }
        guard session == nil else { return }
        guard let camera = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: camera) else {
            return fail("No camera was found.")
        }
        let session = AVCaptureSession()
        session.sessionPreset = .vga640x480
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        guard session.canAddInput(input), session.canAddOutput(output) else {
            return fail("The camera is busy.")
        }
        session.addInput(input)
        session.addOutput(output)

        let processor = FrameProcessor { [weak self] touching, held in
            Task { @MainActor in
                guard let self, self.session != nil else { return }
                self.isTouching = touching
                if held { self.onTouch?() }
            }
        }
        output.setSampleBufferDelegate(processor, queue: processor.queue)
        self.processor = processor
        self.session = session
        state = .watching
        Self.run(session)
    }

    func stop() {
        guard let session else { return }
        Self.halt(session)
        self.session = nil
        processor = nil
        isTouching = false
        state = .off
    }

    private func fail(_ message: String) {
        state = .failed(message)
    }

    // Starting and stopping the camera blocks, so it happens off the main thread.
    nonisolated private static func run(_ session: AVCaptureSession) {
        nonisolated(unsafe) let session = session
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
    }

    nonisolated private static func halt(_ session: AVCaptureSession) {
        nonisolated(unsafe) let session = session
        DispatchQueue.global(qos: .userInitiated).async { session.stopRunning() }
    }
}

/// Runs Vision on about eight frames a second, on its own queue.
nonisolated private final class FrameProcessor: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate,
                                                @unchecked Sendable {
    let queue = DispatchQueue(label: "dev.prestream.camera")
    /// (a hand is on the face now, it has been there long enough to send)
    private let report: @Sendable (Bool, Bool) -> Void

    private let faces = VNDetectFaceRectanglesRequest()
    private let hands: VNDetectHumanHandPoseRequest = {
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 2
        return request
    }()

    private var lastFrame = Date.distantPast
    private var touchStart: Date?
    private var lastTouching = false
    private var cooldownUntil = Date.distantPast

    /// How long the hand must stay on the face.
    private let holdTime: TimeInterval = 0.5

    init(report: @escaping @Sendable (Bool, Bool) -> Void) {
        self.report = report
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let now = Date.now
        guard now.timeIntervalSince(lastFrame) >= 0.12,
              let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastFrame = now

        let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .up)
        try? handler.perform([faces, hands])
        let touching = Self.handTouchesFace(faces: faces.results ?? [], hands: hands.results ?? [])

        var held = false
        if touching {
            if touchStart == nil { touchStart = now }
            if let start = touchStart, now.timeIntervalSince(start) >= holdTime, now >= cooldownUntil {
                held = true
                cooldownUntil = now.addingTimeInterval(3) // one send per gesture
            }
        } else {
            touchStart = nil
        }
        if touching != lastTouching || held {
            lastTouching = touching
            report(touching, held)
        }
    }

    /// A fingertip inside the face, widened to take in the ears and chin.
    static func handTouchesFace(faces: [VNFaceObservation], hands: [VNHumanHandPoseObservation]) -> Bool {
        guard let face = faces.max(by: { $0.boundingBox.width < $1.boundingBox.width })?.boundingBox,
              !hands.isEmpty else { return false }
        // Vision's origin is bottom-left: grow sideways for the ears, downward for the chin.
        let zone = CGRect(x: face.minX - face.width * 0.35, y: face.minY - face.height * 0.35,
                          width: face.width * 1.7, height: face.height * 1.25)
        let tips: [VNHumanHandPoseObservation.JointName] = [.thumbTip, .indexTip, .middleTip, .ringTip, .littleTip]
        for hand in hands {
            guard let points = try? hand.recognizedPoints(.all) else { continue }
            let onFace = tips.filter { tip in
                guard let point = points[tip], point.confidence > 0.3 else { return false }
                return zone.contains(point.location)
            }
            if onFace.count >= 2 { return true }
        }
        return false
    }
}
