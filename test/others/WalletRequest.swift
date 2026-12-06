import XCTest
#if os(iOS)
import PassKit
#endif
@testable import DescopeKit

private let nonce = Data([0xfb, 0xff, 0xbf, 0x3e, 0x01])

private func appleNativeRequest(data: [String: Any]) -> [String: Any] {
    return ["protocol": "apple-native", "data": data]
}

private func validData(claims: [[String: Any]] = [["path": ["org.iso.18013.5.1", "age_over_18"], "intentToRetain": false]]) -> [String: Any] {
    return [
        "nonce": nonce.base64URLEncodedString(),
        "merchantIdentifier": "merchant.com.example",
        "docType": "org.iso.18013.5.1.mDL",
        "claims": claims,
    ]
}

class TestWalletRequest: XCTestCase {
    func testParsesTheAppleNativeRequest() throws {
        let requests: [[String: Any]] = [
            ["protocol": "openid4vp-v1-signed", "data": ["request": "jwt"]],
            appleNativeRequest(data: validData(claims: [
                ["path": ["org.iso.18013.5.1", "given_name"], "intentToRetain": true],
                ["path": ["org.iso.18013.5.1", "age_over_21"]],
            ])),
        ]
        let request = try WalletRequest.parseRequest(requests)
        XCTAssertEqual(nonce, request.nonce)
        XCTAssertEqual("merchant.com.example", request.merchantIdentifier)
        XCTAssertEqual([
            WalletClaim(namespace: "org.iso.18013.5.1", element: "given_name", intentToRetain: true),
            WalletClaim(namespace: "org.iso.18013.5.1", element: "age_over_21", intentToRetain: false),
        ], request.claims)
    }

    func testRejectsMalformedRequests() {
        var badDocType = validData()
        badDocType["docType"] = "org.iso.23220.photoid.1"
        var noMerchant = validData()
        noMerchant["merchantIdentifier"] = ""
        var badNonce = validData()
        badNonce["nonce"] = "!!"
        let cases: [(String, [[String: Any]])] = [
            ("no_apple_native_request", [["protocol": "openid4vp-v1-signed", "data": validData()]]),
            ("unsupported_doc_type", [appleNativeRequest(data: badDocType)]),
            ("missing_merchant_identifier", [appleNativeRequest(data: noMerchant)]),
            ("invalid_nonce", [appleNativeRequest(data: badNonce)]),
            ("unsupported_element:age_over_18", [appleNativeRequest(data: validData(claims: [["path": ["age_over_18"]]]))]),
        ]
        for (reason, requests) in cases {
            XCTAssertThrowsError(try WalletRequest.parseRequest(requests)) { error in
                XCTAssertEqual(WalletError.failed(reason), error as? WalletError)
            }
        }
    }

    func testFailureResult() {
        XCTAssertEqual(.failure(failure: "WalletUnsupported", reason: "platform", message: nil), WalletError.unsupported("platform").result)
    }

    #if os(iOS)
    func testReportsSupportFromIOS16() {
        if #available(iOS 16.0, *) {
            XCTAssertTrue(WalletRequest.isSupported)
        } else {
            XCTAssertFalse(WalletRequest.isSupported)
        }
    }

    @available(iOS 16.0, *)
    func testMapsClaimsToIdentityElements() {
        let mapped = ["given_name", "family_name", "portrait", "resident_address", "issuing_authority", "issue_date", "expiry_date", "document_number", "driving_privileges", "age_in_years", "birth_date", "age_over_18"]
        for element in mapped {
            XCTAssertNotNil(WalletClaim(namespace: "org.iso.18013.5.1", element: element, intentToRetain: false).identityElement(), element)
        }
        XCTAssertNil(WalletClaim(namespace: "org.iso.18013.5.1", element: "un_distinguishing_sign", intentToRetain: false).identityElement())
        XCTAssertNil(WalletClaim(namespace: "org.iso.18013.5.1", element: "issuing_country", intentToRetain: false).identityElement())
        XCTAssertNil(WalletClaim(namespace: "org.iso.18013.5.1", element: "issuing_jurisdiction", intentToRetain: false).identityElement())
        XCTAssertNil(WalletClaim(namespace: "org.iso.23220.1", element: "given_name", intentToRetain: false).identityElement())
        XCTAssertNil(WalletClaim(namespace: "org.iso.18013.5.1", element: "age_over_x", intentToRetain: false).identityElement())
    }

    @available(iOS 16.0, *)
    func testMapsIdentityErrors() {
        XCTAssertEqual(.failure(failure: "WalletNoPresentation", reason: "cancelled", message: "m"), PKIdentityError.Code.cancelled.walletResult(message: "m"))
        XCTAssertEqual(.failure(failure: "WalletUnsupported", reason: "notSupported", message: nil), PKIdentityError.Code.notSupported.walletResult(message: nil))
        if #available(iOS 18.0, *) {
            XCTAssertEqual(.failure(failure: "WalletUnsupported", reason: "regionNotSupported", message: nil), PKIdentityError.Code.regionNotSupported.walletResult(message: nil))
        }
        XCTAssertEqual(.failure(failure: "WalletFailed", reason: "invalidNonce", message: nil), PKIdentityError.Code.invalidNonce.walletResult(message: nil))
    }
    #else
    func testReportsNoSupportOutsideIOS() {
        XCTAssertFalse(WalletRequest.isSupported)
    }
    #endif
}
