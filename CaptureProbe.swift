import Foundation
import AppKit
import ScreenCaptureKit

// Build alongside the untouched LiveScriber SystemAudioCapture.swift file.
@main struct CaptureProbe {
    @MainActor static func main() async throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let capture = SystemAudioCapture()
        var samples = [Float]()
        capture.onSamples = { samples.append(contentsOf: $0) }
        do {
            let displays = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false).displays
            print("Displays:", displays.count)
            try await capture.start()
        } catch {
            print("Capture failed:", error.localizedDescription)
            exit(1)
        }
        let player = Process()
        player.executableURL = URL(fileURLWithPath: "/usr/bin/afplay")
        player.arguments = ["speech.mp3"]
        try player.run()
        try await Task.sleep(for: .seconds(33))
        capture.stop()
        let peak = samples.map { abs($0) }.max() ?? 0
        print("Captured", samples.count, "peak", peak)
        try samples.withUnsafeBytes { try Data($0).write(to: URL(fileURLWithPath: "results/system.raw")) }
        if peak < 0.005 || player.isRunning || player.terminationStatus != 0 {exit(2)}
    }
}
