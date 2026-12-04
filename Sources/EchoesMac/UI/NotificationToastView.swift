import SwiftUI

public struct NotificationToastView: View {
    @ObservedObject var appState: AppState

    private let obsidian = Color(red: 0x0B / 255.0, green: 0x0C / 255.0, blue: 0x0E / 255.0)

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        Group {
            if let notification = appState.activeNotification {
                toastContent(notification)
            } else {
                EmptyView()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 340, height: 92, alignment: .leading)
        .modifier(NotificationSurfaceModifier(obsidian: obsidian))
    }

    private func toastContent(_ notification: MirroredNotification) -> some View {
        HStack(alignment: .top, spacing: 11) {
            appBadge

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(notification.appName.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.65))
                        .tracking(0.6)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Button(action: { appState.dismissNotification() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white.opacity(0.75))
                            .frame(width: 20, height: 20)
                            .background(Color.white.opacity(0.14), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Dismiss Notification")
                }

                Text(notification.title)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)

                if !notification.body.isEmpty {
                    Text(notification.body)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.white.opacity(0.82))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var appBadge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.14))
                .frame(width: 34, height: 34)

            Image(systemName: "bell.badge.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
        }
        .padding(.top, 2)
    }
}

private struct NotificationSurfaceModifier: ViewModifier {
    let obsidian: Color

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content
                .glassEffect(.regular.tint(obsidian.opacity(0.35)), in: shape)
        } else {
            fallbackSurface(content, shape: shape)
        }
        #else
        fallbackSurface(content, shape: shape)
        #endif
    }

    private func fallbackSurface(_ content: Content, shape: RoundedRectangle) -> some View {
        content
            .background(
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(shape.fill(obsidian.opacity(0.42)))
                    .overlay(
                        shape
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.35), radius: 14, x: 0, y: 6)
            )
    }
}
