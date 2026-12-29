import SwiftUI

/// Multi-touch friendly on-screen arcade controls.
/// Left pad supports thumb sliding seamlessly between Left and Right.
/// Right side provides independent B (Run/Dash) and A (Jump) buttons.
struct TouchControlsView: View {
    let input: InputState

    @State private var leftPressed = false
    @State private var rightPressed = false
    @State private var runPressed = false
    @State private var jumpPressed = false

    var body: some View {
        HStack(alignment: .bottom) {
            directionalPad
            Spacer()
            actionButtons
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 16)
    }

    private var directionalPad: some View {
        HStack(spacing: 14) {
            directionCap(symbol: "chevron.left", isPressed: leftPressed)
            directionCap(symbol: "chevron.right", isPressed: rightPressed)
        }
        .frame(width: 158, height: 74)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let isLeft = value.location.x < 79
                    leftPressed = isLeft
                    rightPressed = !isLeft
                    input.left = isLeft
                    input.right = !isLeft
                }
                .onEnded { _ in
                    leftPressed = false
                    rightPressed = false
                    input.left = false
                    input.right = false
                }
        )
    }

    private func directionCap(symbol: String, isPressed: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isPressed ? Color.white.opacity(0.45) : Color.black.opacity(0.32))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(isPressed ? 0.95 : 0.50), lineWidth: 2)
                )
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .black))
                .foregroundColor(.white.opacity(isPressed ? 1.0 : 0.85))
        }
        .frame(width: 70, height: 64)
        .scaleEffect(isPressed ? 0.94 : 1.0)
        .animation(.easeOut(duration: 0.08), value: isPressed)
    }

    private var actionButtons: some View {
        HStack(alignment: .bottom, spacing: 18) {
            // Run (B)
            arcadeButton(
                label: "B",
                sublabel: "RUN",
                tint: Color(red: 1.0, green: 0.62, blue: 0.14),
                size: 62,
                isPressed: runPressed
            )
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !runPressed {
                            runPressed = true
                            input.run = true
                        }
                    }
                    .onEnded { _ in
                        runPressed = false
                        input.run = false
                    }
            )

            // Jump (A)
            arcadeButton(
                label: "A",
                sublabel: "JUMP",
                tint: Color(red: 0.95, green: 0.24, blue: 0.22),
                size: 76,
                isPressed: jumpPressed
            )
            .offset(y: -8)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !jumpPressed {
                            jumpPressed = true
                            input.setJump(true)
                        }
                    }
                    .onEnded { _ in
                        jumpPressed = false
                        input.setJump(false)
                    }
            )
        }
    }

    private func arcadeButton(
        label: String,
        sublabel: String,
        tint: Color,
        size: CGFloat,
        isPressed: Bool
    ) -> some View {
        ZStack {
            Circle()
                .fill(tint.opacity(isPressed ? 0.85 : 0.52))
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(isPressed ? 1.0 : 0.65), lineWidth: 2.5)
                )
                .shadow(color: .black.opacity(0.35), radius: 4, x: 0, y: 3)
            VStack(spacing: -2) {
                Text(label)
                    .font(.system(size: size * 0.34, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(sublabel)
                    .font(.system(size: 8, weight: .heavy, design: .monospaced))
                    .foregroundColor(.white.opacity(0.9))
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(isPressed ? 0.91 : 1.0)
        .animation(.easeOut(duration: 0.08), value: isPressed)
    }
}
