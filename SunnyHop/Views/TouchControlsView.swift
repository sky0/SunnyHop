import SwiftUI

/// Button-free full-screen gesture controller for SunnyHop.
/// - Drag left/right anywhere on screen to walk or run smoothly.
/// - Drag/swipe upward (or quick tap anywhere) to jump/bounce.
/// - A soft floating ring tracks the active thumb and disappears on lift.
struct TouchControlsView: View {
    let input: InputState

    @State private var anchor: CGPoint?
    @State private var current: CGPoint?
    @State private var touchStartTime: Date?
    @State private var maxMove: CGFloat = 0
    @State private var holdingUp = false
    @State private var showHint = true
    @State private var jumpPulseWorkItem: DispatchWorkItem?

    var body: some View {
        ZStack {
            // Invisible full-screen gesture surface
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if anchor == nil {
                                anchor = value.startLocation
                                touchStartTime = Date()
                                maxMove = 0
                                holdingUp = false
                                dismissHint()
                            }
                            current = value.location
                            applyDrag()
                        }
                        .onEnded { _ in
                            let elapsed = Date().timeIntervalSince(touchStartTime ?? Date())
                            let wasQuickTap = elapsed < 0.24 && maxMove < 18
                            let wasQuickFlickUp = holdingUp && elapsed < 0.26
                            resetTouch()
                            if wasQuickTap || wasQuickFlickUp {
                                triggerBouncePulse()
                            }
                        }
                )

            // Soft active touch ring (hidden when not touching)
            if let anchor, let current {
                let dx = max(-34, min(34, current.x - anchor.x))
                let dy = max(-34, min(34, current.y - anchor.y))
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.08))
                        .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 2))
                        .frame(width: 68, height: 68)
                        .position(anchor)
                    Circle()
                        .fill(holdingUp ? Color(red: 1.0, green: 0.86, blue: 0.28).opacity(0.72) : Color.white.opacity(0.50))
                        .frame(width: 28, height: 28)
                        .position(x: anchor.x + dx, y: anchor.y + dy)
                }
                .allowsHitTesting(false)
            }

            // Subtle auto-fading hint near the bottom
            if showHint {
                VStack {
                    Spacer()
                    Text("Drag ◀▶ to run · Tap or swipe ▲ to bounce")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white.opacity(0.92))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.black.opacity(0.42))
                        .clipShape(Capsule())
                        .padding(.bottom, 18)
                }
                .transition(.opacity)
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) {
                dismissHint()
            }
        }
        .onDisappear {
            jumpPulseWorkItem?.cancel()
            resetTouch()
        }
    }

    private func dismissHint() {
        guard showHint else { return }
        withAnimation(.easeOut(duration: 0.45)) {
            showHint = false
        }
    }

    private func applyDrag() {
        guard let a = anchor, let c = current else { return }
        var dx = c.x - a.x
        let dy = c.y - a.y
        maxMove = max(maxMove, hypot(dx, dy))

        // Gently follow wide horizontal drags so direction reversal feels instant
        if abs(dx) > 105 {
            let newAnchorX = c.x - (dx > 0 ? 105 : -105)
            anchor = CGPoint(x: newAnchorX, y: a.y)
            dx = c.x - newAnchorX
        }

        if dx <= -12 {
            input.left = true
            input.right = false
            input.run = abs(dx) >= 48
        } else if dx >= 12 {
            input.right = true
            input.left = false
            input.run = abs(dx) >= 48
        } else {
            input.left = false
            input.right = false
            input.run = false
        }

        if dy <= -26 {
            if !holdingUp {
                holdingUp = true
                input.setJump(true)
            }
        } else if dy > -12 && holdingUp {
            holdingUp = false
            input.setJump(false)
            if dy > 60, let currentAnchor = anchor {
                anchor = CGPoint(x: currentAnchor.x, y: c.y - 60)
            }
        }
    }

    private func resetTouch() {
        anchor = nil
        current = nil
        touchStartTime = nil
        holdingUp = false
        input.left = false
        input.right = false
        input.run = false
        input.setJump(false)
    }

    private func triggerBouncePulse() {
        jumpPulseWorkItem?.cancel()
        input.setJump(false)
        input.setJump(true)
        let work = DispatchWorkItem {
            if !holdingUp {
                input.setJump(false)
            }
        }
        jumpPulseWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.26, execute: work)
    }
}
