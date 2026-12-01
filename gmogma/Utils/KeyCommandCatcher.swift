//
//  KeyCommandCatcher.swift
//  gmogma
//
//  Routes hardware keyboard commands to the editor.
//

import SwiftUI
import UIKit

enum EditorKeyCommand {
    case nudge(dx: Double, dy: Double)
    case delete
    case undo
    case redo
    case duplicate
    case copy
    case cut
    case paste
    case group
    case ungroup
    case bringForward
    case sendBackward
    case bringToFront
    case sendToBack
    case zoomIn
    case zoomOut
}

private struct KeyBinding {
    let input: String
    let flags: UIKeyModifierFlags
    let action: EditorKeyCommand

    var key: String { "\(input)#\(flags.rawValue)" }
}

private let keyBindings: [KeyBinding] = [
    KeyBinding(input: UIKeyCommand.inputUpArrow, flags: [], action: .nudge(dx: 0, dy: -1)),
    KeyBinding(input: UIKeyCommand.inputDownArrow, flags: [], action: .nudge(dx: 0, dy: 1)),
    KeyBinding(input: UIKeyCommand.inputLeftArrow, flags: [], action: .nudge(dx: -1, dy: 0)),
    KeyBinding(input: UIKeyCommand.inputRightArrow, flags: [], action: .nudge(dx: 1, dy: 0)),
    KeyBinding(input: UIKeyCommand.inputUpArrow, flags: [.shift], action: .nudge(dx: 0, dy: -10)),
    KeyBinding(input: UIKeyCommand.inputDownArrow, flags: [.shift], action: .nudge(dx: 0, dy: 10)),
    KeyBinding(input: UIKeyCommand.inputLeftArrow, flags: [.shift], action: .nudge(dx: -10, dy: 0)),
    KeyBinding(input: UIKeyCommand.inputRightArrow, flags: [.shift], action: .nudge(dx: 10, dy: 0)),
    KeyBinding(input: "\u{8}", flags: [], action: .delete),
    KeyBinding(input: "z", flags: [.command], action: .undo),
    KeyBinding(input: "z", flags: [.command, .shift], action: .redo),
    KeyBinding(input: "d", flags: [.command], action: .duplicate),
    KeyBinding(input: "c", flags: [.command], action: .copy),
    KeyBinding(input: "x", flags: [.command], action: .cut),
    KeyBinding(input: "v", flags: [.command], action: .paste),
    KeyBinding(input: "g", flags: [.command], action: .group),
    KeyBinding(input: "g", flags: [.command, .shift], action: .ungroup),
    KeyBinding(input: "]", flags: [.command], action: .bringForward),
    KeyBinding(input: "[", flags: [.command], action: .sendBackward),
    KeyBinding(input: "]", flags: [.command, .shift], action: .bringToFront),
    KeyBinding(input: "[", flags: [.command, .shift], action: .sendToBack),
    KeyBinding(input: "+", flags: [], action: .zoomIn),
    KeyBinding(input: "=", flags: [], action: .zoomIn),
    KeyBinding(input: "-", flags: [], action: .zoomOut)
]

struct KeyCommandCatcher: UIViewControllerRepresentable {
    var onCommand: (EditorKeyCommand) -> Void
    var onSpaceChanged: (Bool) -> Void

    func makeUIViewController(context: Context) -> KeyCommandViewController {
        let controller = KeyCommandViewController()
        controller.onCommand = onCommand
        controller.onSpaceChanged = onSpaceChanged
        return controller
    }

    func updateUIViewController(_ controller: KeyCommandViewController, context: Context) {
        controller.onCommand = onCommand
        controller.onSpaceChanged = onSpaceChanged
    }
}

final class KeyCommandViewController: UIViewController {
    var onCommand: ((EditorKeyCommand) -> Void)?
    var onSpaceChanged: ((Bool) -> Void)?

    private var keyboardObserver: NSObjectProtocol?

    override var canBecomeFirstResponder: Bool { true }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()

        keyboardObserver = NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillHideNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.becomeFirstResponder()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if let keyboardObserver {
            NotificationCenter.default.removeObserver(keyboardObserver)
        }
        keyboardObserver = nil
    }

    override var keyCommands: [UIKeyCommand]? {
        keyBindings.map { binding in
            let command = UIKeyCommand(
                input: binding.input,
                modifierFlags: binding.flags,
                action: #selector(handleCommand(_:))
            )
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    @objc private func handleCommand(_ sender: UIKeyCommand) {
        guard let input = sender.input else { return }
        let flags = sender.modifierFlags.intersection([.command, .shift, .alternate, .control])
        let key = "\(input)#\(flags.rawValue)"
        guard let binding = keyBindings.first(where: { $0.key == key }) else { return }
        onCommand?(binding.action)
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for press in presses where press.key?.keyCode == .keyboardSpacebar {
            onSpaceChanged?(true)
            handled = true
        }
        if !handled {
            super.pressesBegan(presses, with: event)
        }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for press in presses where press.key?.keyCode == .keyboardSpacebar {
            onSpaceChanged?(false)
            handled = true
        }
        if !handled {
            super.pressesEnded(presses, with: event)
        }
    }
}
