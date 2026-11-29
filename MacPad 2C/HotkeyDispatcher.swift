//  HotkeyDispatcher.swift
//  MacPad 2C

import Foundation
import CoreGraphics
import Carbon

/// Carbon virtual key codes used for CGEvent injection.
enum VK: CGKeyCode, Sendable {
    case a = 0x00, s = 0x01, d = 0x02, f = 0x03
    case z = 0x06, x = 0x07, c = 0x08, v = 0x09
    case one = 0x12, two = 0x13, three = 0x14, four = 0x15
    case five = 0x16, six = 0x17, seven = 0x19, eight = 0x1A
    case nine = 0x1C, zero = 0x1D
    case minus = 0x1B, equal = 0x18
    case backslash = 0x2A, quote = 0x32
    case space = 0x31, returnKey = 0x24, escape = 0x35
    case command = 0x37, option = 0x3A, control = 0x3B, shift = 0x38
    case p = 0x2D
    case leftArrow = 0x7B, rightArrow = 0x7C, upArrow = 0x7E, downArrow = 0x7D
    case f1 = 0x7A, f2 = 0x7F, f3 = 0x80, f4 = 0x81, f5 = 0x82
    case f6 = 0x83, f7 = 0x84, f8 = 0x85, f9 = 0x86, f10 = 0x87
    case f11 = 0x88, f12 = 0x89
    case f13 = 0x64, f14 = 0x65, f15 = 0x66, f16 = 0x67, f17 = 0x68
    case f18 = 0x69, f19 = 0x6A, f20 = 0x6B
}

struct HotkeyAction: Equatable, Sendable {
    var keyCode: VK
    var flags: CGEventFlags = []
}

enum HotkeyTrigger: Equatable, Sendable {
    case single(ControllerButton)
    case chord(Set<ControllerButton>)
}

struct HotkeyMapping: Equatable, Sendable {
    var trigger: HotkeyTrigger
    var action: HotkeyAction
    var label: String
}

enum HotkeyProfile: String, CaseIterable, Codable, Sendable {
    case openEmu = "OpenEmu"
    case retroArch = "RetroArch"
    case pcsx2 = "PCSX2"
    case dolphin = "Dolphin"
    case custom = "Custom"

    var displayName: String { rawValue }

    var mappings: [HotkeyMapping] {
        switch self {
        case .openEmu:
            return [
                HotkeyMapping(trigger: .single(.l4), action: HotkeyAction(keyCode: .f5), label: "Save State"),
                HotkeyMapping(trigger: .single(.r4), action: HotkeyAction(keyCode: .f7), label: "Load State"),
                HotkeyMapping(trigger: .single(.capture), action: HotkeyAction(keyCode: .f4), label: "Pause"),
                HotkeyMapping(trigger: .single(.home), action: HotkeyAction(keyCode: .escape), label: "Fast Forward / Menu"),
            ]
        case .retroArch:
            return [
                HotkeyMapping(trigger: .single(.l4), action: HotkeyAction(keyCode: .f1, flags: .maskCommand), label: "Save State"),
                HotkeyMapping(trigger: .single(.r4), action: HotkeyAction(keyCode: .f2, flags: .maskCommand), label: "Load State"),
                HotkeyMapping(trigger: .single(.capture), action: HotkeyAction(keyCode: .p, flags: .maskCommand), label: "Pause"),
                HotkeyMapping(trigger: .single(.home), action: HotkeyAction(keyCode: .f10), label: "Fast Forward"),
            ]
        case .pcsx2:
            return [
                HotkeyMapping(trigger: .single(.l4), action: HotkeyAction(keyCode: .f3), label: "Save State"),
                HotkeyMapping(trigger: .single(.r4), action: HotkeyAction(keyCode: .f4), label: "Load State"),
                HotkeyMapping(trigger: .single(.capture), action: HotkeyAction(keyCode: .f1), label: "Pause"),
                HotkeyMapping(trigger: .chord([.l1, .r1]), action: HotkeyAction(keyCode: .f10), label: "Fast Forward"),
            ]
        case .dolphin:
            return [
                HotkeyMapping(trigger: .single(.l4), action: HotkeyAction(keyCode: .f2), label: "Save State"),
                HotkeyMapping(trigger: .single(.r4), action: HotkeyAction(keyCode: .f3), label: "Load State"),
                HotkeyMapping(trigger: .single(.capture), action: HotkeyAction(keyCode: .f1), label: "Pause"),
                HotkeyMapping(trigger: .single(.home), action: HotkeyAction(keyCode: .f4), label: "Fast Forward"),
            ]
        case .custom:
            return []
        }
    }
}

final class HotkeyDispatcher: Sendable {
    var profile: HotkeyProfile = .openEmu {
        didSet { previousPressed.removeAll() }
    }
    var isPaused: Bool = false

    private var previousPressed: Set<ControllerButton> = []

    var mappings: [HotkeyMapping] {
        profile.mappings
    }

    func requestAccessibility() {
    let options: [CFString: Bool] = [
        kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true
    ]
    AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    var accessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    func dispatch(previous: ControllerState, current: ControllerState) {
        guard isPaused == false else { return }
        guard accessibilityGranted else { return }

        let prev = Set(previous.buttons.filter { $0.value }.map { $0.key })
        let curr = Set(current.buttons.filter { $0.value }.map { $0.key })

        let justPressed = curr.subtracting(prev)

        for mapping in mappings {
            switch mapping.trigger {
            case .single(let button):
                guard justPressed.contains(button) else { continue }
                fire(mapping.action)
            case .chord(let buttons):
                guard buttons.isSubset(of: curr) else { continue }
                guard !buttons.isSubset(of: prev) else { continue }
                fire(mapping.action)
            }
        }

        previousPressed = curr
    }

    private func fire(_ action: HotkeyAction) {
        guard let eventDown = CGEvent(keyboardEventSource: nil, virtualKey: action.keyCode.rawValue, keyDown: true) else { return }
        guard let eventUp = CGEvent(keyboardEventSource: nil, virtualKey: action.keyCode.rawValue, keyDown: false) else { return }
        eventDown.flags = action.flags
        eventUp.flags = action.flags

        // Post to the annotated session event tap so background apps receive it.
        eventDown.post(tap: .cgAnnotatedSessionEventTap)
        eventUp.post(tap: .cgAnnotatedSessionEventTap)
    }
}
