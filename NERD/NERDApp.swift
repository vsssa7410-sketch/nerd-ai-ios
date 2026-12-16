import Observation
import SwiftUI

@main
struct NERDApp: App {
    @State private var app = AppState()

    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView()
                    .tabItem { Label("ИИ", systemImage: "bubble.left.and.bubble.right") }
                AcademyView()
                    .tabItem { Label("Академия", systemImage: "books.vertical") }
                LearningView()
                    .tabItem { Label("Учёба", systemImage: "chart.bar") }
                StudioView()
                    .tabItem { Label("Студия", systemImage: "wand.and.stars") }
                SettingsView(embedded: true)
                    .tabItem { Label("Профиль", systemImage: "person.crop.circle") }
            }
            .environment(app)
            .preferredColorScheme(.dark)
            .tint(NerdTheme.accent)
        }
    }
}
