import XCTest
@testable import DescopeKit

class TestFlowBridgeWallet: XCTestCase {
    func testParsesWalletGetKeepingRequestOrder() throws {
        let json: [String: Any] = ["type": "walletGet", "payload": ["transactionId": "tx1", "requests": [["protocol": "apple-native", "data": ["a": 1]], ["protocol": "apple-native", "data": ["b": 2]]]]]
        guard case let .walletGet(transactionId, requests) = try XCTUnwrap(FlowBridgeRequest(json: json)) else { return XCTFail("expected walletGet") }
        XCTAssertEqual("tx1", transactionId)
        XCTAssertEqual(2, requests.count)
        XCTAssertEqual(1, (requests[0]["data"] as? [String: Any])?["a"] as? Int)
        XCTAssertEqual(2, (requests[1]["data"] as? [String: Any])?["b"] as? Int)
    }

    func testRejectsWalletGetWithoutTransactionOrRequests() {
        XCTAssertNil(FlowBridgeRequest(json: ["type": "walletGet", "payload": ["requests": [[String: Any]]()]]))
        XCTAssertNil(FlowBridgeRequest(json: ["type": "walletGet", "payload": ["transactionId": "tx1"]]))
    }

    func testWritesWalletResponse() throws {
        let response = FlowBridgeResponse.wallet(transactionId: "tx1", protocol: "apple-native", response: "data")
        XCTAssertEqual("walletGet", response.type)
        let payload = try decode(response.payload)
        XCTAssertEqual(["transactionId": "tx1", "walletProtocol": "apple-native", "response": "data"], payload as? [String: String])
    }

    func testWritesFailureWithReason() throws {
        let payload = try decode(FlowBridgeResponse.failure("WalletNoPresentation", reason: "cancelled", message: "closed").payload)
        XCTAssertEqual(["failure": "WalletNoPresentation", "failureReason": "cancelled", "failureMessage": "closed"], payload as? [String: String])
    }

    func testWritesFailureWithoutReason() throws {
        let payload = try decode(FlowBridgeResponse.failure("PasskeyCancelled").payload)
        XCTAssertEqual(["failure": "PasskeyCancelled"], payload as? [String: String])
    }

    func testReportsWalletSupportToTheFlow() {
        XCTAssertTrue(setupScript.contains("wallet: \(WalletRequest.isSupported),"))
    }

    private func decode(_ payload: String) throws -> [String: Any] {
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(payload.utf8)) as? [String: Any])
    }
}

class TestFlowBridgeRequest: XCTestCase {
    func testParsesUnknownTypeAsUnsupported() throws {
        for json: [String: Any] in [["type": "futureThing", "payload": ["x": 1]], ["type": "futureThing"]] {
            guard case let .unsupported(type) = try XCTUnwrap(FlowBridgeRequest(json: json)) else { return XCTFail("expected unsupported") }
            XCTAssertEqual("futureThing", type)
        }
    }

    func testRejectsMessagesWithoutType() {
        XCTAssertNil(FlowBridgeRequest(json: ["payload": ["transactionId": "tx1"]]))
        XCTAssertNil(FlowBridgeRequest(json: ["type": "", "payload": [:]]))
        XCTAssertNil(FlowBridgeRequest(json: ["type": 1, "payload": [:]]))
    }

    func testRejectsKnownTypeWithoutPayload() {
        XCTAssertNil(FlowBridgeRequest(json: ["type": "walletGet"]))
        XCTAssertNil(FlowBridgeRequest(json: ["type": "oauthNative"]))
    }
}
