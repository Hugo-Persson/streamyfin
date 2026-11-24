import Foundation

@main
enum DisplayCriteriaPolicyTests {
    typealias Policy = DisplayCriteriaPolicy

    static func expect<T: Equatable>(_ actual: T, _ expected: T, _ label: String) {
        precondition(actual == expected, "\(label): got \(actual), expected \(expected)")
    }

    static func expectRate(_ actual: Double?, _ expected: Double?, _ label: String) {
        switch (actual, expected) {
        case (nil, nil): return
        case let (a?, e?) where abs(a - e) < 1e-9: return
        default: preconditionFailure("\(label): got \(String(describing: actual)), expected \(String(describing: expected))")
        }
    }

    static func main() {
        let film = 24000.0 / 1001
        let ntsc = 30000.0 / 1001

        // MARK: Dynamic range

        expect(Policy.mode(primaries: "bt.709", gamma: "bt.1886"), .sdr, "SDR")
        expect(Policy.mode(primaries: "bt.2020", gamma: "pq"), .hdr10, "HDR10, HDR10+ and DV 8.1 base layer")
        expect(Policy.mode(primaries: "bt.2020", gamma: "hlg"), .hlg, "HLG")
        // Wide-colour SDR used to be sent as HDR10, which has the TV apply PQ
        // to gamma-encoded video.
        expect(Policy.mode(primaries: "bt.2020", gamma: "bt.1886"), .sdr, "BT.2020 SDR")
        expect(Policy.mode(primaries: "bt.2020", gamma: nil), .sdr, "BT.2020 with no transfer")
        // PQ decides even when the primaries are untagged or P3.
        expect(Policy.mode(primaries: "display-p3", gamma: "pq"), .hdr10, "P3 PQ")
        expect(Policy.mode(primaries: nil, gamma: "pq"), .hdr10, "PQ with no primaries")
        // Nothing decoded yet: no answer, rather than SDR for an HDR film.
        expect(Policy.mode(primaries: nil, gamma: nil), nil, "no video parameters yet")

        // MARK: Frame rate

        // Matroska stores a frame duration in nanoseconds: 41708333 ns.
        expectRate(Policy.refreshRate(containerFps: 1e9 / 41_708_333, estimatedFps: nil), film, "MKV 23.976")
        // A rate rounded to three decimals is the same film rate.
        expectRate(Policy.refreshRate(containerFps: 23.976, estimatedFps: nil), film, "23.976 rounded")
        // True 24 stays 24: the two are different display modes.
        expectRate(Policy.refreshRate(containerFps: 24, estimatedFps: nil), 24, "24")
        expectRate(Policy.refreshRate(containerFps: 25, estimatedFps: nil), 25, "PAL")
        expectRate(Policy.refreshRate(containerFps: 29.97, estimatedFps: nil), ntsc, "NTSC")
        expectRate(Policy.refreshRate(containerFps: 59.94, estimatedFps: nil), 60000.0 / 1001, "59.94")
        expectRate(Policy.refreshRate(containerFps: 60, estimatedFps: nil), 60, "60")
        // No standard rate nearby: passed through, tvOS picks the closest mode.
        expectRate(Policy.refreshRate(containerFps: 120, estimatedFps: nil), 120, "120")
        expectRate(Policy.refreshRate(containerFps: 23.99, estimatedFps: nil), 23.99, "between 23.976 and 24")
        // The container wins over the estimate, which is still settling.
        expectRate(Policy.refreshRate(containerFps: 23.976, estimatedFps: 24.3), film, "container first")

        // No declared rate: the estimate, when it is at a standard rate.
        expectRate(Policy.refreshRate(containerFps: nil, estimatedFps: 23.9762), film, "estimate 23.976")
        expectRate(Policy.refreshRate(containerFps: 0, estimatedFps: 25.004), 25, "container 0, estimate 25")
        // An estimate must not pull 23.976 to 24 or the reverse.
        expectRate(Policy.refreshRate(containerFps: nil, estimatedFps: 23.988), nil, "estimate midway")
        expectRate(Policy.refreshRate(containerFps: nil, estimatedFps: 27.3), nil, "estimate at no standard rate")
        // Cover art, broken headers, nothing at all.
        expectRate(Policy.refreshRate(containerFps: 1, estimatedFps: nil), nil, "1 fps")
        expectRate(Policy.refreshRate(containerFps: 90000, estimatedFps: nil), nil, "timebase as rate")
        expectRate(Policy.refreshRate(containerFps: .nan, estimatedFps: .infinity), nil, "not finite")
        expectRate(Policy.refreshRate(containerFps: nil, estimatedFps: nil), nil, "nothing known")
        expectRate(Policy.refreshRate(containerFps: -24, estimatedFps: 0), nil, "negative")

        // MARK: The request

        // #2261: SDR asks for its frame rate too.
        expect(
            Policy.request(primaries: "bt.709", gamma: "bt.1886", containerFps: 23.976, estimatedFps: nil),
            Policy.Request(mode: .sdr, refreshRate: film), "SDR film")
        expect(
            Policy.request(primaries: "bt.2020", gamma: "pq", containerFps: 23.976, estimatedFps: nil),
            Policy.Request(mode: .hdr10, refreshRate: film), "HDR10 film")
        // HDR with no known rate still matches the dynamic range.
        expect(
            Policy.request(primaries: "bt.2020", gamma: "hlg", containerFps: nil, estimatedFps: nil),
            Policy.Request(mode: .hlg, refreshRate: nil), "HLG, no rate")
        expect(
            Policy.request(primaries: nil, gamma: nil, containerFps: 23.976, estimatedFps: nil),
            nil, "no video parameters yet")

        print("DisplayCriteriaPolicy: all checks passed")
    }
}
