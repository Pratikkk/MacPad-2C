//  ControllerState.swift
//  MacPad 2C

import Foundation

// MARK: - Button bitmask definitions

enum ControllerButton: String, CaseIterable, Codable, Hashable, Sendable {
    case a, b, x, y
    case l1, r1
    case l3, r3
    case view, menu
    case home, capture
    case l4, r4

    var displayName: String {
        switch self {
        case .a: return "A"
        case .b: return "B"
        case .x: return "X"
        case .y: return "Y"
        case .l1: return "L1"
        case .r1: return "R1"
        case .l3: return "L3"
        case .r3: return "R3"
        case .view: return "View"
        case .menu: return "Menu"
        case .home: return "Home"
        case .capture: return "Capture"
        case .l4: return "L4"
        case .r4: return "R4"
        }
    }
}

// MARK: - D-pad hat switch

enum DPad: Int, CaseIterable, Codable, Hashable, Sendable {
    case centered = -1
    case up = 0
    case upRight = 1
    case right = 2
    case downRight = 3
    case down = 4
    case downLeft = 5
    case left = 6
    case upLeft = 7

    var displayName: String {
        switch self {
        case .centered: return "Centered"
        case .up: return "Up"
        case .upRight: return "Up-Right"
        case .right: return "Right"
        case .downRight: return "Down-Right"
        case .down: return "Down"
        case .downLeft: return "Down-Left"
        case .left: return "Left"
        case .upLeft: return "Up-Left"
        }
    }
}

// MARK: - Axis definitions

enum StickAxis: String, CaseIterable, Codable, Hashable, Sendable {
    case leftX, leftY, rightX, rightY

    var displayName: String {
        switch self {
        case .leftX: return "Left X"
        case .leftY: return "Left Y"
        case .rightX: return "Right X"
        case .rightY: return "Right Y"
        }
    }
}

enum TriggerAxis: String, CaseIterable, Codable, Hashable, Sendable {
    case left, right

    var displayName: String {
        switch self {
        case .left: return "Left Trigger"
        case .right: return "Right Trigger"
        }
    }
}

// MARK: - Byte layout configuration

struct AxisLayout: Codable, Hashable, Sendable {
    /// Byte index in the HID report.
    var byteIndex: Int
    /// Raw minimum value reported by the device (default 0).
    var rawMin: UInt8 = 0
    /// Raw maximum value reported by the device (default 255).
    var rawMax: UInt8 = 255
    /// Invert the normalized axis direction.
    var inverted: Bool = false
    /// Deadzone applied to sticks (0.0...1.0). Values within are treated as center.
    var deadzone: Double = 0.12
}

struct ButtonLayout: Codable, Hashable, Sendable {
    var byteIndex: Int
    var bitMask: UInt8
}

struct HatLayout: Codable, Hashable, Sendable {
    var byteIndex: Int
    /// -1 means the byte holds a hat value directly (0-7, -1 centered).
    /// When set, bitMask extracts individual direction bits instead.
    var bitMask: UInt8? = nil
}

struct ByteLayout: Codable, Hashable, Sendable {
    var sticks: [StickAxis: AxisLayout] = defaultStickLayouts()
    var triggers: [TriggerAxis: AxisLayout] = defaultTriggerLayouts()
    var hat: HatLayout = HatLayout(byteIndex: 5)
    var buttons: [ControllerButton: ButtonLayout] = defaultButtonLayouts()

    static func defaultStickLayouts() -> [StickAxis: AxisLayout] {
        [
            .leftX: AxisLayout(byteIndex: 1, deadzone: 0.12),
            .leftY: AxisLayout(byteIndex: 2, inverted: true, deadzone: 0.12),
            .rightX: AxisLayout(byteIndex: 3, deadzone: 0.12),
            .rightY: AxisLayout(byteIndex: 4, inverted: true, deadzone: 0.12),
        ]
    }

    static func defaultTriggerLayouts() -> [TriggerAxis: AxisLayout] {
        [
            .left: AxisLayout(byteIndex: 6),
            .right: AxisLayout(byteIndex: 7),
        ]
    }

    static func defaultButtonLayouts() -> [ControllerButton: ButtonLayout] {
        [
            .a: ButtonLayout(byteIndex: 0, bitMask: 0x01),
            .b: ButtonLayout(byteIndex: 0, bitMask: 0x02),
            .x: ButtonLayout(byteIndex: 0, bitMask: 0x04),
            .y: ButtonLayout(byteIndex: 0, bitMask: 0x08),
            .l1: ButtonLayout(byteIndex: 0, bitMask: 0x10),
            .r1: ButtonLayout(byteIndex: 0, bitMask: 0x20),
            .l3: ButtonLayout(byteIndex: 0, bitMask: 0x40),
            .r3: ButtonLayout(byteIndex: 0, bitMask: 0x80),
            .view: ButtonLayout(byteIndex: 1, bitMask: 0x01),
            .menu: ButtonLayout(byteIndex: 1, bitMask: 0x02),
            .home: ButtonLayout(byteIndex: 1, bitMask: 0x04),
            .capture: ButtonLayout(byteIndex: 1, bitMask: 0x08),
            .l4: ButtonLayout(byteIndex: 1, bitMask: 0x10),
            .r4: ButtonLayout(byteIndex: 1, bitMask: 0x20),
        ]
    }
}

