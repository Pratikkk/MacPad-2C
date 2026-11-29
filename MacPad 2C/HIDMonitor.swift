//  HIDMonitor.swift
//  MacPad 2C

import Foundation
import IOKit.hid

/// Vendor / Product IDs for the 8BitDo Ultimate 2C Wired Controller (D-Input mode).
enum HIDDeviceIDs {
    static let vendorID: UInt32 = 0x2DC8
    static let productID: UInt32 = 0x301D
}

/// Conservative upper bound for a single HID input report from a gamepad.
private let kMaxInputReportLength: Int = 256

final class HIDMonitor {
    private var manager: IOHIDManager?
    private var device: IOHIDDevice?

    var onReport: (([UInt8]) -> Void)?
    var onDeviceAdded: (() -> Void)?
    var onDeviceRemoved: (() -> Void)?

    var isConnected: Bool { device != nil }

    func start() {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = manager

        let matching: [String: Any] = [
            kIOHIDVendorIDKey as String: HIDDeviceIDs.vendorID,
            kIOHIDProductIDKey as String: HIDDeviceIDs.productID,
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

        let context = Unmanaged.passUnretained(self).toOpaque()

        IOHIDManagerRegisterDeviceMatchingCallback(manager,
            Self.deviceAddedCallback, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager,
            Self.deviceRemovedCallback, context)

        guard let runLoop = CFRunLoopGetMain() else { return }
        IOHIDManagerScheduleWithRunLoop(manager, runLoop, CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))

        let devices = IOHIDManagerCopyDevices(manager) as? [IOHIDDevice] ?? []
        if let first = devices.first {
            attachDevice(first)
        }
    }

    func stop() {
        if let device = device {
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
            self.device = nil
        }
        reportBuffer.removeAll()
        if let manager = manager {
            guard let runLoop = CFRunLoopGetMain() else { return }
            IOHIDManagerUnscheduleFromRunLoop(manager, runLoop, CFRunLoopMode.defaultMode.rawValue)
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            self.manager = nil
        }
    }

    private var reportBuffer: [UInt8] = []

    // MARK: - Attach / detach

    private static let deviceAddedCallback: @convention(c) (UnsafeMutableRawPointer?, IOReturn, UnsafeMutableRawPointer?, IOHIDDevice) -> Void = { context, _, _, device in
        guard let context = context else { return }
        let monitor = Unmanaged<HIDMonitor>.fromOpaque(context).takeUnretainedValue()
        monitor.attachDevice(device)
    }

    private static let deviceRemovedCallback: @convention(c) (UnsafeMutableRawPointer?, IOReturn, UnsafeMutableRawPointer?, IOHIDDevice) -> Void = { context, _, _, device in
        guard let context = context else { return }
        let monitor = Unmanaged<HIDMonitor>.fromOpaque(context).takeUnretainedValue()
        if monitor.device == device {
            monitor.detachDevice()
        }
    }

    private func attachDevice(_ newDevice: IOHIDDevice) {
        if device != nil { return }
        device = newDevice
        IOHIDDeviceOpen(newDevice, IOOptionBits(kIOHIDOptionsTypeNone))

        reportBuffer = [UInt8](repeating: 0, count: kMaxInputReportLength)

        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(newDevice, &reportBuffer, reportBuffer.count,
            Self.reportCallback, context)

        DispatchQueue.main.async { [weak self] in
            self?.onDeviceAdded?()
        }
    }

    private func detachDevice() {
        device = nil
        reportBuffer.removeAll()
        DispatchQueue.main.async { [weak self] in
            self?.onDeviceRemoved?()
        }
    }

    // MARK: - Report callback

    private static let reportCallback: @convention(c) (UnsafeMutableRawPointer?, IOReturn, UnsafeMutableRawPointer?, IOHIDReportType, UInt32, UnsafeMutablePointer<UInt8>, CFIndex) -> Void = { context, _, _, _, _, report, reportLength in
        guard let context = context else { return }
        let monitor = Unmanaged<HIDMonitor>.fromOpaque(context).takeUnretainedValue()
        let bytes = Array(UnsafeBufferPointer(start: report, count: Int(reportLength)))
        monitor.onReport?(bytes)
    }
}
