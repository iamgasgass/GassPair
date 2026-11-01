import SwiftUI

@main
struct GassPairApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Keep-alive defaults used by BackgroundAudioManager /
        // BackgroundLocationManager (same values as StikDebug's AppBootstrapper).
        UserDefaults.standard.register(defaults: [
            "keepAliveAudio": true,
            "keepAliveLocation": true
        ])
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: "keepAliveAudio"), !defaults.bool(forKey: "keepAliveLocation") {
            defaults.set(true, forKey: "keepAliveAudio")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                IntegratedUsbmuxdCompanion.shared.appBecameActive()
            }
        }
    }
}
