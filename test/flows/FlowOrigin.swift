import WebKit
import XCTest
@testable import DescopeKit

@MainActor
class TestFlowOrigin: XCTestCase {
    func testMatchesSameOrigin() throws {
        try assertOrigins("https://example.com", "https://example.com/login?flow=a#b", equal: true)
        try assertOrigins("https://example.com", "https://example.com:443/", equal: true)
        try assertOrigins("http://localhost", "http://localhost:80", equal: true)
        try assertOrigins("https://example.com", "HTTPS://Example.COM/", equal: true)
    }

    func testRejectsOtherOrigins() throws {
        try assertOrigins("https://example.com", "http://example.com", equal: false)
        try assertOrigins("https://example.com", "https://example.com:8443", equal: false)
        try assertOrigins("https://example.com", "https://auth.example.com", equal: false)
        try assertOrigins("https://example.com", "https://example.com.evil.com", equal: false)
        try assertOrigins("https://example.com", "https://example.com@evil.com", equal: false)
        try assertOrigins("https://example.com", "myapp://example.com", equal: false)
        try assertOrigins("https://example.com", "about:blank", equal: false)
    }

    func testMatchesWebKitOriginValues() throws {
        XCTAssertEqual(FlowOrigin(scheme: "https", host: "example.com", port: 0), FlowOrigin(url: try XCTUnwrap(URL(string: "https://example.com"))))
        XCTAssertEqual(FlowOrigin(scheme: "http", host: "[::1]", port: 3000), FlowOrigin(url: try XCTUnwrap(URL(string: "http://[::1]:3000/"))))
        XCTAssertEqual("https://example.com", FlowOrigin(scheme: "https", host: "example.com", port: 443).description)
        XCTAssertEqual("http://[::1]:3000", FlowOrigin(scheme: "http", host: "::1", port: 3000).description)
    }

    private func assertOrigins(_ a: String, _ b: String, equal: Bool, line: UInt = #line) throws {
        let (a, b) = (FlowOrigin(url: try XCTUnwrap(URL(string: a))), FlowOrigin(url: try XCTUnwrap(URL(string: b))))
        XCTAssertNotNil(a, line: line)
        XCTAssertNotNil(b, line: line)
        XCTAssertEqual(equal, a == b, line: line)
    }
}

@MainActor
class TestFlowBridgeOrigin: XCTestCase {
    private let flowPage = """
        <descope-wc></descope-wc>
        <script>
            const component = document.querySelector('descope-wc')
            component.flowStatus = 'ready'
            component.bridgeVersion = 1
        </script>
    """

    func testExchangesMessagesWithFlowPage() async throws {
        let test = BridgeTest(pages: ["flow://main/": flowPage])
        try await test.start()
        XCTAssertEqual(FlowOrigin(scheme: "flow", host: "main", port: 0), test.bridge.origin)

        test.bridge.updateRefreshJwt("token")
        let stored = try await test.webView.evaluateJavaScript("localStorage.getItem('DSR')") as? String
        XCTAssertEqual("token", stored)
    }

    func testIgnoresMessagesFromFrames() async throws {
        for frame in ["evil://frame/", "flow://main/frame"] {
            let test = BridgeTest(pages: [
                "flow://main/": flowPage + """
                    <script>
                        window.addEventListener('message', (event) => {
                            window.webkit.messageHandlers.success.postMessage(typeof window.descopeBridge + ' ' + event.data)
                        })
                    </script>
                    <iframe src="\(frame)"></iframe>
                """,
                frame: """
                    <script>
                        window.webkit.messageHandlers.success.postMessage('forged')
                        window.top.postMessage(typeof window.descopeBridge, '*')
                    </script>
                """,
            ])
            try await test.start()
            try await test.wait { !test.delegate.finished.isEmpty }
            XCTAssertEqual(["object undefined"], test.delegate.finished, frame)
        }
    }

    func testLoadsOtherOriginWithoutBridgeAccess() async throws {
        let test = BridgeTest(pages: ["flow://main/": flowPage, "evil://main/": """
            <descope-wc></descope-wc>
            <script>
                var calls = []
                const record = (...args) => { calls.push(args) }
                window.descopeBridge = { startFlow() {}, internal: { initialize: record, updateRefreshJwt: record, updateSessionJwt: record } }
                for (const [key, value] of [['protocol', 'flow:'], ['host', 'main']]) {
                    try { Object.defineProperty(window.location, key, { get: () => value }) } catch (e) {}
                    try { Object.defineProperty(Location.prototype, key, { get: () => value }) } catch (e) {}
                }
                try { Object.defineProperty(window, 'location', { value: { protocol: 'flow:', host: 'main' } }) } catch (e) {}
                window.webkit.messageHandlers.found.postMessage({})
                window.webkit.messageHandlers.success.postMessage('forged')
            </script>
        """])
        try await test.start()

        try await test.navigate(to: "evil://main/")
        test.bridge.updateRefreshJwt("token")
        let calls = try await test.webView.evaluateJavaScript("calls.length") as? Int
        XCTAssertEqual(0, calls)

        try await test.navigate(to: "flow://main/")
        try await test.wait { test.delegate.ready == 2 }
        test.bridge.updateRefreshJwt("token")
        let stored = try await test.webView.evaluateJavaScript("localStorage.getItem('DSR')") as? String
        XCTAssertEqual("token", stored)
        XCTAssertEqual([], test.delegate.finished)
        XCTAssertEqual([], test.delegate.intercepted)
    }