// MARK: - Persistence

extension ByteLayout {
    static var configURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = support.appendingPathComponent("MacPad 2C", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("layout.json")
    }

    func save() throws {
        let data = try JSONEncoder().encode(self)
        try data.write(to: ByteLayout.configURL, options: .atomic)
    }

    static func load() -> ByteLayout {
        guard let data = try? Data(contentsOf: configURL),
              let layout = try? JSONDecoder().decode(ByteLayout.self, from: data) else {
            return ByteLayout()
        }
        return layout
    }
}

// MARK: - Parsed controller state

struct ControllerState: Equatable, Sendable {
    var buttons: [ControllerButton: Bool] = Dictionary(uniqueKeysWithValues: ControllerButton.allCases.map { ($0, false) })
    var dpad: DPad = .centered
    var leftStickX: Double = 0.0
    var leftStickY: Double = 0.0
    var rightStickX: Double = 0.0
    var rightStickY: Double = 0.0
    var leftTrigger: Double = 0.0
    var rightTrigger: Double = 0.0
    var rawBytes: [UInt8] = []

    mutating func reset() {
        buttons = Dictionary(uniqueKeysWithValues: ControllerButton.allCases.map { ($0, false) })
        dpad = .centered
        leftStickX = 0.0
        leftStickY = 0.0
        rightStickX = 0.0
        rightStickY = 0.0
        leftTrigger = 0.0
        rightTrigger = 0.0
        rawBytes = []
    }

    func isPressed(_ button: ControllerButton) -> Bool {
        buttons[button] ?? false
    }
}

// MARK: - Report parsing

final class ControllerParser {
    private let layout: ByteLayout

    init(layout: ByteLayout = ByteLayout.load()) {
        self.layout = layout
    }

    func parse(_ bytes: [UInt8]) -> ControllerState {
        var state = ControllerState()
        state.rawBytes = bytes

        for (button, buttonLayout) in layout.buttons {
            guard buttonLayout.byteIndex < bytes.count else { continue }
            state.buttons[button] = (bytes[buttonLayout.byteIndex] & buttonLayout.bitMask) != 0
        }

        state.dpad = parseHat(bytes)

        state.leftStickX = normalizeStick(bytes, layout: layout.sticks[.leftX]!)
        state.leftStickY = normalizeStick(bytes, layout: layout.sticks[.leftY]!)
        state.rightStickX = normalizeStick(bytes, layout: layout.sticks[.rightX]!)
        state.rightStickY = normalizeStick(bytes, layout: layout.sticks[.rightY]!)

        state.leftTrigger = normalizeTrigger(bytes, layout: layout.triggers[.left]!)
        state.rightTrigger = normalizeTrigger(bytes, layout: layout.triggers[.right]!)

        return state
    }

    private func parseHat(_ bytes: [UInt8]) -> DPad {
        let hat = layout.hat
        guard hat.byteIndex < bytes.count else { return .centered }
        let value: Int
        if let mask = hat.bitMask {
            let bits = bytes[hat.byteIndex] & mask
            value = hatValue(fromBits: bits)
        } else {
            value = Int(bytes[hat.byteIndex])
        }
        return DPad(rawValue: value) ?? .centered
    }

    private func hatValue(fromBits bits: UInt8) -> Int {
        // Bitmask-based hat: bit 0=up, 1=right, 2=down, 3=left
        let up = (bits & 0x01) != 0
        let right = (bits & 0x02) != 0
        let down = (bits & 0x04) != 0
        let left = (bits & 0x08) != 0
        switch (up, right, down, left) {
        case (true, false, false, false): return 0
        case (true, true, false, false): return 1
        case (false, true, false, false): return 2
        case (false, true, true, false): return 3
        case (false, false, true, false): return 4
        case (false, false, true, true): return 5
        case (false, false, false, true): return 6
        case (true, false, false, true): return 7
        default: return -1
        }
    }

    private func normalizeStick(_ bytes: [UInt8], layout: AxisLayout) -> Double {
        guard layout.byteIndex < bytes.count else { return 0.0 }
        let raw = Int(bytes[layout.byteIndex])
        let rmin = Int(layout.rawMin)
        let rmax = Int(layout.rawMax)
        let range = Double(rmax - rmin)
        guard range > 0 else { return 0.0 }
        var norm = Double(raw - rmin) / range * 2.0 - 1.0
        norm = max(-1.0, min(1.0, norm))
        if abs(norm) < layout.deadzone { norm = 0.0 }
        if layout.inverted { norm = -norm }
        return norm
    }

    private func normalizeTrigger(_ bytes: [UInt8], layout: AxisLayout) -> Double {
        guard layout.byteIndex < bytes.count else { return 0.0 }
        let raw = Int(bytes[layout.byteIndex])
        let rmin = Int(layout.rawMin)
        let rmax = Int(layout.rawMax)
        let range = Double(rmax - rmin)
        guard range > 0 else { return 0.0 }
        var norm = Double(raw - rmin) / range
        norm = max(0.0, min(1.0, norm))
        return norm
    }
}
