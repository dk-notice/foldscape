import Foundation

/// The Meter (step 80): Post → Tone's **Meter** button and View → Meter Exposure. One press reads
/// the picture on screen and sets Exposure so its bright end lands just under white
/// (`ExposureMeter` has the maths, `ViewportRenderer.meteredLight()` the reading). One undo
/// step, "Meter Exposure"; nothing is saved but the Exposure it sets, and nothing keeps
/// metering afterwards. A beep and a brief HUD notice say when there was nothing to meter.
extension AppState {
    /// What one press found: the picture's bright end as it was shown (linear light before
    /// the tone curve, at the Exposure of that moment) and the Exposure now set.
    struct Metered {
        var brightEnd: Double
        var exposure: Double
    }

    enum MeterFailure: Error {
        case notReady, busy, notShaded, nothingBright, pictureChanged
        case couldNotRead(String)

        /// What the HUD says; nil for a press that is simply dropped.
        var notice: String? {
            switch self {
            case .notReady, .busy, .pictureChanged: nil
            case .notShaded: "The Meter reads the Shaded view"
            case .nothingBright: "Nothing bright to meter"
            case .couldNotRead: "Couldn't read the picture to meter it"
            }
        }

        var controlText: String {
            switch self {
            case .notReady: "renderer meter reading is not ready"
            case .busy: "a meter reading is already in progress"
            case .notShaded: "the Meter reads the Shaded view"
            case .nothingBright: "nothing bright to meter"
            case .pictureChanged: "scene changed while metering"
            case .couldNotRead(let why): why
            }
        }
    }

    func meterExposure() {
        Task {
            do {
                let metered = try await meter()
                viewport.showNotice("Exposure \(Self.stops(metered.exposure)) EV")
            } catch let failure as MeterFailure {
                guard let notice = failure.notice else { return }
                onBeep()
                viewport.showNotice(notice)
            } catch {}
        }
    }

    /// Awaits the Meter for the control channel (no beep, no notice).
    func meterExposureFromControl() async throws -> Metered {
        do {
            return try await meter()
        } catch let failure as MeterFailure {
            throw ControlError(failure.controlText)
        }
    }

    private func meter() async throws -> Metered {
        guard let measureLight else { throw MeterFailure.notReady }
        guard !isMetering else { throw MeterFailure.busy }
        guard viewport.debugView == .shaded else { throw MeterFailure.notShaded }
        pause()  // the picture metered must be the scene the new Exposure goes into
        isMetering = true
        defer { isMetering = false }
        let before = shownScene
        let light: [Float]
        switch await measureLight() {
        case .success(let read): light = read
        case .failure(let failure): throw MeterFailure.couldNotRead(failure.description)
        }
        // Sorting a million values or more: off the main thread, which draws the window.
        let found = await Task.detached { ExposureMeter.brightEnd(of: light) }.value
        guard shownScene == before else { throw MeterFailure.pictureChanged }
        guard let brightEnd = found else { throw MeterFailure.nothingBright }
        let stops = ExposureMeter.stops(toLand: brightEnd, toneMap: before.post.toneMap)
        // The picture's Exposure is the edited scene's, with the Mixer on too: post is on no
        // Mixer track, so the stops the picture needs are the stops to add
        // (`ExposureMeterTests.underTheMixerThePictureStillLands`).
        let exposure = scene.post.exposure
        guard let moved = ExposureMeter.exposure(exposure, movedBy: stops) else {
            return Metered(brightEnd: brightEnd, exposure: exposure)
        }
        set(\.post.exposure, to: moved, actionName: "Meter Exposure")
        return Metered(brightEnd: brightEnd, exposure: moved)
    }

    /// `+0.85`, `−1.20`: as Exposure's tile writes its stops.
    private static func stops(_ value: Double) -> String {
        (value < 0 ? "−" : "+") + String(format: "%.2f", abs(value))
    }
}
