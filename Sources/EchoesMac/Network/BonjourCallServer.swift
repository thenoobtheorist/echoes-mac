import Foundation
import Network

public final class BonjourCallServer: @unchecked Sendable {
    public static let serviceType = "_echoes._tcp"
    public static let defaultPort: UInt16 = 49152

    private let queue = DispatchQueue(label: "com.echoes.mac.bonjour-server", qos: .userInitiated)
    private var listener: NWListener?
    private var connections: [UUID: NWConnection] = [:]
    private var receiveBuffers: [UUID: Data] = [:]

    public var onPacketReceived: (@Sendable (CallPacket, UUID) -> Void)?
    public var onStateChanged: (@Sendable (Bool, Int, String?) -> Void)?

    public init() {}

    public func start(port: UInt16 = BonjourCallServer.defaultPort) {
        queue.async { [weak self] in
            self?.startOnQueue(port: port)
        }
    }

    public func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            self.listener?.cancel()
            self.listener = nil
            for (_, connection) in self.connections {
                connection.cancel()
            }
            self.connections.removeAll()
            self.receiveBuffers.removeAll()
            self.notifyState(isListening: false, error: nil)
        }
    }

    public func broadcast(_ packet: CallPacket) {
        queue.async { [weak self] in
            guard let self else { return }
            guard let payload = try? packet.encodedLine() else { return }
            for (_, connection) in self.connections {
                connection.send(content: payload, completion: .contentProcessed { _ in })
            }
        }
    }

    public func send(_ packet: CallPacket, to peerID: UUID) {
        queue.async { [weak self] in
            guard let self, let connection = self.connections[peerID] else { return }
            guard let payload = try? packet.encodedLine() else { return }
            connection.send(content: payload, completion: .contentProcessed { _ in })
        }
    }

    private func startOnQueue(port: UInt16) {
        if listener != nil { return }

        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let nwPort = NWEndpoint.Port(rawValue: port) ?? NWEndpoint.Port(integerLiteral: Self.defaultPort)
            let newListener = try NWListener(using: params, on: nwPort)
            let serviceName = Host.current().localizedName ?? "EchoesMac"
            newListener.service = NWListener.Service(name: serviceName, type: Self.serviceType)

            newListener.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    self.notifyState(isListening: true, error: nil)
                case .failed(let error):
                    self.notifyState(isListening: false, error: error.localizedDescription)
                case .cancelled:
                    self.notifyState(isListening: false, error: nil)
                default:
                    break
                }
            }

            newListener.newConnectionHandler = { [weak self] connection in
                self?.accept(connection)
            }

            listener = newListener
            newListener.start(queue: queue)
        } catch {
            notifyState(isListening: false, error: error.localizedDescription)
        }
    }

    private func accept(_ connection: NWConnection) {
        let peerID = UUID()
        connections[peerID] = connection
        receiveBuffers[peerID] = Data()

        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.notifyState(isListening: self.listener != nil, error: nil)
                self.receiveLoop(for: peerID, connection: connection)
            case .failed, .cancelled:
                self.removeConnection(peerID)
            default:
                break
            }
        }

        connection.start(queue: queue)
    }

    private func removeConnection(_ peerID: UUID) {
        connections.removeValue(forKey: peerID)
        receiveBuffers.removeValue(forKey: peerID)
        notifyState(isListening: listener != nil, error: nil)
    }

    private func receiveLoop(for peerID: UUID, connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                self.appendAndProcess(data, for: peerID)
            }
            if isComplete || error != nil {
                connection.cancel()
                self.removeConnection(peerID)
                return
            }
            self.receiveLoop(for: peerID, connection: connection)
        }
    }

    private func appendAndProcess(_ chunk: Data, for peerID: UUID) {
        var buffer = receiveBuffers[peerID] ?? Data()
        buffer.append(chunk)

        while let newlineIndex = buffer.firstIndex(of: 0x0A) {
            let lineData = buffer.subdata(in: buffer.startIndex..<newlineIndex)
            buffer.removeSubrange(buffer.startIndex...newlineIndex)

            let trimmed = lineData.trimmingCarriageReturn()
            guard !trimmed.isEmpty else { continue }

            if let packet = try? CallPacket.decodeLine(trimmed) {
                if packet.type == .ping {
                    send(CallPacket(type: .pong, callId: packet.callId), to: peerID)
                }
                onPacketReceived?(packet, peerID)
            }
        }

        receiveBuffers[peerID] = buffer
    }

    private func notifyState(isListening: Bool, error: String?) {
        let count = connections.count
        onStateChanged?(isListening, count, error)
    }
}

private extension Data {
    func trimmingCarriageReturn() -> Data {
        if last == 0x0D {
            return dropLast()
        }
        return self
    }
}
