import Foundation

/// GATT service and characteristic UUIDs for Honda SAB (Smartphone / Scooter Connectivity) BTUs.
public enum SabGattUuids {
    // Security Service
    public static let serviceSecurity = "592c1017-9c7b-4a35-aba6-f268592fb8fc"
    public static let charSecurityStatus = "a65b7152-589e-4933-a426-8f729bfad439"
    public static let charSecurityControlPoint = "4fa28b27-6938-48f8-980e-7c7c9acc6c1e"
    public static let charSecurityDataSource = "ebb3656f-03a5-44ce-a22c-70cfccf5e247"

    // Assignment Service
    public static let serviceAssignment = "f0746e98-61d6-4570-be7e-7635c65c21cb"
    public static let charAssignmentControl = "4f5fbe6b-474b-4820-833f-95bfbf525d9f"

    // Data Communication Service
    public static let serviceDataComm = "8536e103-6771-4d4b-9702-287cb5e1340f"
    public static let charDataCommControlPoint = "d2e23443-f1ad-4293-a70b-a9fd163f7b00"
    public static let charFunctionNotification = "6c060578-d1d9-460a-b86f-eb97f01b2227"

    // Vehicle Information Service
    public static let serviceVehicleInfo = "4d87b1ea-528b-4798-b002-e2e1442a2e86"
    public static let charVehicleType = "5738696d-45b3-475f-81d8-cc685d56ec18"
    public static let charDisplayCapability = "0ad39e0b-b78d-4252-9917-1aa31a915da7"
    public static let charSwitchType = "ddd14e97-636d-4338-a798-94cf7ce13667"
    public static let charCategoryId = "3f033888-0211-472e-9405-6525d4e4ddc7"
    public static let charSeriesCode = "5074e0e8-006f-41ac-aa0f-de6e4649a830"
    public static let charDestinationId = "55f7910b-8cda-458b-9b54-8a7da8cd79d4"

    // DFU Service
    public static let serviceDfu = "0ea1bd92-5c48-41ad-9b8f-70da1bd08f35"
    public static let charDfuFirmwareVersion = "32c7720d-440a-47a8-a866-a8b6bea9eeb6"
    public static let charDfuControlPoint = "13561ecc-f5ed-4109-95c9-2040122b5810"
    public static let charDfuPacket = "ec2f22ba-a682-42af-b439-68fa72177719"

    // Current Time Service (CTS)
    public static let serviceCts = "00001805-0000-1000-8000-00805f9b34fb"
    public static let charCtsCurrentTime = "00002a2b-0000-1000-8000-00805f9b34fb"
    public static let charCtsLocalTimeInfo = "00002a0f-0000-1000-8000-00805f9b34fb"
    public static let descriptorCccd = "00002902-0000-1000-8000-00805f9b34fb"

    public static let allScanServiceUuids: [String] = [
        serviceDataComm,
        serviceSecurity,
        serviceVehicleInfo,
        serviceAssignment,
        serviceDfu
    ]

    public static let targetMtu: Int = 247
    public static let operationTimeoutSeconds: TimeInterval = 5.0
}
