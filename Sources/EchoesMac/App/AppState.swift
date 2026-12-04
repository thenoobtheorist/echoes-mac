import Combine
import Foundation

@MainActor
public final class AppState: ObservableObject {
    @Published public var callStatus: CallStatus = .idle
    @Published public var currentCallId: String?
    @Published public var callerName: String = ""
    @Published public var callerNumber: String = ""
    @Published public var callDurationText: String = "00:00"
    @Published public var dialerNumber: String = ""
    @Published public var recentNumbers: [String] = []
    @Published public var activeNotification: MirroredNotification?
    @Published public var serverListening: Bool = false
    @Published public var connectedPeers: Int = 0
    @Published public var serverError: String?
    @Published public var bluetoothStatus: String = "Checking HFP..."
    @Published public var hfpDevices: [BluetoothDeviceInfo] = []

    private static let recentNumbersKey = "echoes.recentNumbers"
    private static let maxRecentNumbers = 5

    private let server: BonjourCallServer
    private let bluetoothBridge: BluetoothAudioBridge
    private let notificationManager: NotificationManager
    private var hudController: HUDWindowController?
    private var durationTimer: Timer?
    private var notificationDismissTimer: Timer?
    private var callStartDate: Date?

    public init(
        server: BonjourCallServer = BonjourCallServer(),
        bluetoothBridge: BluetoothAudioBridge = BluetoothAudioBridge(),
        notificationManager: NotificationManager = NotificationManager()
    ) {
        self.server = server
        self.bluetoothBridge = bluetoothBridge
        self.notificationManager = notificationManager
        self.recentNumbers = UserDefaults.standard.stringArray(forKey: Self.recentNumbersKey) ?? []
        configureServerCallbacks()
    }

    public func attachHUDController(_ controller: HUDWindowController) {
        self.hudController = controller
    }

    public func startServices() {
        notificationManager.configure { [weak self] key in
            Task { @MainActor [weak self] in
                self?.dismissNotification(notificationKey: key, sendToPeer: true)
            }
        }
        notificationManager.requestAuthorization()
        server.start(port: BonjourCallServer.defaultPort)
        refreshBluetoothDevices()
    }

    public func stopServices() {
        durationTimer?.invalidate()
        durationTimer = nil
        notificationDismissTimer?.invalidate()
        notificationDismissTimer = nil
        server.stop()
    }

    public func refreshBluetoothDevices() {
        let devices = bluetoothBridge.pairedHFPDevices()
        hfpDevices = devices
        if let active = devices.first(where: { $0.isConnected }) {
            bluetoothStatus = "Connected: \(active.name)"
        } else if let first = devices.first {
            bluetoothStatus = "Paired (Idle): \(first.name)"
        } else {
            bluetoothStatus = "No HFP (0x111E) device"
        }
    }

    public func simulateIncomingCall() {
        let packet = CallPacket(
            type: .incomingCall,
            callId: UUID().uuidString,
            callerName: "Alex Rivera",
            callerNumber: "+1 (555) 014-8920"
        )
        handleIncomingPacket(packet)
    }

    public func simulateNotification() {
        let packet = CallPacket(
            type: .notificationPosted,
            notificationKey: "sim-\(UUID().uuidString)",
            appName: "Messages",
            title: "Jordan Lee",
            body: "Hey, are we still on for the architecture review at 3:00 PM? Let me know if you need the slides."
        )
        handleIncomingPacket(packet)
    }

    public func openDialer() {
        hudController?.showDialer()
    }

    public func closeDialer() {
        hudController?.hideDialer()
    }

    public func dial(number: String, name: String? = nil) {
        let sanitized = Self.sanitizePhoneNumber(number)
        guard !sanitized.isEmpty else { return }

        let callId = UUID().uuidString
        let packet = CallPacket(
            type: .dialCall,
            callId: callId,
            callerName: name,
            callerNumber: sanitized
        )
        server.broadcast(packet)

        currentCallId = callId
        callerName = (name?.isEmpty == false) ? name! : sanitized
        callerNumber = sanitized
        callDurationText = "00:00"
        callStatus = .outgoing

        saveRecentNumber(sanitized)
        hudController?.hideDialer()
        hudController?.showCallHUD()
    }

    public func acceptCall() {
        guard callStatus == .ringing else { return }
        let packet = CallPacket(type: .acceptCall, callId: currentCallId)
        server.broadcast(packet)
        transitionToActive()
    }

    public func declineCall() {
        guard callStatus == .ringing else { return }
        let packet = CallPacket(type: .declineCall, callId: currentCallId, reason: "declined_on_mac")
        server.broadcast(packet)
        resetToIdle()
    }

    public func hangupCall() {
        guard callStatus == .active || callStatus == .ringing || callStatus == .outgoing else { return }
        let packet = CallPacket(type: .hangupCall, callId: currentCallId, reason: "hangup_on_mac")
        server.broadcast(packet)
        resetToIdle()
    }

