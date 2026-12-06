import XCTest
@testable import DescopeKit

class TestWallet: XCTestCase {
    func testSignInStart() async throws {
        let descope = DescopeSDK.mock()

        MockHTTP.push(body: startPayload) { request in
            XCTAssertEqual(request.url?.absoluteString ?? "", "https://api.descope.com/v1/auth/wallet/signin/start")
            XCTAssertEqual(request.allHTTPHeaderFields?["Authorization"], "Bearer projId:jwt")
            let body = (try! JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as! [String: Any]
            XCTAssertEqual(body["loginId"] as? String, "andy@example.com")
            XCTAssertEqual((body["loginOptions"] as? [String: Any])?["mfa"] as? Bool, true)
        }

        let (refreshJwt, loginOptions) = try [SignInOptions.mfa(refreshJwt: "jwt")].convert()
        let response = try await descope.client.walletSignInStart(loginId: "andy@example.com", refreshJwt: refreshJwt, options: loginOptions)
        XCTAssertEqual(response.transactionId, "WS123")
        XCTAssertEqual(response.requests.count, 1)
        XCTAssertEqual(response.requests[0]["protocol"] as? String, "apple-native")
        XCTAssertEqual((response.requests[0]["data"] as? [String: Any])?["merchantIdentifier"] as? String, "merchant.com.example")
    }

    func testSignInFinish() async throws {
        let descope = DescopeSDK.mock()

        MockHTTP.push(body: "{}") { request in
            XCTAssertEqual(request.url?.absoluteString ?? "", "https://api.descope.com/v1/auth/wallet/signin/finish")
            XCTAssertEqual(request.allHTTPHeaderFields?["Authorization"], "Bearer projId")
            let body = (try! JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as! [String: Any]
            XCTAssertEqual(body as? [String: String], ["transactionId": "WS123", "protocol": "apple-native", "response": "ZGF0YQ=="])
        }

        _ = try await descope.client.walletSignInFinish(transactionId: "WS123", protocol: "apple-native", response: "ZGF0YQ==")
    }

    func testEnroll() async throws {
        let descope = DescopeSDK.mock()

        MockHTTP.push(body: startPayload) { request in
            XCTAssertEqual(request.url?.absoluteString ?? "", "https://api.descope.com/v1/auth/wallet/update/start")
            XCTAssertEqual(request.allHTTPHeaderFields?["Authorization"], "Bearer projId:jwt")
            let body = (try! JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as! [String: Any]
            let claims = body["claims"] as? [[String: Any]]
            XCTAssertEqual(claims?.count, 2)
            XCTAssertEqual(claims?[0]["path"] as? [String], ["org.iso.18013.5.1", "given_name"])
            XCTAssertEqual(claims?[0]["intentToRetain"] as? Bool, true)
            XCTAssertEqual(claims?[1]["intentToRetain"] as? Bool, false)
        }
        let claims = [DescopeWalletClaim(path: ["org.iso.18013.5.1", "given_name"], intentToRetain: true), DescopeWalletClaim(path: ["org.iso.18013.5.1", "age_over_21"])]
        _ = try await descope.client.walletEnrollStart(refreshJwt: "jwt", claims: claims)

        MockHTTP.push(body: enrollPayload) { request in
            XCTAssertEqual(request.url?.absoluteString ?? "", "https://api.descope.com/v1/auth/wallet/update/finish")
        }
        let document = try await descope.client.walletEnrollFinish(transactionId: "WS123", protocol: "apple-native", response: "ZGF0YQ==").convert()
        XCTAssertEqual(document.walletId, "W1")
        XCTAssertEqual(document.docType, "org.iso.18013.5.1.mDL")
        XCTAssertEqual(document.jurisdiction, "US-CA")
        XCTAssertEqual((document.claims["org.iso.18013.5.1"] as? [String: Any])?["given_name"] as? String, "Andy")
        XCTAssertEqual(document.missing, [["org.iso.18013.5.1", "portrait"]])
    }

    func testVerify() async throws {
        let descope = DescopeSDK.mock()

        MockHTTP.push(body: startPayload) { request in
            XCTAssertEqual(request.url?.absoluteString ?? "", "https://api.descope.com/v1/auth/wallet/verify/start")
            XCTAssertEqual(request.allHTTPHeaderFields?["Authorization"], "Bearer projId")
            let body = (try! JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as! [String: Any]
            XCTAssertEqual((body["claims"] as? [[String: Any]])?.first?["path"] as? [String], ["org.iso.18013.5.1", "age_over_18"])
        }
        _ = try await descope.client.walletVerifyStart(claims: [DescopeWalletClaim(path: ["org.iso.18013.5.1", "age_over_18"])])

        MockHTTP.push(body: verifyPayload) { request in
            XCTAssertEqual(request.url?.absoluteString ?? "", "https://api.descope.com/v1/auth/wallet/verify/finish")
            let body = (try! JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as! [String: Any]
            XCTAssertEqual(body as? [String: String], ["transactionId": "WS123", "protocol": "apple-native", "response": "ZGF0YQ=="])
        }
        let document = try await descope.client.walletVerifyFinish(transactionId: "WS123", protocol: "apple-native", response: "ZGF0YQ==").convert()
        XCTAssertNil(document.walletId)
        XCTAssertEqual((document.claims["org.iso.18013.5.1"] as? [String: Any])?["age_over_18"] as? Bool, true)
        XCTAssertEqual(document.missing, [])
    }

    func testFailureErrors() {
        let cases: [(String, String, String?, DescopeError, String)] = [
            ("WalletNoPresentation", "cancelled", "m", .walletCancelled, "m"),
            ("WalletUnsupported", "notSupported", nil, .walletUnsupported, "notSupported"),
            ("WalletFailed", "invalidNonce", nil, .walletFailed, "invalidNonce"),
            ("Other", "x", nil, .walletFailed, "x"),
        ]
        for (failure, reason, message, expected, expectedMessage) in cases {
            let error = DescopeError(walletFailure: failure, reason: reason, message: message)
            XCTAssertEqual(error, expected)
            XCTAssertEqual(error.message, expectedMessage)
        }
    }

    func testAPIErrors() async {
        let descope = DescopeSDK.mock()

        MockHTTP.push(statusCode: 400, json: ["errorCode": "E067213", "errorMessage": "wallet not bound"])
        do {
            _ = try await descope.client.walletSignInFinish(transactionId: "WS123", protocol: "apple-native", response: "ZGF0YQ==")
            XCTFail("No error thrown")
        } catch {
            XCTAssertEqual(error, .walletNotEnrolled)
        }

        MockHTTP.push(statusCode: 400, json: ["errorCode": "E067212", "errorMessage": "wallet already bound"])
        do {
            _ = try await descope.client.walletEnrollFinish(transactionId: "WE123", protocol: "apple-native", response: "ZGF0YQ==")
            XCTFail("No error thrown")
        } catch {
            XCTAssertEqual(error, .walletAlreadyBound)
        }
    }

    #if !os(iOS)
    func testUnsupportedOutsideIOS() async {
        let descope = DescopeSDK.mock()
        XCTAssertFalse(descope.wallet.isSupported)

        await assertUnsupported { _ = try await descope.wallet.signIn(loginId: "andy@example.com", options: []) }
        await assertUnsupported { _ = try await descope.wallet.enroll(refreshJwt: "jwt", claims: []) }
        await assertUnsupported { _ = try await descope.wallet.verify(claims: []) }
    }

    private func assertUnsupported(_ operation: () async throws -> Void) async {
        do {
            try await operation()
            XCTFail("Expected an unsupported error")
        } catch {
            XCTAssertEqual(error as? DescopeError, .walletUnsupported)
        }
    }
    #endif
}

private let startPayload = """
{
    "transactionId": "WS123",
    "requests": [{"protocol": "apple-native", "data": {"merchantIdentifier": "merchant.com.example", "nonce": "AQID"}}]
}
"""

private let enrollPayload = """
{
    "walletId": "W1",
    "docType": "org.iso.18013.5.1.mDL",
    "jurisdiction": "US-CA",
    "protocol": "apple-native",
    "claims": {"org.iso.18013.5.1": {"given_name": "Andy"}},
    "missing": [{"path": ["org.iso.18013.5.1", "portrait"]}],
    "origin": "",
    "encrypted": true,
    "verifiedAt": 1764781746
}
"""

private let verifyPayload = """
{
    "docType": "org.iso.18013.5.1.mDL",
    "jurisdiction": "US-CA",
    "protocol": "apple-native",
    "claims": {"org.iso.18013.5.1": {"age_over_18": true}},
    "missing": [],
    "origin": "",
    "encrypted": true,
    "verifiedAt": 1764781746
}
"""
