import Foundation

public final class VehicleInfoReader {
    public init() {}

    public func readVehicleIdentity(
        deviceId: String,
        transport: GattTransport,
        customName: String? = nil,
        clusterDisplay: ClusterDisplay = .color
    ) async throws -> KnownVehicle {
        let typeBytes = try await transport.readCharacteristic(
            serviceUuid: SabGattUuids.serviceVehicleInfo,
            characteristicUuid: SabGattUuids.charVehicleType
        )
        let displayCapBytes = try await transport.readCharacteristic(
            serviceUuid: SabGattUuids.serviceVehicleInfo,
            characteristicUuid: SabGattUuids.charDisplayCapability
        )
        let switchTypeBytes = try await transport.readCharacteristic(
            serviceUuid: SabGattUuids.serviceVehicleInfo,
            characteristicUuid: SabGattUuids.charSwitchType
        )
        let categoryIdBytes = try await transport.readCharacteristic(
            serviceUuid: SabGattUuids.serviceVehicleInfo,
            characteristicUuid: SabGattUuids.charCategoryId
        )
        let seriesCodeBytes = try await transport.readCharacteristic(
            serviceUuid: SabGattUuids.serviceVehicleInfo,
            characteristicUuid: SabGattUuids.charSeriesCode
        )
        let destIdBytes = try await transport.readCharacteristic(
            serviceUuid: SabGattUuids.serviceVehicleInfo,
            characteristicUuid: SabGattUuids.charDestinationId
        )

        let seriesCode = VehicleInfoParsers.parseSeriesCode(seriesCodeBytes)
        let vehicleInfo = VehicleInformation(
            vehicleType: VehicleInfoParsers.parseSingleByte(typeBytes),
            displayCapability: displayCapBytes,
            switchType: SwitchType.from(code: UInt8(VehicleInfoParsers.parseSingleByte(switchTypeBytes) & 0xFF)),
            categoryId: VehicleInfoParsers.parseSingleByte(categoryIdBytes),
            seriesCode: seriesCode,
            destinationId: DestinationId.from(code: UInt8(VehicleInfoParsers.parseSingleByte(destIdBytes) & 0xFF))
        )

        // Firmware version is optional.
        let fwBytes = try? await transport.readCharacteristic(
            serviceUuid: SabGattUuids.serviceDfu,
            characteristicUuid: SabGattUuids.charDfuFirmwareVersion
        )
        let firmwareVersion = FirmwareVersionParser.parse(fwBytes)

        let displayName = customName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            ? customName!
            : KnownVehicle.defaultVehicleName(seriesCode: seriesCode)

        return KnownVehicle(
            deviceId: deviceId,
            displayName: displayName,
            vehicleInfo: vehicleInfo,
            firmwareVersion: firmwareVersion,
            clusterDisplay: clusterDisplay,
            connectedAt: Date()
        )
    }
}
