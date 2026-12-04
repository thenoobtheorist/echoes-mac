import SwiftUI

public struct DialerView: View {
    @ObservedObject var appState: AppState

    private let emerald = Color(red: 0x28 / 255.0, green: 0xC7 / 255.0, blue: 0x6F / 255.0)
    private let obsidian = Color(red: 0x0B / 255.0, green: 0x0C / 255.0, blue: 0x0E / 255.0)

    private let keypadRows: [[String]] = [
        ["1", "2", "3"],
        ["4", "5", "6"],
        ["7", "8", "9"],
        ["+", "0", "⌫"]
    ]

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        VStack(spacing: 14) {
            header
            numberField
            keypad
            if !appState.recentNumbers.isEmpty {
                recentList
            }
            callButton
        }
        .padding(16)
        .frame(width: 292, height: 430)
        .modifier(DialerSurfaceModifier(emerald: emerald, obsidian: obsidian))
    }

    private var header: some View {
        HStack {
            Label("Dial Number", systemImage: "phone.arrow.up.right")
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.9))

            Spacer()

            Button(action: { appState.closeDialer() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: 24, height: 24)
                    .modifier(GlassControlModifier(shape: Circle(), tint: nil))
            }
            .buttonStyle(.plain)
            .help("Close Dialer")
        }
    }

    private var numberField: some View {
        let fieldShape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return HStack(spacing: 8) {
            TextField("+15550148920", text: Binding(
                get: { appState.dialerNumber },
                set: { appState.dialerNumber = AppState.sanitizePhoneNumber($0) }
            ))
            .textFieldStyle(.plain)
            .font(.system(size: 18, weight: .semibold, design: .monospaced))
            .foregroundColor(.white)
            .onSubmit {
                placeCall()
            }

            if !appState.dialerNumber.isEmpty {
                Button(action: { appState.dialerNumber = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .modifier(GlassControlModifier(shape: fieldShape, tint: nil, interactive: false))
    }

    private var keypad: some View {
        let keyShape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return VStack(spacing: 8) {
            ForEach(keypadRows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { key in
                        Button(action: { handleKeyTap(key) }) {
                            Text(key)
                                .font(.system(size: key == "⌫" ? 15 : 17, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .modifier(GlassControlModifier(shape: keyShape, tint: nil))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var recentList: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("RECENT")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.55))
                .tracking(0.8)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(appState.recentNumbers, id: \.self) { number in
                        Button(action: { appState.dialerNumber = number }) {
                            Text(number)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(.white.opacity(0.92))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .modifier(GlassControlModifier(shape: Capsule(), tint: nil))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var callButton: some View {
        let buttonShape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Button(action: placeCall) {
            HStack(spacing: 8) {
                Image(systemName: "phone.fill")
                    .font(.system(size: 14, weight: .bold))
                Text("Call")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .modifier(
                GlassControlModifier(
                    shape: buttonShape,
                    tint: canDial ? emerald.opacity(0.65) : emerald.opacity(0.25),
                    interactive: canDial
                )
            )
        }
        .buttonStyle(.plain)
        .disabled(!canDial)
    }

    private var canDial: Bool {
        !AppState.sanitizePhoneNumber(appState.dialerNumber).isEmpty
    }

    private func handleKeyTap(_ key: String) {
        if key == "⌫" {
            if !appState.dialerNumber.isEmpty {
                appState.dialerNumber.removeLast()
            }
        } else if key == "+" {
            if appState.dialerNumber.isEmpty {
                appState.dialerNumber = "+"
            }
        } else {
            appState.dialerNumber = AppState.sanitizePhoneNumber(appState.dialerNumber + key)
        }
    }

    private func placeCall() {
        let sanitized = AppState.sanitizePhoneNumber(appState.dialerNumber)
        guard !sanitized.isEmpty else { return }
        appState.dial(number: sanitized)
        appState.dialerNumber = ""
    }
}

private struct GlassControlModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let tint: Color?
    var interactive: Bool = true

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            if let tint {
                content.glassEffect(
                    interactive ? .regular.tint(tint).interactive() : .regular.tint(tint),
                    in: shape
                )
            } else {
                content.glassEffect(
                    interactive ? .regular.interactive() : .regular,
                    in: shape
                )
            }
        } else {
            fallbackControl(content)
        }
        #else
        fallbackControl(content)
        #endif
    }

    private func fallbackControl(_ content: Content) -> some View {
        content
            .background {
                if let tint {
                    shape.fill(tint)
                } else {
                    shape.fill(.ultraThinMaterial)
                }
            }
            .overlay(
                shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 0.9)
            )
    }
}

private struct DialerSurfaceModifier: ViewModifier {
    let emerald: Color
    let obsidian: Color

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content
                .glassEffect(.regular.tint(obsidian.opacity(0.25)), in: shape)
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
                            .strokeBorder(emerald.opacity(0.32), lineWidth: 1.1)
                    )
                    .shadow(color: Color.black.opacity(0.45), radius: 18, x: 0, y: 8)
            )
    }
}
