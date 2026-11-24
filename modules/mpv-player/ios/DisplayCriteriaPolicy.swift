import Foundation

/// HDR mode detected from video properties
enum HDRMode: Equatable {
    case sdr
    case hdr10
    case dolbyVision
    case hlg
}

/// What the Apple TV is asked to switch its HDMI output to for a video,
/// independent of mpv and of AVKit so it runs in a plain Swift test
/// (`scripts/ios/test-display-criteria-policy.sh`).
///
/// tvOS switches only when "Match Dynamic Range" and "Match Frame Rate" are on,
/// and each is honoured on its own, so every video asks for both: SDR included.
/// Leaving SDR without a request kept 24 fps films on the 60 Hz of the home
/// screen (streamyfin/streamyfin#2261).
enum DisplayCriteriaPolicy {
    struct Request: Equatable {
        var mode: HDRMode
        /// The video's frame rate, or nil when mpv knows none: the display
        /// then keeps the rate it has and only the dynamic range is matched.
        var refreshRate: Double?
    }

    /// The dynamic range for mpv's `video-params/primaries` and
    /// `video-params/gamma`, or nil while mpv has no video parameters yet
    /// (nothing decoded): the caller asks again on the next reconfiguration
    /// rather than switching the display to SDR for an HDR film.
    ///
    /// The transfer function alone decides. BT.2020 primaries with an SDR
    /// transfer are wide-colour SDR, and showing those in an HDR10 mode has the
    /// TV apply the PQ curve to gamma-encoded video. HDR10+ and Dolby Vision
    /// with an HDR10 base layer are PQ and take the HDR10 mode: tvOS has no
    /// HDR10+ mode of its own, and pure Dolby Vision never direct plays.
    static func mode(primaries: String?, gamma: String?) -> HDRMode? {
        guard primaries != nil || gamma != nil else { return nil }
        switch gamma {
        case "pq": return .hdr10
        case "hlg": return .hlg
        default: return .sdr
        }
    }

    /// The rates displays have modes for. Film and NTSC rates are the
    /// fractional ones: 24000/1001 and 24 are different HDMI modes, and
    /// playing one in the other drops or repeats a frame every 42 seconds.
    static let standardRates: [Double] = [
        24000.0 / 1001, 24, 25, 30000.0 / 1001, 30, 48, 50, 60000.0 / 1001, 60,
    ]

    /// How far a reported rate may be from a standard one and still be it.
    /// Half the gap between 23.976 and 24 would be 0.012; Matroska's
    /// nanosecond frame durations land within 0.0001.
    static let containerTolerance = 0.005
    /// mpv's estimate comes from frame timestamps, which are milliseconds in
    /// most Matroska files, so it wanders more. It still must not reach from
    /// 23.976 to 24.
    static let estimateTolerance = 0.011

    /// The refresh rate to ask for. `containerFps` is mpv's `container-fps`,
    /// exact for a file that declares its rate; `estimatedFps` is
    /// `estimated-vf-fps`, measured from the frames shown so far, for a file
    /// that declares none. A rate near a standard one becomes exactly it; any
    /// other is passed as it is, and tvOS picks the closest mode.
    static func refreshRate(containerFps: Double?, estimatedFps: Double?) -> Double? {
        if let fps = plausible(containerFps) {
            return snapped(fps, tolerance: containerTolerance) ?? fps
        }
        if let fps = plausible(estimatedFps) {
            // An estimate between standard rates is noise or variable frame
            // rate, and no reason to switch the display.
            return snapped(fps, tolerance: estimateTolerance)
        }
        return nil
    }

    static func request(
        primaries: String?, gamma: String?, containerFps: Double?, estimatedFps: Double?
    ) -> Request? {
        guard let mode = mode(primaries: primaries, gamma: gamma) else { return nil }
        return Request(
            mode: mode,
            refreshRate: refreshRate(containerFps: containerFps, estimatedFps: estimatedFps)
        )
    }

    /// Cover art and broken headers report rates such as 1, 90000 or NaN.
    private static func plausible(_ fps: Double?) -> Double? {
        guard let fps, fps.isFinite, fps >= 10, fps <= 240 else { return nil }
        return fps
    }

    private static func snapped(_ fps: Double, tolerance: Double) -> Double? {
        standardRates
            .min { abs($0 - fps) < abs($1 - fps) }
            .flatMap { abs($0 - fps) <= tolerance ? $0 : nil }
    }
}