    public func dismissNotification(notificationKey: String? = nil, sendToPeer: Bool = true) {
        notificationDismissTimer?.invalidate()
        notificationDismissTimer = nil

        let targetKey = notificationKey ?? activeNotification?.notificationKey
        if let key = targetKey {
            notificationManager.remove(notificationKey: key)
            if sendToPeer {
                let packet = CallPacket(
                    type: .dismissNotification,
                    notificationKey: key
                )
                server.broadcast(packet)
            }
        }

        if notificationKey == nil || activeNotification?.notificationKey == notificationKey {
            activeNotification = nil
            hudController?.hideNotification()
        }
    }

    public func handleIncomingPacket(_ packet: CallPacket) {
        switch packet.type {
        case .incomingCall:
            currentCallId = packet.callId ?? UUID().uuidString
            callerName = (packet.callerName?.isEmpty == false) ? packet.callerName! : "Unknown Caller"
            callerNumber = packet.callerNumber ?? ""
            callDurationText = "00:00"
            callStatus = .ringing
            hudController?.showCallHUD()

        case .callDialing:
            currentCallId = packet.callId ?? currentCallId ?? UUID().uuidString
            if let num = packet.callerNumber, !num.isEmpty {
                callerNumber = num
            }
            if let name = packet.callerName, !name.isEmpty {
                callerName = name
            } else if callerName.isEmpty {
                callerName = callerNumber.isEmpty ? "Calling..." : callerNumber
            }
            callStatus = .outgoing
            hudController?.showCallHUD()

        case .callAnswered:
            if callStatus != .active {
                transitionToActive()
            }

        case .callEnded:
            resetToIdle()

        case .notificationPosted:
            let key = (packet.notificationKey?.isEmpty == false) ? packet.notificationKey! : UUID().uuidString
            let appName = (packet.appName?.isEmpty == false) ? packet.appName! : "Phone"
            let title = (packet.title?.isEmpty == false) ? packet.title! : appName
            let body = packet.body ?? ""
            presentNotification(
                MirroredNotification(
                    notificationKey: key,
                    appName: appName,
                    title: title,
                    body: body
                )
            )

        case .dismissNotification:
            if let key = packet.notificationKey {
                dismissNotification(notificationKey: key, sendToPeer: false)
            } else {
                dismissNotification(sendToPeer: false)
            }

        case .acceptCall, .declineCall, .hangupCall, .dialCall, .ping, .pong:
            break
        }
    }

    public static func sanitizePhoneNumber(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var result = ""
        for (index, char) in trimmed.enumerated() {
            if char == "+" && index == 0 {
                result.append(char)
            } else if char.isNumber {
                result.append(char)
            }
        }
        return result
    }

    private func saveRecentNumber(_ number: String) {
        var updated = recentNumbers.filter { $0 != number }
        updated.insert(number, at: 0)
        if updated.count > Self.maxRecentNumbers {
            updated = Array(updated.prefix(Self.maxRecentNumbers))
        }
        recentNumbers = updated
        UserDefaults.standard.set(updated, forKey: Self.recentNumbersKey)
    }

    private func presentNotification(_ notification: MirroredNotification) {
        notificationDismissTimer?.invalidate()
        activeNotification = notification

        if notificationManager.isAvailable {
            notificationManager.post(notification)
        } else {
            hudController?.showNotification()
            notificationDismissTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: false) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.dismissNotification(sendToPeer: false)
                }
            }
        }
    }

    private func transitionToActive() {
        callStatus = .active
        callStartDate = Date()
        callDurationText = "00:00"
        startDurationTimer()
        hudController?.showCallHUD()

        switch bluetoothBridge.connectHFPDevice() {
        case .success(let device):
            bluetoothStatus = "HFP Active: \(device.name)"
        case .failure:
            refreshBluetoothDevices()
        }
    }

    private func resetToIdle() {
        durationTimer?.invalidate()
        durationTimer = nil
        callStartDate = nil
        callDurationText = "00:00"
        callStatus = .idle
        currentCallId = nil
        callerName = ""
        callerNumber = ""
        hudController?.hideCallHUD()
    }

    private func startDurationTimer() {
        durationTimer?.invalidate()
        durationTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let start = self.callStartDate else { return }
                let elapsed = max(0, Int(Date().timeIntervalSince(start)))
                let minutes = elapsed / 60
                let seconds = elapsed % 60
                self.callDurationText = String(format: "%02d:%02d", minutes, seconds)
            }
        }
    }

    private func configureServerCallbacks() {
        server.onPacketReceived = { [weak self] packet, _ in
            Task { @MainActor [weak self] in
                self?.handleIncomingPacket(packet)
            }
        }

        server.onStateChanged = { [weak self] isListening, peerCount, error in
            Task { @MainActor [weak self] in
                self?.serverListening = isListening
                self?.connectedPeers = peerCount
                self?.serverError = error
            }
        }
    }
}
