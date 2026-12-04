import SwiftUI

public struct CallHUDView: View {
    @ObservedObject var appState: AppState

    private let crimson = Color(red: 0xD9 / 255.0, green: 0x26 / 255.0, blue: 0x38 / 255.0)
    private let emerald = Color(red: 0x28 / 255.0, green: 0xC7 / 255.0, blue: 0x6F / 255.0)
    private let gold = Color(red: 0xE8 / 255.0, green: 0xA8 / 255.0, blue: 0x38 / 255.0)
    private let obsidian = Color(red: 0x0B / 255.0, green: 0x0C / 255.0, blue: 0x0E / 255.0)

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        hudContent
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(width: 340, height: 76)
            .modifier(
                HUDSurfaceModifier(
                    status: appState.callStatus,
                    crimson: crimson,
                    emerald: emerald,
                    gold: gold,
                    obsidian: obsidian
                )
            )
    }

    private var hudContent: some View {
        HStack(spacing: 12) {
            statusIcon

            VStack(alignment: .leading, spacing: 2) {
                Text(displayTitle)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Text(subtitleText)
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.75))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            controls
        }
    }

    private var statusIcon: some View {
        ZStack {
            Circle()
                .fill(accentColor.opacity(0.22))
                .frame(width: 40, height: 40)

            Image(systemName: statusSymbolName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch appState.callStatus {
        case .ringing:
            HStack(spacing: 8) {
                Button(action: { appState.declineCall() }) {
                    Image(systemName: "phone.down.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(crimson, in: Circle())
                }
                .buttonStyle(.plain)
                .help("Decline Call")

                Button(action: { appState.acceptCall() }) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(emerald, in: Circle())
                }
                .buttonStyle(.plain)
                .help("Accept Call")
            }

        case .outgoing, .active:
            Button(action: { appState.hangupCall() }) {
                Image(systemName: "phone.down.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 36)
                    .background(crimson, in: Capsule())
            }
            .buttonStyle(.plain)
            .help("Hang Up")

        case .idle:
            EmptyView()
        }
    }

    private var displayTitle: String {
        if !appState.callerName.isEmpty {
            return appState.callerName
        }
        if !appState.callerNumber.isEmpty {
            return appState.callerNumber
        }
        return appState.callStatus == .outgoing ? "Outbound Call" : "Incoming Call"
    }

    private var subtitleText: String {
        switch appState.callStatus {
        case .ringing:
            return appState.callerNumber.isEmpty ? "Ringing..." : appState.callerNumber
        case .outgoing:
            return "Calling..."
        case .active:
            return "Active • \(appState.callDurationText)"
        case .idle:
            return "Idle"
        }
    }

    private var statusSymbolName: String {
        switch appState.callStatus {
        case .active:
            return "waveform"
        case .outgoing:
            return "phone.arrow.up.right.fill"
        case .ringing, .idle:
            return "phone.arrow.down.left.fill"
        }
    }

    private var accentColor: Color {
        switch appState.callStatus {
        case .active:
            return emerald
        case .outgoing:
            return gold
        case .ringing, .idle:
            return crimson
        }
    }
}

private struct HUDSurfaceModifier: ViewModifier {
    let status: CallStatus
    let crimson: Color
    let emerald: Color
    let gold: Color
    let obsidian: Color

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let tint: Color = switch status {
            case .active:
                emerald.opacity(0.25)
            case .outgoing:
                gold.opacity(0.22)
            case .ringing, .idle:
                crimson.opacity(0.28)
            }
            content
                .glassEffect(.regular.tint(tint), in: .capsule)
        } else {
            fallbackSurface(content)
        }
        #else
        fallbackSurface(content)
        #endif
    }

    private func fallbackSurface(_ content: Content) -> some View {
        let accent: Color = switch status {
        case .active:
            emerald
        case .outgoing:
            gold
        case .ringing, .idle:
            crimson
        }
        return content
            .background(
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule(style: .continuous).fill(obsidian.opacity(0.42)))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(accent.opacity(0.55), lineWidth: 1.2)
                    )
                    .shadow(color: accent.opacity(0.22), radius: 14, x: 0, y: 6)
            )
    }
}
