import Foundation

/// Which audio mpv hands to the system undecoded on Apple TV, independent of
/// mpv so it runs in a plain Swift test
/// (`scripts/ios/test-audio-passthrough-policy.sh`).
///
/// mpv decodes every track to PCM, and Dolby Digital Plus Atmos (E-AC-3 JOC)
/// loses its objects there: the Apple TV then sends the receiver the 5.1 or 7.1
/// bed. tvOS has one Atmos decoder an app can reach, AVPlayer's, so MPVKit's
/// `avfoundation` output feeds the raw E-AC-3 stream to an audio-only AVPlayer
/// and keeps mpv's clock on it. The Apple TV decodes it and sends Dolby MAT.
enum AudioPassthroughPolicy {
    /// mpv's `audio-spdif` name of what the system decodes itself.
    static let systemCodecs = ["eac3"]
    /// Apple has no decoder for these. SpatialAudioBridge renders their Atmos
    /// and DTS:X as Apple spatial audio instead, through MPVKit's `spatial`
    /// output, and refuses the tracks that have neither.
    static let spatialCodecs = ["truehd", "dts-hd"]

    /// The audio outputs, in the order mpv tries them, or nil to leave mpv's
    /// own choice. `spatial` takes only TrueHD and DTS-HD, `audiounit` refuses
    /// every bitstream and `avfoundation` is never reached for PCM, so each
    /// gets only its own: PCM keeps the output whose clock is steady over HDMI.
    static func audioOutputs(systemDecoder: Bool, spatial: Bool) -> String? {
        guard systemDecoder || spatial else { return nil }
        return ((spatial ? ["spatial"] : []) + ["audiounit"] + (systemDecoder ? ["avfoundation"] : []))
            .joined(separator: ",")
    }

    /// What only mpv's own filters can do. A bitstream skips them, so while
    /// any is on, every track is decoded.
    struct Processing: Equatable {
        var dialogueBoost = false
        var monoDownmix = false
        var speed = 1.0

        var needsDecodedAudio: Bool {
            dialogueBoost || monoDownmix || speed != 1.0
        }
    }

    /// The value of mpv's `audio-spdif`: empty decodes everything. `refused`
    /// holds the spatial codecs the library turned down for the playing
    /// track, which mpv then decodes.
    static func spdif(
        for processing: Processing, systemDecoder: Bool, spatial: Bool, refused: Set<String> = []
    ) -> String {
        guard !processing.needsDecodedAudio else { return "" }
        return ((systemDecoder ? systemCodecs : []) + (spatial ? spatialCodecs.filter { !refused.contains($0) } : []))
            .joined(separator: ",")
    }

    /// Whether mpv's `current-ao` is an output that plays a bitstream:
    /// neither opens for anything else.
    static func isPassthrough(audioOutput: String?) -> Bool {
        audioOutput == "avfoundation" || audioOutput == "spatial"
    }

    /// Whether to say "Dolby Atmos" on screen, for the open audio output
    /// and mpv's `audio-codec-name`.
    ///
    /// The spatial output is its own proof for TrueHD: SpatialAudioBridge
    /// refuses a TrueHD track without Atmos, and Jellyfin often lists one with
    /// Atmos as plain "TRUEHD 7.1". DTS-HD on it is DTS:X, not Dolby Atmos.
    /// The system decoder takes every Dolby Digital Plus track, Atmos or not,
    /// so there Jellyfin's word for the track decides.
    ///
    /// The app cannot read what the receiver shows, so this is "the Atmos
    /// stream reached an Atmos renderer", not "the receiver confirmed Atmos".
    static func showsAtmos(audioOutput: String?, audioCodec: String?, selectedTrackIsAtmos: Bool) -> Bool {
        switch audioOutput {
        case "spatial": return audioCodec == "truehd"
        case "avfoundation": return selectedTrackIsAtmos
        default: return false
        }
    }
}
