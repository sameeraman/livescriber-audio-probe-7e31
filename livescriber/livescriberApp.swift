// livescriberApp.swift
// App entry point — menu bar agent, main window, and settings window.

import SwiftUI

@main @MainActor struct ProbeHost {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let model = AppModel()
        let window = NSWindow(contentViewController: NSHostingController(rootView: ContentView().environmentObject(model)))
        window.setContentSize(NSSize(width: 760, height: 520))
        window.title = "LiveScriber"
        window.center()
        window.makeKeyAndOrderFront(nil)
        Task { await model.probe() }
        withExtendedLifetime(window) { app.run() }
    }
}

struct livescriberApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        // ── Main transcript window ──────────────────────────────────
        Window("LiveScriber", id: "main") {
            ContentView()
                .environmentObject(model)
                .task { await model.probe() }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 760, height: 520)
        .commands {
            CommandGroup(after: .newItem) {
                Button("New Caption Session") {
                    Task { await model.startSession() }
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])

                Button("Stop Session") {
                    model.stopSession()
                }
                .keyboardShortcut(".", modifiers: [.command, .shift])
                    .disabled(!model.isRecording)
            }
        }

        // ── Menu bar ────────────────────────────────────────────────
        MenuBarExtra {
            MenuBarContentView()
                .environmentObject(model)
        } label: {
            Image(systemName: model.isRecording
                  ? (model.isPaused ? "waveform.circle" : "waveform.circle.fill")
                  : "waveform.circle")
            .symbolEffect(.pulse, isActive: model.isRecording && !model.isPaused)
            .foregroundStyle(model.isRecording ? .red : .primary)
        }
        .menuBarExtraStyle(.menu)

        // ── Settings ────────────────────────────────────────────────
        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}

extension AppModel {
    func probe() async {
        let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["RESULTS"]!)
        func write(_ key: String, _ value: String) {
            try? value.write(to: dir.appendingPathComponent(key), atomically: true, encoding: .utf8)
        }
        func shot(_ name: String) {
            guard let view = NSApp.windows.first(where: {$0.isVisible && $0.frame.width > 400})?.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {return}
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent(name+".png"))
        }
        write("launched", Date().description)
        NSApp.activate(ignoringOtherApps: true)
        try? await Task.sleep(for: .seconds(1))
        shot("launch")
        while true {
            write("model", String(describing: transcription.modelState))
            if case .ready = transcription.modelState {break}
            if case .failed = transcription.modelState {write("failed", "model"); return}
            try? await Task.sleep(for: .seconds(1))
        }
        setChunkSeconds(Double(ProcessInfo.processInfo.environment["WINDOW"] ?? "3")!)
        await startSession()
        guard isRecording else {write("failed", errorMessage ?? "capture");return}
        write("ready",Date().description)
        for second in 1...50 {
            try? await Task.sleep(for: .seconds(1))
            if [12,26,49].contains(second) {shot("frame-\(second)")}
            write("counts", "\(second)s samples=\(transcription.measured.count) entries=\(liveEntries.count)")
        }
        let file = currentSessionFile
        stopSession()
        if let file {try? FileManager.default.copyItem(at: file, to: dir.appendingPathComponent("session.md"))}
        if !transcription.measured.isEmpty {try? transcription.measured.withUnsafeBytes {try Data($0).write(to: dir.appendingPathComponent("system.raw"))}}
        write("done",Date().description)
    }
}
