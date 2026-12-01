import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let appState = AppState()
    private var hudController: HUDWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let controller = HUDWindowController(appState: appState)
        hudController = controller
        appState.attachHUDController(controller)
        appState.startServices()
    }

    func applicationWillTerminate(_ notification: Notification) {
        appState.stopServices()
    }
}

@main
struct EchoesApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Echoes", systemImage: menuBarIcon) {
            MenuBarContentView(appState: appDelegate.appState)
        }
    }

    private var menuBarIcon: String {
        switch appDelegate.appState.callStatus {
        case .idle:
            return "phone.connection"
        case .ringing:
            return "phone.badge.waveform"
        case .outgoing:
            return "phone.arrow.up.right.fill"
        case .active:
            return "phone.fill"
        }
    }
}

private struct MenuBarContentView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        Text(appState.serverListening ? "Bonjour: _echoes._tcp (49152)" : "Bonjour: Offline")
        Text("Peers Connected: \(appState.connectedPeers)")
        Text("Bluetooth: \(appState.bluetoothStatus)")

        if let error = appState.serverError {
            Text("Error: \(error)")
        }

        Divider()

        Button("Dial Number...") {
            appState.openDialer()
        }
        .keyboardShortcut("d")

        Button("Simulate Incoming Call") {
            appState.simulateIncomingCall()
        }

        Button("Simulate Notification") {
            appState.simulateNotification()
        }

        if appState.callStatus == .ringing {
            Button("Accept Call") {
                appState.acceptCall()
            }
            Button("Decline Call") {
                appState.declineCall()
            }
        } else if appState.callStatus == .outgoing || appState.callStatus == .active {
            Button("Hang Up") {
                appState.hangupCall()
            }
        }

        if appState.activeNotification != nil {
            Button("Dismiss Notification") {
                appState.dismissNotification()
            }
        }

        Button("Refresh Bluetooth HFP") {
            appState.refreshBluetoothDevices()
        }

        Divider()

        Button("Quit EchoesMac") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
