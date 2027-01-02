import AppKit
import Foundation
import SwiftUI
import Testing
import simd
@testable import Foldscape

/// Every inspector control must register with `ControlRegister`, or the control channel's
/// `controls`, `press`, `set` and `choose` can't see it. A click can't be driven from a test, so
/// this reads the source, as `InspectorCheckboxTests` does: no `Inspector*.swift` file makes a
/// SwiftUI button, picker, menu, toggle or stepper of its own, nor does `SectionKeys.swift` (the
/// ◀ ◆ ▶ on a section's heading). Each has a registering twin in
/// `RegisteredControls.swift`; the slider rows and color swatches register inside `SliderRow` and
/// `ColourSwatch` (`ControlRegisterViewTests` checks those on the real inspector).
@Suite(.tags(.model))
struct InspectorControlTests {
    @Test func everyInspectorControlRegisters() throws {
        // The word boundary lets `ControlButton(` and helpers such as `lightingMoodButton(` through.
        let bare = try Regex(#"\b(Button|Picker|Menu|Toggle|Stepper)\s*[({]"#)
        var registering = 0
        let files = try InspectorCheckboxTests.inspectorFiles()
            + ["SectionKeys.swift", "GradientTuneView.swift"].map { InspectorCheckboxTests.uiFolder.appending(path: $0) }
        for file in files {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            for (i, line) in lines.enumerated() {
                if line.trimmingCharacters(in: .whitespaces).hasPrefix("//") { continue }
                registering += line.components(separatedBy: "Control").count - 1
                #expect(!line.contains(bare),
                        "\(file.lastPathComponent):\(i + 1) makes a control the control channel can't see: use ControlButton, ControlPicker, ControlMenu, ControlStepper or toggleRow")
            }
        }
        #expect(registering > 40, "found the inspector's controls")
    }
}

/// The register itself: how a control is found by name, and how the list reads.
@Suite(.tags(.model))
@MainActor
struct ControlRegisterTests {
    private static func entry(_ section: String, _ name: String, enabled: Bool = true) -> ControlRegister.Entry {
        ControlRegister.Entry(section: section, name: name, kind: .button(value: nil, press: {}), isEnabled: enabled)
    }

    @Test func aNameSharedByTwoControlsNeedsItsSection() throws {
        let register = ControlRegister()
        register.update(UUID(), Self.entry("Fog", "Reset"))
        register.update(UUID(), Self.entry("Ground", "Reset"))
        register.update(UUID(), Self.entry("Fractal", "Scale"))

        #expect(try register.find("scale").fullName == "Fractal/Scale")
        #expect(try register.find("ground/reset").fullName == "Ground/Reset")
        #expect(throws: ControlError("'Reset' names 2 controls: 'Fog/Reset', 'Ground/Reset'")) {
            try register.find("Reset")
        }
        #expect(throws: ControlError("no control named 'Scal' is showing (try 'controls')")) {
            try register.find("Scal")
        }
    }

    @Test func controlsAreListedInScreenOrderUntilTheyLeaveTheScreen() {
        let register = ControlRegister()
        let fog = UUID(), scale = UUID()
        register.update(fog, Self.entry("Fog", "Reset", enabled: false))
        register.update(scale, Self.entry("Fractal", "Scale"))
        // Listed as they read on screen, whichever registered first.
        register.place(fog, .init(isInRows: true, origin: CGPoint(x: 10, y: 300)))
        register.place(scale, .init(isInRows: true, origin: CGPoint(x: 10, y: 40)))
        #expect(register.listing == "Fractal/Scale\tbutton\t-\tenabled\nFog/Reset\tbutton\t-\tdisabled")
        register.remove(scale)
        #expect(register.showing.map(\.fullName) == ["Fog/Reset"])
        register.removeSection("Fog")
        #expect(register.showing.isEmpty)
        register.updateIfPresent(fog, Self.entry("Fog", "Reset"))
        #expect(register.showing.isEmpty, "a closing view's rebuild cannot resurrect a removed section")
    }
}

