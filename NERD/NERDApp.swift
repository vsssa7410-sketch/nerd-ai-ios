import Observation
import SwiftUI

@main
struct NERDApp: App {
    @State private var app = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(app)
                .preferredColorScheme(.dark)
                .tint(NerdTheme.accent)
        }
    }
}
