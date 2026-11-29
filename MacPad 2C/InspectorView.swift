//  InspectorView.swift
//  MacPad 2C

import SwiftUI
import Combine

/// Observable model that drives the Live Input Inspector refresh cycle.
final class InspectorModel: ObservableObject {
    weak var hidMonitor: HIDMonitor?
    var controllerState: ControllerState = ControllerState()

    @Published private(set) var tick: Int = 0

    func update(state: ControllerState) {
        controllerState = state
        tick += 1
    }

    func refresh() {
        tick += 1
    }
}

struct InspectorView: View {
    @ObservedObject var model: InspectorModel

    var body: some View {
        let controllerState = model.controllerState
        let connected = model.hidMonitor?.isConnected ?? false
        let _ = model.tick

        return VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("MacPad 2C — Live Input Inspector")
                        .font(.headline)
                    Spacer()
                    statusBadge(connected: connected)
                }

                Divider()

                HStack(spacing: 16) {
                    connectionRow(connected: connected)
                    Spacer()
                    accessibilityRow
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Raw HID Report").font(.caption).foregroundStyle(.secondary)
                    ScrollView(.horizontal) {
                        Text(rawHex(bytes: controllerState.rawBytes))
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 60)
                    .padding(6)
                    .background(Color(.controlBackgroundColor))
                    .cornerRadius(6)
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Analog Sticks").font(.caption).foregroundStyle(.secondary)
                    stickRow(label: "LX", value: controllerState.leftStickX)
                    stickRow(label: "LY", value: controllerState.leftStickY)
                    stickRow(label: "RX", value: controllerState.rightStickX)
                    stickRow(label: "RY", value: controllerState.rightStickY)
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Triggers").font(.caption).foregroundStyle(.secondary)
                    triggerRow(label: "LT", value: controllerState.leftTrigger)
                    triggerRow(label: "RT", value: controllerState.rightTrigger)
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("D-pad").font(.caption).foregroundStyle(.secondary)
                    Text(controllerState.dpad.displayName)
                        .font(.system(.body, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text("Buttons").font(.caption).foregroundStyle(.secondary)
                    buttonGrid(state: controllerState)
                }

                Spacer(minLength: 8)
            }
            .padding(16)
            .frame(minWidth: 500, minHeight: 400)
    }

    private func statusBadge(connected: Bool) -> some View {
        Text(connected ? "Connected" : "Disconnected")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(connected ? Color.green.opacity(0.2) : Color.red.opacity(0.2))
            .foregroundColor(connected ? .green : .red)
            .cornerRadius(4)
    }

    private func connectionRow(connected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Controller").font(.caption2).foregroundStyle(.secondary)
            Text(connected ? "8BitDo Ultimate 2C (Attached)" : "Not attached")
                .font(.system(.caption, design: .monospaced))
        }
    }

    private var accessibilityRow: some View {
        let granted = AXIsProcessTrusted()
        return VStack(alignment: .trailing, spacing: 2) {
            Text("Accessibility").font(.caption2).foregroundStyle(.secondary)
            Text(granted ? "Granted" : "Required")
                .font(.system(.caption, design: .monospaced))
                .foregroundColor(granted ? .green : .red)
        }
    }

    private func stickRow(label: String, value: Double) -> some View {
        HStack(spacing: 10) {
            Text(label).frame(width: 24, alignment: .leading)
            Text(String(format: "%+.3f", value))
                .font(.system(.body, design: .monospaced))
                .frame(width: 48, alignment: .trailing)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(Color.gray.opacity(0.2))
                    let half = geo.size.width / 2
                    if value >= 0 {
                        RoundedRectangle(cornerRadius: 2).fill(Color.blue)
                            .frame(width: max(0, min(geo.size.width - half, CGFloat(value) * half)))
                            .offset(x: half)
                    } else {
                        RoundedRectangle(cornerRadius: 2).fill(Color.blue)
                            .frame(width: max(0, min(geo.size.width - half, CGFloat(-value) * half)))
                    }
                }
            }
            .frame(height: 10)
        }
    }

    private func triggerRow(label: String, value: Double) -> some View {
        HStack(spacing: 10) {
            Text(label).frame(width: 24, alignment: .leading)
            Text(String(format: "%.3f", value))
                .font(.system(.body, design: .monospaced))
                .frame(width: 48, alignment: .trailing)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(Color.gray.opacity(0.2))
                    RoundedRectangle(cornerRadius: 2).fill(Color.orange)
                        .frame(width: max(0, min(geo.size.width, CGFloat(value) * geo.size.width)))
                }
            }
            .frame(height: 10)
        }
    }

    private func buttonGrid(state: ControllerState) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 8) {
            ForEach(ControllerButton.allCases, id: \.self) { button in
                Text(button.displayName)
                    .font(.caption2.weight(.medium))
                    .frame(minWidth: 44, minHeight: 30)
                    .background(state.isPressed(button) ? Color.blue : Color(.controlBackgroundColor))
                    .foregroundColor(state.isPressed(button) ? .white : .primary)
                    .cornerRadius(6)
            }
        }
    }

    private func rawHex(bytes: [UInt8]) -> String {
        guard !bytes.isEmpty else { return "—" }
        return bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}
