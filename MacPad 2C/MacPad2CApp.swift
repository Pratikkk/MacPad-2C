//  MacPad2CApp.swift
//  MacPad 2C

import SwiftUI

@main
struct MacPad2CApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
