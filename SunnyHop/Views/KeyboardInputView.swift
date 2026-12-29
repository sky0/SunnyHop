import SwiftUI
import UIKit

/// Invisible responder view enabling hardware keyboard controls (Arrow keys, WASD, Space, Shift, Esc)
/// when running SunnyHop in the iOS Simulator or on an iPad with a keyboard.
struct KeyboardInputView: UIViewRepresentable {
    let input: InputState
    let onPauseToggle: () -> Void

    func makeUIView(context: Context) -> KeyCaptureUIView {
        let view = KeyCaptureUIView()
        view.input = input
        view.onPauseToggle = onPauseToggle
        DispatchQueue.main.async {
            view.becomeFirstResponder()
        }
        return view
    }

    func updateUIView(_ uiView: KeyCaptureUIView, context: Context) {
        uiView.input = input
        uiView.onPauseToggle = onPauseToggle
    }
}

final class KeyCaptureUIView: UIView {
    var input: InputState?
    var onPauseToggle: (() -> Void)?

    override var canBecomeFirstResponder: Bool { true }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            becomeFirstResponder()
        }
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for press in presses {
            guard let keyCode = press.key?.keyCode else { continue }
            switch keyCode {
            case .keyboardLeftArrow, .keyboardA:
                input?.left = true
                handled = true
            case .keyboardRightArrow, .keyboardD:
                input?.right = true
                handled = true
            case .keyboardSpacebar, .keyboardUpArrow, .keyboardW, .keyboardZ:
                input?.setJump(true)
                handled = true
            case .keyboardLeftShift, .keyboardRightShift, .keyboardX:
                input?.run = true
                handled = true
            case .keyboardEscape, .keyboardP:
                onPauseToggle?()
                handled = true
            default:
                break
            }
        }
        if !handled {
            super.pressesBegan(presses, with: event)
        }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for press in presses {
            guard let keyCode = press.key?.keyCode else { continue }
            switch keyCode {
            case .keyboardLeftArrow, .keyboardA:
                input?.left = false
                handled = true
            case .keyboardRightArrow, .keyboardD:
                input?.right = false
                handled = true
            case .keyboardSpacebar, .keyboardUpArrow, .keyboardW, .keyboardZ:
                input?.setJump(false)
                handled = true
            case .keyboardLeftShift, .keyboardRightShift, .keyboardX:
                input?.run = false
                handled = true
            default:
                break
            }
        }
        if !handled {
            super.pressesEnded(presses, with: event)
        }
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        input?.reset()
        super.pressesCancelled(presses, with: event)
    }
}
