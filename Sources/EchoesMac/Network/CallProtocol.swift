import Foundation

public enum CallEventType: String, Codable, Sendable, CaseIterable {
    case incomingCall = "incoming_call"
    case callAnswered = "call_answered"
    case callEnded = "call_ended"
    case acceptCall = "accept_call"
    case declineCall = "decline_call"
    case hangupCall = "hangup_call"
    case dialCall = "dial_call"
    case callDialing = "call_dialing"
    case notificationPosted = "notification_posted"
    case dismissNotification = "dismiss_notification"
    case ping = "ping"
    case pong = "pong"
}

public typealias CallPacketType = CallEventType

public enum CallStatus: String, Sendable, Equatable {
    case idle
    case ringing
    case outgoing
    case active
}

public struct MirroredNotification: Identifiable, Sendable, Equatable {
    public let id: String
    public let notificationKey: String
    public let appName: String
    public let title: String
    public let body: String
    public let receivedAt: Date

    public init(
        notificationKey: String,
        appName: String,
        title: String,
        body: String,
        receivedAt: Date = Date()
    ) {
        self.id = notificationKey
        self.notificationKey = notificationKey
        self.appName = appName
        self.title = title
        self.body = body
        self.receivedAt = receivedAt
    }
}

public struct CallPacket: Codable, Sendable, Equatable {
    public let type: CallEventType
    public let callId: String?
    public let callerName: String?
    public let callerNumber: String?
    public let notificationKey: String?
    public let appName: String?
    public let title: String?
    public let body: String?
    public let timestamp: TimeInterval?
    public let reason: String?

    enum CodingKeys: String, CodingKey {
        case type
        case callId = "call_id"
        case callerName = "caller_name"
        case callerNumber = "caller_number"
        case notificationKey = "notification_key"
        case appName = "app_name"
        case title
        case body
        case timestamp
        case reason
    }

    public init(
        type: CallEventType,
        callId: String? = nil,
        callerName: String? = nil,
        callerNumber: String? = nil,
        notificationKey: String? = nil,
        appName: String? = nil,
        title: String? = nil,
        body: String? = nil,
        timestamp: TimeInterval? = Date().timeIntervalSince1970,
        reason: String? = nil
    ) {
        self.type = type
        self.callId = callId
        self.callerName = callerName
        self.callerNumber = callerNumber
        self.notificationKey = notificationKey
        self.appName = appName
        self.title = title
        self.body = body
        self.timestamp = timestamp
        self.reason = reason
    }

    public func encodedLine() throws -> Data {
        let encoder = JSONEncoder()
        var data = try encoder.encode(self)
        data.append(0x0A) // '\n'
        return data
    }

    public static func decodeLine(_ data: Data) throws -> CallPacket {
        let decoder = JSONDecoder()
        return try decoder.decode(CallPacket.self, from: data)
    }
}
