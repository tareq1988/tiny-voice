import SwiftUI

struct Logo: View {
    let size: CGFloat

    var body: some View {
        Image("Logo").resizable().frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
            .accessibilityHidden(true)
    }
}

enum Links {
    static let apps = URL(string: "https://tareq.co/apps/")!
    static let privacy = URL(string: "https://tareq.co/apps/privacy/")!
    static let terms = URL(string: "https://tareq.co/apps/terms/")!
    static let email = "apps@tareq.co"
    static let mail = URL(string: "mailto:\(email)?subject=TinyVoice")!
}
