import Foundation
import IOBluetooth

public struct BluetoothDeviceInfo: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let isConnected: Bool
    public let supportsHFP: Bool
}

public enum BluetoothBridgeError: LocalizedError {
    case noHFPDeviceFound
    case connectionFailed(IOReturn)

    public var errorDescription: String? {
        switch self {
        case .noHFPDeviceFound:
            return "No paired Bluetooth device with Hands-Free Profile (0x111E) was found."
        case .connectionFailed(let code):
            return "Failed to open Bluetooth HFP connection (IOReturn: \(code))."
        }
    }
}

public final class BluetoothAudioBridge: @unchecked Sendable {
    public static let hfpServiceUUID16: UInt16 = 0x111E

    public init() {}

    public func pairedHFPDevices() -> [BluetoothDeviceInfo] {
        guard let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            return []
        }

        return devices.compactMap { device in
            let address = device.addressString ?? UUID().uuidString
            let name = device.name ?? address
            let supportsHFP = deviceSupportsHFP(device)
            guard supportsHFP else { return nil }
            return BluetoothDeviceInfo(
                id: address,
                name: name,
                isConnected: device.isConnected(),
                supportsHFP: true
            )
        }
    }

    public func activeHFPDeviceName() -> String? {
        pairedHFPDevices().first(where: { $0.isConnected })?.name
    }

    @discardableResult
    public func connectHFPDevice(address: String? = nil) -> Result<BluetoothDeviceInfo, Error> {
        guard let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            return .failure(BluetoothBridgeError.noHFPDeviceFound)
        }

        let hfpDevices = devices.filter { deviceSupportsHFP($0) }
        let target: IOBluetoothDevice?
        if let address {
            target = hfpDevices.first(where: { $0.addressString == address })
        } else {
            target = hfpDevices.first(where: { $0.isConnected() }) ?? hfpDevices.first
        }

        guard let device = target else {
            return .failure(BluetoothBridgeError.noHFPDeviceFound)
        }

        if !device.isConnected() {
            let status = device.openConnection()
            guard status == kIOReturnSuccess else {
                return .failure(BluetoothBridgeError.connectionFailed(status))
            }
        }

        let info = BluetoothDeviceInfo(
            id: device.addressString ?? UUID().uuidString,
            name: device.name ?? "Bluetooth HFP Device",
            isConnected: device.isConnected(),
            supportsHFP: true
        )
        return .success(info)
    }

    private func deviceSupportsHFP(_ device: IOBluetoothDevice) -> Bool {
        guard let hfpUUID = IOBluetoothSDPUUID(uuid16: Self.hfpServiceUUID16) else {
            return false
        }
        if let serviceRecord = device.getServiceRecord(for: hfpUUID) {
            return serviceRecord.hasService(from: [hfpUUID])
        }
        if let services = device.services as? [IOBluetoothSDPServiceRecord] {
            return services.contains { $0.hasService(from: [hfpUUID]) }
        }
        return false
    }
}
