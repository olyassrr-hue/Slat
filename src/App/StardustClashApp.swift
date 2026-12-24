import SwiftUI

@main
struct StardustClashApp: App {
    var body: some Scene {
        WindowGroup {
            GameRootView()
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }
}
