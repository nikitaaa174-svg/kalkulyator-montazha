import SwiftUI

@main
struct MontazhApp: App {
    var body: some Scene {
        WindowGroup {
            WebViewScreen()
                .ignoresSafeArea()
                .preferredColorScheme(.light)
        }
    }
}
