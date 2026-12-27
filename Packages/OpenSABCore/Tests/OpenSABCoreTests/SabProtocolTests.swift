import Foundation
import Testing
@testable import OpenSABCore

@Suite("SAB Protocol & Crypto")
struct SabProtocolTests {
    @Test func crc16ArcKnownVectors() {
        #expect(Crc16Arc.calculate(Data("123456789".utf8)) == 0xBB3D)
        #expect(Crc16Arc.calculateLe(Data([0x03])) == Data([0x40, 0x01]))
    }

    @Test func rsa1024AndAes128RoundTrip() throws {
        let keyPair = try SabCrypto.generateRsaKeyPair(keySize: 1024)
        let modulus = try SabCrypto.extractModulus(from: keyPair.publicKey)
        #expect(modulus.count == 128)

        let aesKey = Data((0..<16).map { UInt8($0 + 1) })
        var block = Data(repeating: 0x00, count: 128)
        block[1] = 0x02
        block.replaceSubrange(110..<126, with: aesKey)
        block.replaceSubrange(126..<128, with: Crc16Arc.calculateLe(aesKey))

        let encrypted = try SabCrypto.rsaEncrypt(publicKey: keyPair.publicKey, plaintext: block)
        let decrypted = try SabCrypto.rsaDecrypt(privateKey: keyPair.privateKey, ciphertext: encrypted)
        #expect(decrypted.subdata(in: 110..<126) == aesKey)
        #expect(decrypted.subdata(in: 126..<128) == Crc16Arc.calculateLe(aesKey))

        let plaintext = Data([0x01, 0x2A, 0x00, 0x00, 0x00])
        let aesEncrypted = try SabCrypto.aesEncryptPkcs7(key: aesKey, plaintext: plaintext)
        let aesDecrypted = try SabCrypto.aesDecryptLenient(key: aesKey, ciphertext: aesEncrypted)
        #expect(aesDecrypted == plaintext)
    }

    @Test func assignmentBuilderAndResultParser() throws {
        let seq = AssignmentBuilder.buildStandardSequence(colorRegistrationNeeded: true)
        #expect(seq.count == 27)
        #expect(seq.first?.encode() == Data([0x01, 0x00, 0x01, 5, 0x01, 0x07, 0x80, 0x00]))
        #expect(seq[2].encode() == Data([0x01, 0x00, 0x03, 1, 0x02]))
        #expect(AssignmentRecord.endAssignment.encode() == Data([0x03]))

        let parsed = try AssignmentResultParser.parse(Data([0x01, 0x00, 0x05, 0x01]))
        #expect(parsed.requestId == 5)
        #expect(parsed.status.isAccepted)
    }

    @Test func frameEncoderAllFramesAndUtf8Truncation() throws {
        let truncated = ProjectionBuffer.truncateUtf8("àèìòù€€€€€€€€€€", maxBytes: 10)
        #expect(truncated.count <= 10)
        #expect(String(data: truncated, encoding: .utf8) != nil)

        let live = ProjectionFrame.liveScreen(ProjectionFrame.LiveScreen(
            requestId: 7,
            headerBgColorId: .blueDark,
            headerText: "OpenSAB",
            headerTextColorId: .pureWhite,
            bodyBgColorId: .pureBlack,
            contentBgColorId: .pureBlack,
            contentIconId: .daTurnRight,
            contentIconTintColorId: .pureWhite,
            contentTextLine1: "250 m",
            contentTextColorIdLine1: .pureWhite,
            contentTextLine2: "Via Roma",
            contentTextColorIdLine2: .greyLight
        ))
        let encodedLive = try live.encode()
        #expect(encodedLive[0] == CommandId.mysteryBox.rawValue)
        #expect(encodedLive[1] == 7)

        let menu = ProjectionFrame.menuScreen(ProjectionFrame.MenuScreen(
            requestId: 8,
            headerBgColorId: .blueDark,
            headerText: "Menu",
            headerTextColorId: .pureWhite,
            bodyBgColorId: .pureBlack,
            upActionIconId: .menuArrowUp,
            upActionIconTintColorId: .greyLight,
            contentIconId: .navigation,
            contentIconTintColorId: .pureWhite,
            contentTextLine1: "Nav",
            contentTextColorIdLine1: .pureWhite
        ))
        #expect(try menu.encode()[0] == CommandId.mysteryBox.rawValue)

        let popup = ProjectionFrame.popUp(ProjectionFrame.PopUp(
            requestId: 9,
            bgColorId: .negative,
            iconId: .cancel,
            iconTintColorId: .pureWhite,
            text: "SOS",
            textColorId: .pureWhite,
            leftActionIconId: .popupCancel,
            leftActionIconTintColorId: .pureWhite,
            leftActionContentIconId: .icNone,
            leftActionContentIconTintColorId: .pureWhite,
            leftActionBgColorId: .greyDark
        ))
        #expect(try popup.encode()[0] == CommandId.popUp.rawValue)
        #expect(try ProjectionFrame.dismissModal(requestId: 10).encode() == Data([0x02, 10, 0, 0, 0]))
        #expect(try ProjectionFrame.activeIndicators(requestId: 11, indicatorMask: 0x06).encode() == Data([0x03, 11, 0x00, 0x06]))
        #expect(try ProjectionFrame.requestSabMode(requestId: 12).encode() == Data([0x0A, 12]))
    }

    @Test func parsersAndMonochromePolicy() throws {
        let receipt = try ReceiptParser.parse(Data([0x01, 0x07, 0x01]))
        #expect(receipt.isSuccess)
        #expect(receipt.commandId == .mysteryBox)

        let btn = FunctionNotificationParser.parse(Data([0x04]))
        if case .buttonPressed(let fn, _, _) = btn {
            #expect(fn == .select)
        } else {
            Issue.record("Expected buttonPressed")
        }

        let sanitizer = AsciiFoldingTextSanitizer()
        #expect(sanitizer.sanitize("24°C — Café", segmentDisplay: true) == "24C - Cafe")

        let frame = ProjectionFrame.liveScreen(ProjectionFrame.LiveScreen(
            requestId: 1,
            headerBgColorId: .blueDark,
            headerText: "Café",
            headerTextColorId: .greyLight,
            bodyBgColorId: .blue,
            contentBgColorId: .blue,
            contentIconId: .music,
            contentIconTintColorId: .greyLight,
            contentTextLine1: "",
            contentTextColorIdLine1: nil,
            contentTextLine2: "Track °1",
            contentTextColorIdLine2: .greyLight
        ))
        let adapted = VehicleFramePolicy().adapt(frame, capabilities: VehicleCapabilities(clusterDisplay: .monochrome))
        if case .liveScreen(let out) = adapted {
            #expect(out.headerBgColorId == .pureBlack)
            #expect(out.headerText == "Cafe")
            #expect(out.contentTextLine1 == "Track 1")
            #expect(out.contentTextColorIdLine1 == .pureWhite)
            #expect(out.contentTextLine2 == nil)
            #expect(out.contentTextColorIdLine2 == nil)
        } else {
            Issue.record("Expected liveScreen")
        }
    }
}
