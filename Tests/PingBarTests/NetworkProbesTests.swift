import XCTest
@testable import PingBarLib

final class NetworkProbesTests: XCTestCase {
    func testEchoSummaryCountsRepliesAndUsesRoundTripTime() {
        let output = """
        64 bytes from 1.1.1.1: icmp_seq=3 ttl=63 time=7.5 ms
        Request timeout for icmp_seq 4
        5 packets transmitted, 4 packets received, 20.0% packet loss
        round-trip min/avg/max/stddev = 6.000/10.000/20.000/4.500 ms
        """
        XCTAssertEqual(EchoResult.parse(output), EchoResult(sent: 5, received: 4, latency: 10, replies: [3]))
        XCTAssertEqual(EchoResult.parse("1 packets transmitted, 0 packets received, 100.0% packet loss"),
                       EchoResult(sent: 1, received: 0, latency: nil))
        XCTAssertEqual(EchoResult.parse("No route to host"), EchoResult())
    }

    func testReferenceNeedsTwoDestinationsToSupportALatency() {
        let urls = WebTarget.references.map(\.url)
        XCTAssertNil(WebRound(readings: [urls[0]: 900]).referenceMilliseconds)
        XCTAssertEqual(WebRound(readings: [urls[0]: 900, urls[1]: 25]).referenceMilliseconds, 25)
        XCTAssertEqual(WebRound(readings: [urls[0]: 900, urls[1]: 25, urls[2]: 850]).referenceMilliseconds, 850)
        XCTAssertEqual(WebRound(readings: [urls[0]: 1_000, urls[1]: 386, urls[2]: 25]).grade, .normal)
        XCTAssertEqual(WebRound(readings: [urls[0]: 900, urls[1]: 850]).grade, .slow)
        XCTAssertEqual(WebRound(readings: [urls[0]: 900, urls[1]: 300]).grade, .fast)
    }

    func testCustomEchoTargetsAreValidatedAndDeduplicated() {
        XCTAssertNil(ProbeTarget.custom("1.1.1.1, -t, 9.9.9.9"))
        XCTAssertNil(ProbeTarget.custom("1.1.1.1, ::1, 0:0:0:0:0:0:0:1"))
        XCTAssertEqual(ProbeTarget.custom(" 1.1.1.1 , 8.8.8.8, 9.9.9.9 "), ProbeTarget.ipv4)
    }
}
