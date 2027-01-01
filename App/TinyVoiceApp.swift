import SwiftUI

@main
struct TinyVoiceApp: App {
    @StateObject private var service = DictationService()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .id(service.homeRequests)  // a new one leaves any open page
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
