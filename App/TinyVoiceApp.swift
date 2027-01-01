import SwiftUI

@main
struct TinyVoiceApp: App {
    @StateObject private var service = DictationService()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(service)
                .onOpenURL { service.open($0) }
        }
    }
}