/// `controls`, `press`, `set` and `choose` against a register filled by hand: what each accepts
/// and refuses. The real inspector's rows are in `ControlRegisterViewTests`.
@Suite(.tags(.model))
@MainActor
struct ControlRegisterCommandTests {
    /// What the hand-made controls below were told to do.
    final class Log {
        var presses = 0
        var isOn = false
        var number = 1.0
        var colour = SIMD3<Double>(0, 0, 0)
        var picked = "Directional"
    }

    private static func makeState() -> (AppState, Log) {
        let state = AppState.forTests()
        let register = ControlRegister()
        state.controlRegister = register
        let log = Log()
        func add(_ name: String, _ kind: ControlRegister.Kind, enabled: Bool = true) {
            register.update(UUID(), .init(section: "Lights", name: name, kind: kind, isEnabled: enabled))
        }
        add("Add Light", .button(value: nil, press: { log.presses += 1 }))
        add("Remove Light", .button(value: nil, press: { log.presses += 100 }), enabled: false)
        add("Follows camera", .toggle(isOn: false, set: { log.isOn = $0 }))
        add("Brightness", .number(value: 1, set: { log.number = $0 }))
        add("Color", .colour(value: SIMD3(1, 1, 1), set: { log.colour = $0 }))
        add("Kind", .choice(options: ["Directional", "Local"].map { title in
            ControlOption(title: title) { log.picked = title }
        }, current: "Directional"))
        return (state, log)
    }

    @Test func theNewCommandsParse() {
        #expect(ControlCommand.parse("controls") == .success(.controls))
        #expect(ControlCommand.parse("press Add Light") == .success(.press(name: "Add Light")))
        #expect(ControlCommand.parse("set Sky brightness = 1.4")
                == .success(.setControl(name: "Sky brightness", value: .number(1.4))))
        #expect(ControlCommand.parse("set Separate backdrop=on")
                == .success(.setControl(name: "Separate backdrop", value: .isOn(true))))
        #expect(ControlCommand.parse("set Gradient Color 2 = 1 0.5 0.25")
                == .success(.setControl(name: "Gradient Color 2", value: .colour(SIMD3(1, 0.5, 0.25)))))
        #expect(ControlCommand.parse("choose Fold Planes/Symmetry = Icosahedral > Corner: Dodecahedron")
                == .success(.choose(name: "Fold Planes/Symmetry", item: "Icosahedral > Corner: Dodecahedron")))
        for bad in ["press", "set Scale 2", "set Scale = ", "set Scale = 1 2", "set Scale = nan", "choose Kind", "choose = Local"] {
            guard case .failure = ControlCommand.parse(bad) else {
                Issue.record("'\(bad)' should be refused")
                continue
            }
        }
    }

    @Test func eachCommandRunsItsControlsOwnAction() async {
        let (state, log) = Self.makeState()
        #expect(await state.respondToControl("press add light") == "ok press Lights/Add Light")
        #expect(log.presses == 1)
        #expect(await state.respondToControl("set Follows camera = on") == "ok set Lights/Follows camera = off")
        #expect(log.isOn, "the reply reads the control back; this hand-made one never redraws")
        #expect(await state.respondToControl("press Follows camera") == "ok press Lights/Follows camera = off")
        #expect(await state.respondToControl("set Brightness = 2.5") == "ok set Lights/Brightness = 1")
        #expect(log.number == 2.5)
        #expect(await state.respondToControl("set Color = 1 0.5 0.25") == "ok set Lights/Color = 1 1 1")
        #expect(log.colour == SIMD3(1, 0.5, 0.25))
        #expect(await state.respondToControl("choose Kind = local") == "ok choose Lights/Kind = Directional")
        #expect(log.picked == "Local")
        let listing = await state.respondToControl("controls")
        #expect(listing.contains("Lights/Kind\tmenu\tDirectional\tenabled\titems: Directional | Local"))
    }

    @Test func aDisabledOrMismatchedControlIsRefusedAndNothingRuns() async {
        let (state, log) = Self.makeState()
        #expect(await state.respondToControl("press Remove Light") == "error: 'Lights/Remove Light' is disabled")
        #expect(await state.respondToControl("set Follows camera = off") == "ok set Lights/Follows camera = off (no change)")
        #expect(await state.respondToControl("set Brightness = on") == "error: 'Lights/Brightness' is a number: set it to one number")
        #expect(await state.respondToControl("set Add Light = 1") == "error: 'Lights/Add Light' is a button: use 'press'")
        #expect(await state.respondToControl("press Kind") == "error: 'Lights/Kind' is a menu, not a button: use 'choose'")
        #expect(await state.respondToControl("choose Kind = Spot")
                == "error: 'Lights/Kind' has no item 'Spot': it has 'Directional', 'Local'")
        #expect(await state.respondToControl("press Nothing") == "error: no control named 'Nothing' is showing (try 'controls')")
        #expect(log.presses == 0 && !log.isOn && log.number == 1 && log.picked == "Directional")

        let unregistered = AppState.forTests()
        #expect(await unregistered.respondToControl("controls") == "error: no control register: launch with --control")
    }
}