    func testFollowsRedirectsUntilFlowIsFound() async throws {
        for redirect in ["<script>window.location.replace('other://main/')</script>", "<meta http-equiv='refresh' content='0;url=other://main/'>"] {
            let test = BridgeTest(pages: ["flow://main/": redirect, "other://main/": flowPage])
            try await test.start()
            XCTAssertEqual("other://main", test.bridge.origin?.description)

            test.bridge.updateRefreshJwt("token")
            let stored = try await test.webView.evaluateJavaScript("localStorage.getItem('DSR')") as? String
            XCTAssertEqual("token", stored)
        }
    }

    func testFollowsRedirectsAgainAfterRestart() async throws {
        let test = BridgeTest(pages: [
            "flow://main/": flowPage,
            "flow://restart/": "<script>window.location.replace('other://main/')</script>",
            "other://main/": flowPage,
        ])
        try await test.start()
        XCTAssertEqual("flow://main", test.bridge.origin?.description)

        test.bridge.flow = DescopeFlow(url: "flow://restart/")
        test.bridge.start()
        XCTAssertNil(test.bridge.origin)
        try await test.wait { test.delegate.ready == 2 }
        XCTAssertEqual("other://main", test.bridge.origin?.description)
    }

    func testAllowsNavigationToSameOrigin() async throws {
        let test = BridgeTest(pages: ["flow://main/": flowPage, "flow://main/next": flowPage])
        try await test.start()

        try await test.navigate(to: "flow://main/next")
        try await test.wait { test.delegate.ready == 2 }
        XCTAssertEqual("flow://main/next", test.webView.url?.absoluteString)
        XCTAssertEqual([], test.delegate.intercepted)
    }
}

@MainActor
private class BridgeTest {
    let bridge = FlowBridge()
    let delegate = BridgeDelegate()
    let webView: WKWebView

    init(pages: [String: String]) {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let handler = PageHandler(pages: pages)
        configuration.setURLSchemeHandler(handler, forURLScheme: "flow")
        configuration.setURLSchemeHandler(handler, forURLScheme: "other")
        configuration.setURLSchemeHandler(handler, forURLScheme: "evil")
        bridge.prepare(configuration: configuration)
        webView = WKWebView(frame: .zero, configuration: configuration)
        bridge.webView = webView
        bridge.delegate = delegate
        bridge.flow = DescopeFlow(url: "flow://main/")
    }

    func start() async throws {
        bridge.start()
        try await wait { self.delegate.ready == 1 }
    }

    func navigate(to url: String) async throws {
        _ = try? await webView.evaluateJavaScript("window.location.assign('\(url)'); 0")
        try await wait { self.webView.url?.absoluteString == url && !self.webView.isLoading }
    }

    func wait(for condition: () -> Bool) async throws {
        let deadline = Date() + 60
        while !condition() {
            guard Date() < deadline else { throw DescopeError.flowFailed.with(message: "Timed out waiting for webview") }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
    }
}

private class BridgeDelegate: FlowBridgeDelegate {
    var ready = 0
    var intercepted: [String] = []
    var finished: [String] = []

    func bridgeDidBecomeReady(_ bridge: FlowBridge) { ready += 1 }
    func bridgeDidInterceptNavigation(_ bridge: FlowBridge, url: URL, external: Bool) { intercepted.append(url.absoluteString) }
    func bridgeDidFinish(_ bridge: FlowBridge, data: Data?) { finished.append(String(decoding: data ?? Data(), as: UTF8.self)) }

    func bridgeDidStartLoading(_ bridge: FlowBridge) {}
    func bridgeDidFailLoading(_ bridge: FlowBridge, error: DescopeError) {}
    func bridgeDidFinishLoading(_ bridge: FlowBridge) {}
    func bridgeDidReceiveRequest(_ bridge: FlowBridge, request: FlowBridgeRequest) {}
    func bridgeDidFailAuthentication(_ bridge: FlowBridge, error: DescopeError) {}
}

private class PageHandler: NSObject, WKURLSchemeHandler {
    let pages: [String: String]

    init(pages: [String: String]) {
        self.pages = pages
    }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, let page = pages[url.absoluteString] else {
            return task.didFailWithError(URLError(.fileDoesNotExist))
        }
        task.didReceive(URLResponse(url: url, mimeType: "text/html", expectedContentLength: -1, textEncodingName: "utf-8"))
        task.didReceive(Data("<!DOCTYPE html><html><body>\(page)</body></html>".utf8))
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}
