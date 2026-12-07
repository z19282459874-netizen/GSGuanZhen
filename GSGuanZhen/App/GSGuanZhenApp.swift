import SwiftUI

@main
struct GSGuanZhenApp: App {
    @UIApplicationDelegateAdaptor(GSAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}
