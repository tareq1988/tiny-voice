import SwiftUI

/// Shown when the keyboard in another app opened this one. iOS has no way to
/// send the user back from here, so this acts out the swipe that does.
struct ReturnView: View {
    let isReady: Bool
    let stay: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Spacer()
                Button("Stay in TinyVoice", action: stay).font(.subheadline)
            }
            Spacer(minLength: 0)
            Label(isReady ? "Microphone is ready" : "Starting the microphone…", systemImage: "mic.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            Text("Swipe back to your app")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            SwipeDemo().padding(.vertical, 20)
            Spacer(minLength: 0)
            Text("Swipe right along the bottom edge of your screen").font(.headline)
            Text("Then tap the mic and speak.").foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground), ignoresSafeAreaEdges: .all)
    }
}

/// A small iPhone: the finger drags the home bar, TinyVoice leaves to the right
/// and the other app, with the keyboard open, comes in from the left.
private struct SwipeDemo: View {
    private struct Frame {
        var swipe = 0.0  // 0: TinyVoice, 1: the other app
        var finger = 0.0  // opacity
        var screen = 1.0  // opacity, hides the jump back to the start
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let size = CGSize(width: 176, height: 340)

    var body: some View {
        Group {
            if reduceMotion {
                phone(Frame(swipe: 0.5, finger: 1))
            } else {
                KeyframeAnimator(initialValue: Frame(), repeating: true) { phone($0) } keyframes: { _ in
                    KeyframeTrack(\.swipe) {
                        LinearKeyframe(0, duration: 0.9)
                        CubicKeyframe(1, duration: 0.8)
                        LinearKeyframe(1, duration: 1.7)
                    }
                    KeyframeTrack(\.finger) {
                        LinearKeyframe(0, duration: 0.4)
                        LinearKeyframe(1, duration: 0.3)
                        LinearKeyframe(1, duration: 0.9)
                        LinearKeyframe(0, duration: 0.3)
                        LinearKeyframe(0, duration: 1.5)
                    }
                    KeyframeTrack(\.screen) {
                        LinearKeyframe(1, duration: 3.1)
                        LinearKeyframe(0, duration: 0.3)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func phone(_ frame: Frame) -> some View {
        let travel = size.width + 14
        return ZStack {
            ZStack {
                otherApp.offset(x: (frame.swipe - 1) * travel)
                tinyVoice.offset(x: frame.swipe * travel)
            }
            .opacity(frame.screen)
            VStack {
                Spacer()
                Capsule().fill(Color.primary).frame(width: 62, height: 5).padding(.bottom, 8)
            }
            Circle()
                .fill(Color.accentColor.opacity(0.35))
                .overlay(Circle().stroke(Color.accentColor, lineWidth: 2))
                .frame(width: 38, height: 38)
                .offset(x: (frame.swipe - 0.5) * 104, y: size.height / 2 - 14)
                .opacity(frame.finger)
        }
        .frame(width: size.width, height: size.height)
        .background(Color(.systemGray4))
        .clipShape(RoundedRectangle(cornerRadius: 30))
        .overlay(RoundedRectangle(cornerRadius: 30).strokeBorder(Color(.systemGray), lineWidth: 4))
    }

    private var tinyVoice: some View {
        Logo(size: 60)
            .frame(width: size.width, height: size.height)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 26))
    }

    /// A chat with the TinyVoice keyboard open.
    private var otherApp: some View {
        VStack(spacing: 8) {
            bubble(width: 92, color: Color(.systemGray5), side: .leading)
            bubble(width: 70, color: Color.accentColor.opacity(0.8), side: .trailing)
            bubble(width: 104, color: Color(.systemGray5), side: .leading)
            Spacer()
            Capsule().stroke(Color(.systemGray3)).frame(height: 24).padding(.horizontal, 12)
            Image(systemName: "mic.fill")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(Color.accentColor, in: Circle())
                .frame(maxWidth: .infinity)
                .frame(height: 112)
                .background(Color(.systemGray5))
        }
        .padding(.top, 34)
        .frame(width: size.width, height: size.height)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 26))
    }

    private func bubble(width: CGFloat, color: Color, side: Alignment) -> some View {
        RoundedRectangle(cornerRadius: 11).fill(color)
            .frame(width: width, height: 24)
            .frame(maxWidth: .infinity, alignment: side)
            .padding(.horizontal, 12)
    }
}
