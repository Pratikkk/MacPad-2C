//  AppDelegate.swift
//  MacPad 2C

import Cocoa
import SwiftUI
import IOKit.hid
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarItem: NSStatusItem!
    private var inspectorWindow: NSWindow?
    private var inspectorViewController: NSHostingController<InspectorView>?
    private let inspectorModel = InspectorModel()

    private let hidMonitor = HIDMonitor()
    private var controllerState = ControllerState()
    private let parser = ControllerParser()
    private let hotkeyDispatcher = HotkeyDispatcher()

    private var statusObserver: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        setupInspector()

        hidMonitor.onReport = { [weak self] bytes in
            self?.handleReport(bytes)
        }
        hidMonitor.onDeviceAdded = { [weak self] in
            DispatchQueue.main.async {
                self?.updateMenu()
            }
        }
        hidMonitor.onDeviceRemoved = { [weak self] in
            DispatchQueue.main.async {
                self?.controllerState.reset()
                self?.updateMenu()
            }
        }

        hidMonitor.start()

        // Poll accessibility permission periodically until granted.
        statusObserver = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in
            if AXIsProcessTrusted() {
                self.statusObserver = nil
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hidMonitor.stop()
    }

    private func setupMenuBar() {
        menuBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = menuBarItem.button {
            button.image = NSImage(systemSymbolName: "gamecontroller", accessibilityDescription: "MacPad 2C")
            button.image?.size = NSSize(width: 18, height: 18)
            button.image?.isTemplate = true
        }
        updateMenu()
    }

    private func updateMenu() {
        let menu = NSMenu()

        // Connection status
        let statusItem = NSMenuItem(title: hidMonitor.isConnected ? "Controller: Connected" : "Controller: Disconnected", action: nil, keyEquivalent: "")
        statusItem.isEnabled = false
        menu.addItem(statusItem)
        menu.addItem(.separator())

        // Hotkey profile
        let profileMenu = NSMenu()
        for profile in HotkeyProfile.allCases {
            let item = NSMenuItem(title: profile.displayName, action: #selector(selectProfile(_:)), keyEquivalent: "")
            item.target = self
            item.state = (hotkeyDispatcher.profile == profile) ? .on : .off
            profileMenu.addItem(item)
        }
        let profileItem = NSMenuItem(title: "Hotkey Profile", action: nil, keyEquivalent: "")
        profileItem.submenu = profileMenu
        menu.addItem(profileItem)

        // Pause hotkey injection
        let pauseItem = NSMenuItem(title: hotkeyDispatcher.isPaused ? "Resume Hotkeys" : "Pause Hotkeys",
                                   action: #selector(togglePause), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        // Accessibility status
        let accItem = NSMenuItem(title: AXIsProcessTrusted() ? "Accessibility: Granted" : "Accessibility: Required",
                                 action: #selector(openAccessibilityPrefs), keyEquivalent: "")
        accItem.target = self
        if !AXIsProcessTrusted() {
            accItem.attributedTitle = NSAttributedString(
                string: "Accessibility: Required",
                attributes: [.foregroundColor: NSColor.systemRed]
            )
        }
        menu.addItem(accItem)
        menu.addItem(.separator())

        // Inspector window
        let inspectorItem = NSMenuItem(title: "Show Input Inspector", action: #selector(toggleInspector), keyEquivalent: "i")
        inspectorItem.target = self
        menu.addItem(inspectorItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit MacPad 2C", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        menuBarItem.menu = menu
    }

    private func setupInspector() {
        let view = InspectorView(model: inspectorModel)
        inspectorViewController = NSHostingController(rootView: view)
        inspectorWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        inspectorWindow?.title = "Live Input Inspector"
        inspectorWindow?.contentViewController = inspectorViewController
        inspectorWindow?.isReleasedWhenClosed = false
        inspectorWindow?.center()
    }

    private func handleReport(_ bytes: [UInt8]) {
        let previous = controllerState
        controllerState = parser.parse(bytes)

        // Diff: only dispatch on real change.
        if controllerState != previous {
            DispatchQueue.main.async {
                self.hotkeyDispatcher.dispatch(previous: previous, current: self.controllerState)
                self.updateMenu()
                self.inspectorModel.update(state: self.controllerState)
            }
        }
    }

    @objc private func selectProfile(_ sender: NSMenuItem) {
        let title = sender.title
        for profile in HotkeyProfile.allCases where profile.displayName == title {
            hotkeyDispatcher.profile = profile
            updateMenu()
            break
        }
    }

    @objc private func togglePause() {
        hotkeyDispatcher.isPaused.toggle()
        updateMenu()
    }

    @objc private func openAccessibilityPrefs() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    @objc private func toggleInspector() {
        if let window = inspectorWindow, window.isVisible {
            window.orderOut(nil)
        } else {
            if inspectorWindow == nil { setupInspector() }
            inspectorWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        updateMenu()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
