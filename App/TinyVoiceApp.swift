import SwiftUI

@main
struct TinyVoiceApp: App {
    @StateObject private var service = DictationService()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .overlay {
                    if service.showsWayBack {
                        ReturnView(isReady: service.state.phase != .off) { service.hideWayBack() }
                    }
                }
                .environmentObject(service)
                .onOpenURL { service.open($0) }
        }
    }
}