/// The real inspector in a window that is never shown: its rows register, and the control
/// channel works them the way a click would.
@Suite(.tags(.model))
@MainActor
struct ControlRegisterViewTests {
    /// `view` in a window that is never shown: SwiftUI builds it there, so its controls register.
    private static func unshownWindow(width: CGFloat, height: CGFloat, showing view: some View) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view)
        return window
    }

    /// An inspector on `tab`, with section open/closed choices kept out of the real preferences.
    private static func makeInspector(tab: String) async -> (AppState, NSWindow) {
        let state = AppState.forTests()
        state.controlRegister = ControlRegister()
        state.undoManager = UndoManager()
        let window = Self.unshownWindow(width: 340, height: 900,
                                        showing: Inspector(state: state).defaultAppStorage(.ephemeral()))
        _ = await state.respondToControl("tab \(tab)")
        return (state, window)
    }

    @Test func pressingAddLightThenChoosingLocalWorksLikeTheClicks() async throws {
        let (state, window) = await Self.makeInspector(tab: "light")
        defer { window.close() }
        #expect(state.scene.lighting.lights.isEmpty)
        #expect(await state.respondToControl("press Remove Light").hasPrefix("error: no control named"),
                "Remove Light isn't on screen while the sun is picked")

        #expect(await state.respondToControl("press Add Light") == "ok press Lights/Add Light")
        #expect(state.scene.lighting.lights.count == 1)
        #expect(state.viewport.selectedLight == .extra(0), "the new light is picked, as after a click")
        #expect(await state.respondToControl("choose Kind = Local") == "ok choose Lights/Kind = Local")
        #expect(state.scene.lighting.lights.first?.kind == .local)

        // One number set is one undo step, and the reply is the value the row then shows.
        let before = state.scene.lighting.lights[0].brightness
        let reply = await state.respondToControl("set Lights/Brightness = \(before + 0.5)")
        #expect(state.scene.lighting.lights[0].brightness == before + 0.5)
        #expect(reply == "ok set Lights/Brightness = \(ControlRegister.number(before + 0.5))")
        state.undoManager?.undo()
        #expect(state.scene.lighting.lights.first?.brightness == before)

        // The Light Stack (step 71b-2a; a picker until then): a row's name shows that light, its
        // own tile sets its brightness whichever light is shown, and Solo is a switch.
        #expect(await state.respondToControl("press Show Sun") == "ok press Lights/Show Sun = selected")
        #expect(state.viewport.selectedLight == .sun)
        _ = await state.respondToControl("set Light 1 Brightness = 0.25")
        #expect(state.scene.lighting.lights.first?.brightness == 0.25)
        _ = await state.respondToControl("press Light 1 On")
        #expect(state.scene.lighting.lights.first?.isOn == false)
        _ = await state.respondToControl("press Solo Sky Light")
        #expect(state.soloedSource == .sky)
        _ = await state.respondToControl("press Halve Sky Brightness")
        #expect(state.scene.lighting.skyBrightness == Lighting().skyBrightness / 2)
    }

    /// With every setting changed (so every optional row shows: all four material drivers, a
    /// cutout, the warps), every section open and switched on, and keys on every track, no two
    /// controls on a tab share a full name, so each can be reached. Rows that repeat (a fold
    /// plane's, a driver's) carry their group in the name.
    @Test(arguments: InspectorTab.allCases.map(\.rawValue))
    func everyControlOnATabHasANameOfItsOwn(tab: String) async throws {
        let names = try await Self.namesShowing(on: tab, scene: EverySettingTests.changed)
        #expect(names.count > 15, "found the \(tab) tab's controls")
        let repeated = Dictionary(grouping: names, by: { $0.lowercased() }).filter { $0.value.count > 1 }.keys.sorted()
        #expect(repeated.isEmpty, "controls sharing one name on the \(tab) tab: \(repeated)")
        if tab == "surface" {
            #expect(names.contains("Material Mask/Metal/Min"), "the scene shows the own patterns' rows")
            #expect(names.contains("Material Mask/Position"), "and the mask's")
            // A material's button never takes the bare name of a number on the tab ("Metal",
            // "Glass"), or `set Glass = 0.5` would be refused as naming two controls.
            let bareNames = names.map { ($0.split(separator: "/").last.map(String.init) ?? $0).lowercased() }
            let shared = names.filter { $0.hasPrefix("Material/") }
                .map { String($0.dropFirst("Material/".count)).lowercased() }
                .filter { bare in bareNames.filter { $0 == bare }.count > 1 }
            #expect(shared.isEmpty, "material buttons sharing a bare name with another control: \(shared)")
            #expect(names.contains("Material/Glass material") && names.contains("Light Through/Glass"))
            // Every name a Finish row had before step 70-2a still leads to a control here.
            let showing = Set(names.map { $0.lowercased() })
            let lost = ControlRegister.olderNames
                .filter { !$0.value.hasPrefix("cutout/") && !$0.value.hasPrefix("backdrop/") && !Self.isOnLight($0.value)
                          && !$0.key.hasPrefix("post/") && !Self.postOnlyNames.contains($0.key)
                          && !showing.contains($0.value) }
                .keys.sorted()
            #expect(lost.isEmpty, "older names that lead to no control on the Surface tab: \(lost)")
        }
        if tab == "light" {
            // Every name a Sky row had before step 71-1 still leads to a control here, but
            // for the backdrop's, which step 71-2 moved to World (below).
            let showing = Set(names.map { $0.lowercased() })
            let older = ControlRegister.olderNames.filter { Self.isOnLight($0.value) }
            #expect(older.count >= 18, "the Sky section's rows, swatches and heading are listed")
            let lost = older.filter { !showing.contains($0.value) }.keys.sorted()
            #expect(lost.isEmpty, "older names that lead to no control on the Light tab: \(lost)")
            #expect(names.contains("Lights/Brightness") && names.contains("Sky Light/Brightness"),
                    "two sections have a Brightness of their own")
            #expect(!names.contains { $0.hasPrefix("Backdrop/") }, "the backdrop left for World")
        }
        if tab == "transform" {
            // Cutout's link to the cut face, relabelled in step 70-2b.
            let showing = Set(names.map { $0.lowercased() })
            let lost = ControlRegister.olderNames
                .filter { $0.value.hasPrefix("cutout/") && !showing.contains($0.value) }.keys.sorted()
            #expect(lost.isEmpty, "older names that lead to no control on the Transform tab: \(lost)")
        }
        if tab == "world" {
            #expect(names.contains("Fog/Reset") && names.contains("Ground/Reset"), "fog and the ground are on World")
            // The backdrop's rows came from Light's Sky section by way of step 71-1's
            // Backdrop section: every name they had still leads to a control here.
            // The two swatches have those names while the backdrop is a fade from below to
            // above; as a pool of light (step 85, this scene's) they are its Edge and Center.
            #expect(names.contains("Backdrop/Backdrop Edge") && names.contains("Backdrop/Backdrop Center")
                    && names.contains("Backdrop/Pool size") && names.contains("Backdrop/Backdrop Shape"),
                    "a radial backdrop's controls")
            var vertical = EverySettingTests.changed
            vertical.lighting.backgroundRadial = 0
            let verticalNames = try await Self.namesShowing(on: tab, scene: vertical)
            #expect(!verticalNames.contains("Backdrop/Pool size"), "the pool's size shows only with a pool")
            // Ground's Shape picker keeps the bare name to itself.
            #expect(names.filter { $0.hasSuffix("/Shape") } == ["Ground/Shape"])
            let showing = Set(verticalNames.map { $0.lowercased() })
            let older = ControlRegister.olderNames.filter { $0.value.hasPrefix("backdrop/") }
            #expect(older.count >= 6, "the backdrop's switch, brightness and two swatches are listed")
            let lost = older.filter { !showing.contains($0.value) }.keys.sorted()
            #expect(lost.isEmpty, "older names that lead to no control on the World tab: \(lost)")
            #expect(names.contains("Backdrop/Match Sky") && names.contains("Backdrop/Edit Sky Light")
                    && names.contains("Backdrop/Keep when applying a Mood"), "and its three new controls")
        }
        if tab == "post" {
            // Step 72-2: six sections, each with a Reset of its own.
            for section in ["Tone", "Grade", "Tone Curve", "Bloom", "Optics", "Grain"] {
                #expect(names.contains("\(section)/Reset"), "\(section) is on Post")
            }
            // Every name a row of the one Post section had still leads to a control; the
            // tiles of a channel that isn't picked aren't showing.
            let showing = Set(names.map { $0.lowercased() })
            let older = ControlRegister.olderNames.filter { $0.key.hasPrefix("post/") }
            let otherChannel = { (name: String) in ["red", "green", "blue"].contains { name.hasSuffix(" \($0)") } }
            let lost = (older.filter { !otherChannel($0.value) }.map(\.value)
                        + Self.postOnlyNames.compactMap { ControlRegister.olderNames[$0] })
                .filter { !showing.contains($0) }.sorted()
            #expect(older.count >= 20, "Post's rows are listed")
            #expect(lost.isEmpty, "older names that lead to no control on the Post tab: \(lost)")
        }
        if tab == "camera" {
            #expect(names.contains("Camera/Next Camera key"), "a keyed track's heading shows its key buttons")
        }
    }

    /// The Post tab's older names that don't start with "post/" (step 72-2).
    private static let postOnlyNames = ["tone curve group", "reset curve", "post section"]

    /// Whether an older name's control now is in one of the sections the Light tab's Sky
    /// section became (step 71-1) and that are still on Light (Backdrop went to World in
    /// step 71-2).
    private static func isOnLight(_ fullName: String) -> Bool {
        ["mood/", "sky light/", "global/"].contains { fullName.hasPrefix($0) }
    }

    /// The same in the modes that scene isn't in, on the tabs whose rows depend on one: a
    /// sphere for the base shape and for the cutout, and a gradient that repeats. A row only
    /// one mode shows could share a name unseen by the test above.
    @Test(arguments: ["fractal", "transform", "color"])
    func everyControlHasANameOfItsOwnInTheOtherModes(tab: String) async throws {
        var scene = EverySettingTests.changed
        scene.fractal.shape.kind = .sphere
        scene.fractal.cutout.kind = .sphere
        scene.material.gradientClamp = false
        let names = try await Self.namesShowing(on: tab, scene: scene)
        #expect(names.count > 15, "found the \(tab) tab's controls")
        let repeated = Dictionary(grouping: names, by: { $0.lowercased() }).filter { $0.value.count > 1 }.keys.sorted()
        #expect(repeated.isEmpty, "controls sharing one name on the \(tab) tab: \(repeated)")
    }

    /// The full names of every control `tab` shows for `scene`, with every section open and
    /// switched on and keys on every track.
    private static func namesShowing(on tab: String, scene: SceneModel) async throws -> [String] {
        let (state, window) = await makeInspector(tab: tab)
        defer { window.close() }
        let register = try #require(state.controlRegister)
        state.set(\.self, to: scene, actionName: "Every Setting")
        _ = await state.respondToControl("quick-loop turntable")
        // Open what is closed and switch on what is off, until nothing more appears.
        for _ in 0..<4 {
            await AppState.viewsUpdated()
            for entry in register.showing where entry.isEnabled {
                switch entry.kind {
                case .button(let value, _) where value == "closed":
                    _ = await state.respondToControl("press \(entry.fullName)")
                case .toggle(let isOn, _) where !isOn && entry.name.hasPrefix("Enable "):
                    _ = await state.respondToControl("set \(entry.fullName) = on")
                default:
                    break
                }
            }
        }
        await AppState.viewsUpdated()
        return register.showing.map(\.fullName)
    }

    /// Waits until a freshly hosted view has registered `name`. Two run-loop passes
    /// (`viewsUpdated`) are usually enough, but a busy main thread can take more before a new
    /// window's views appear (a `set` here went unanswered once in a full run, 2026-12-23).
    private static func registered(_ name: String, in register: ControlRegister) async {
        let deadline = ContinuousClock.now + .seconds(10)
        repeat { await AppState.viewsUpdated() }
        while (try? register.find(name)) == nil && ContinuousClock.now < deadline
    }

    /// My Palettes (step 70d): a saved tile is pressed under its own section, so one named like
    /// a built-in palette is still told apart, and the menu's items reach each saved palette.
    @Test func savedPalettesRegisterUnderMyPalettesAndTheirMenu() async throws {
        let state = AppState.forTests()
        let register = ControlRegister()
        state.controlRegister = register
        var reef = Material()
        reef.applyGradient([[0.8, 0.1, 0.1], [0.1, 0.6, 0.2]])
        let saved = [SavedPalette(name: "Carmine", from: reef), SavedPalette(name: "Reef", from: reef)]
        var applied: [String] = []
        var asked: [String] = []
        let window = Self.unshownWindow(
            width: 280, height: 560,
            showing: PaletteLibraryView(
                material: state.scene.material,
                coloursOnly: false,
                coloursOnlySwitch: EmptyView(),
                onApplySet: { applied.append("built-in \($0.name)") },
                onHarmonize: {},
                onFromPhoto: {},
                saved: saved,
                onApplySaved: { applied.append("saved \($0.name)") },
                savedActions: SavedPaletteActions(
                    save: { asked.append("save") },
                    rename: { asked.append("rename \($0)") },
                    replace: { asked.append("replace \($0)") },
                    delete: { asked.append("delete \($0)") },
                    showFolder: { asked.append("folder") })
            )
            .environment(\.controlRegister, register)
            .environment(\.controlSection, "Palette Library")
        )
        defer { window.close() }
        await Self.registered("My Palettes/Reef", in: register)
        #expect(await state.respondToControl("press My Palettes/Carmine") == "ok press My Palettes/Carmine")
        #expect(await state.respondToControl("press Palette Library/Carmine") == "ok press Palette Library/Carmine")
        #expect(applied == ["saved Carmine", "built-in Carmine"])
        // A menu of actions has no current choice to report back.
        #expect(await state.respondToControl("choose Palette Library/My Palettes = Save Current Gradient…")
                    .hasPrefix("ok choose Palette Library/My Palettes"))
        #expect(await state.respondToControl("choose Palette Library/My Palettes = Nobody > Rename…")
                    .hasPrefix("error: 'Palette Library/My Palettes' has no item"))
        _ = await state.respondToControl("choose Palette Library/My Palettes = Reef > Rename…")
        _ = await state.respondToControl("choose Palette Library/My Palettes = Reef > Replace with Current Gradient…")
        _ = await state.respondToControl("choose Palette Library/My Palettes = Carmine > Move to Trash…")
        #expect(asked == ["save", "rename Reef", "replace Reef", "delete Carmine"])
    }

    /// The stop the eyedropper adds stays lit on the fractal with the ramp on screen: the ramp
    /// clears the highlight when a stop goes away, and used to clear it on this add too (found
    /// by the 2026-12-30 batch-end review; `EyedropperTests` has no ramp mounted).
    @Test func aStopTheEyedropperAddsStaysLitWithTheRampOnScreen() async throws {
        let (state, window) = await Self.makeInspector(tab: "color")
        defer { window.close() }
        await Self.registered("Palette/Eyedropper", in: try #require(state.controlRegister))
        state.readDriverValue = { _, _ in 1.31 }  // 31 % along, between two of the default's stops
        let before = state.scene.material.gradientCount
        guard case .added(let stop) = state.pickGradientStop(atImageX: 0.5, y: 0.5, forcingNew: true) else {
            Issue.record("the click added no stop")
            return
        }
        // `controls` waits for the window to redraw, which is when the ramp sees the new count.
        _ = await state.respondToControl("controls")
        #expect(state.scene.material.gradientCount == before + 1)
        #expect(state.viewport.highlightedStop == stop)
        // A stop that goes away still clears it: its number now belongs to a neighbor.
        state.undoManager?.undo()
        _ = await state.respondToControl("controls")
        #expect(state.scene.material.gradientCount == before)
        #expect(state.viewport.highlightedStop == nil)
    }

    @Test func inspectorPopoversRegisterUnderOwnSectionsAndRunActions() async throws {
        let state = AppState.forTests()
        let register = ControlRegister()
        state.controlRegister = register
        state.undoManager = UndoManager()

        // PaletteLibraryView: applying a curated metallic-vein palette updates material.
        var appliedSet: GradientSet?
        var harmonized = 0
        let paletteWindow = Self.unshownWindow(
            width: 280, height: 460,
            showing: PaletteLibraryView(
                material: state.scene.material,
                coloursOnly: false,
                coloursOnlySwitch: EmptyView(),
                onApplySet: { appliedSet = $0 },
                onHarmonize: { harmonized += 1 },
                onFromPhoto: {}
            )
            .environment(\.controlRegister, register)
            .environment(\.controlSection, "Palette Library")
        )
        defer { paletteWindow.close() }
        await Self.registered("Palette Library/Basalt & Gold", in: register)
        #expect(await state.respondToControl("press Palette Library/Basalt & Gold") == "ok press Palette Library/Basalt & Gold")
        #expect(appliedSet?.name == "Basalt & Gold")
        #expect(await state.respondToControl("press Palette Library/Harmonize") == "ok press Palette Library/Harmonize")
        #expect(harmonized == 1)

        // GradientTuneView (inline Tune): setting Hue changes gradient colors and enables Reset.
        let beforeColours = state.scene.material.gradientColours
        let tuneWindow = Self.unshownWindow(
            width: 280, height: 120,
            showing: GradientTuneView(state: state)
                .environment(\.controlRegister, register)
                .environment(\.controlSection, "Tune Gradient")
        )
        defer { tuneWindow.close() }
        await Self.registered("Tune Gradient/Reset", in: register)
        #expect(await state.respondToControl("press Tune Gradient/Reset") == "error: 'Tune Gradient/Reset' is disabled")
        let tuneReply = await state.respondToControl("set Tune Gradient/Hue = 45")
        #expect(tuneReply.hasPrefix("ok set Tune Gradient/Hue"))
        #expect(state.scene.material.gradientColours != beforeColours)
        #expect(await state.respondToControl("press Tune Gradient/Reset") == "ok press Tune Gradient/Reset")
        #expect(state.scene.material.gradientColours == beforeColours)

        // GradientRampEditor: pins register as Gradient Color 1…N so --control can edit colors
        // and toggle each stop's popover.
        let rampWindow = Self.unshownWindow(
            width: 280, height: 80,
            showing: GradientRampEditor(state: state, isDroppingPhoto: .constant(false),
                                         onPhotoDrop: { _ in false }, onDrag: { _ in { _ in } })
                .environment(\.controlRegister, register)
                .environment(\.controlSection, "Palette")
        )
        defer { rampWindow.close() }
        await Self.registered("Palette/Gradient Color 1", in: register)
        #expect(await state.respondToControl("set Palette/Gradient Color 1 = 0.7 0.2 0.1").hasPrefix("ok set Palette/Gradient Color 1"))
        #expect(simd_distance(state.scene.material.gradientColours[0], SIMD3(0.7, 0.2, 0.1)) < 1e-5)
        #expect(await state.respondToControl("press Palette/Gradient Color 1").hasPrefix("ok press Palette/Gradient Color 1"))

        // ColourSwatch: openEditor toggles when pressed via control channel, while set writes RGB.
        var movedRight = 0
        var lastColour = SIMD3<Double>(0.2, 0.3, 0.4)
        let swatchWindow = Self.unshownWindow(
            width: 260, height: 340,
            showing: ColourSwatch(
                label: "Gradient Color 1",
                colour: lastColour,
                set: { lastColour = $0 },
                stopActions: .init(canMoveLeft: false, canMoveRight: true, canRemove: true,
                                   moveLeft: {}, moveRight: { movedRight += 1 }, remove: {})
            )
            .environment(\.controlRegister, register)
            .environment(\.controlSection, "Color")
        )
        defer { swatchWindow.close() }
        await Self.registered("Color/Gradient Color 1", in: register)
        #expect(await state.respondToControl("set Color/Gradient Color 1 = 0.8 0.2 0.1").hasPrefix("ok set Color/Gradient Color 1"))
        #expect(lastColour == SIMD3(0.8, 0.2, 0.1))
        #expect(await state.respondToControl("press Color/Gradient Color 1").hasPrefix("ok press Color/Gradient Color 1"))
        #expect(movedRight == 0)

        // A light's color editor (step 84): Temperature sets the color as one drag does and
        // keeps its brightness.
        var lightColour = SIMD3<Double>(0.1, 0.5, 0.2)
        var drags: [Bool] = []
        let editorWindow = Self.unshownWindow(
            width: 260, height: 380,
            showing: ColourEditorPopover(label: "Sun Color", colour: lightColour,
                                         set: { lightColour = $0 }, onDrag: { drags.append($0) },
                                         hasTemperature: true, close: {})
                .environment(\.controlRegister, register)
                .environment(\.controlSection, "Sun Color")
        )
        defer { editorWindow.close() }
        await Self.registered("Sun Color/Temperature", in: register)
        // The whole reply: the strip reads its number from the color, which this window
        // never hands back, so the answer is the temperature only if the strip shows what
        // it just wrote (the app answered with the old one until it did).
        #expect(await state.respondToControl("set Sun Color/Temperature = 3000") == "ok set Sun Color/Temperature = 3000")
        #expect(lightColour.x == 0.5 && lightColour.x > lightColour.y && lightColour.y > lightColour.z)
        #expect(drags == [true, false])
        let read = try #require(ColourTemperature.nearest(to: lightColour))
        #expect(abs(read.kelvin - 3000) < 1 && read.isOnCurve)
    }

    /// A stop's editor stays open while it changes which stop it edits: its Position carries the
    /// stop past a neighbor, or another pin is pressed. Its controls must follow under the new
    /// number instead of leaving the register (they did, until the popover was reopened).
    @Test func aStopEditorKeepsItsControlsWhenItsStopChangesNumber() async throws {
        let state = AppState.forTests()
        let register = ControlRegister()
        state.controlRegister = register
        state.undoManager = UndoManager()
        let window = Self.unshownWindow(
            width: 280, height: 80,
            showing: GradientRampEditor(state: state, isDroppingPhoto: .constant(false),
                                         onPhotoDrop: { _ in false }, onDrag: { _ in { _ in } })
                .environment(\.controlRegister, register)
                .environment(\.controlSection, "Palette")
        )
        // A popover needs its window on screen.
        window.orderFrontRegardless()
        defer { window.close() }

        // The default ramp: five stops at 0, 20, 40, 60 and 80 %.
        await Self.registered("Palette/Gradient Color 2", in: register)
        #expect(await state.respondToControl("press Palette/Gradient Color 2").hasPrefix("ok press"))
        await Self.registered("Gradient Color 2/Position", in: register)
        try #require((try? register.find("Gradient Color 2/Position")) != nil, "the stop's editor opened")

        // 20 % → 70 % passes stops 3 and 4: the stop is now the fourth.
        let moved = state.scene.material.gradientColours[1]
        #expect(await state.respondToControl("set Gradient Color 2/Position = 70").hasPrefix("ok set"))
        #expect(state.scene.material.gradientColours[3] == moved)
        await Self.registered("Gradient Color 4/Position", in: register)
        #expect((try? register.find("Gradient Color 4/Position")) != nil, "the editor follows the stop it moved")
        #expect((try? register.find("Gradient Color 2/Position")) == nil, "nothing is left under the old number")

        // Pressing another pin turns the open editor to that stop.
        #expect(await state.respondToControl("press Palette/Gradient Color 1").hasPrefix("ok press"))
        await Self.registered("Gradient Color 1/Position", in: register)
        #expect((try? register.find("Gradient Color 1/Position")) != nil, "the editor follows the pin pressed")

        // Closed, it leaves nothing behind.
        #expect(await state.respondToControl("press Palette/Gradient Color 1").hasPrefix("ok press"))
        await AppState.viewsUpdated()
        #expect((try? register.find("Gradient Color 1/Position")) == nil, "a closed editor's controls are gone")
    }
}
