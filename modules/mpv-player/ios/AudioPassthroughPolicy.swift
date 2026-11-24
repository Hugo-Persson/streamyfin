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
    /// mpv's `audio-spdif` names of the codecs passed through. TrueHD and
    /// DTS-HD are not here: Apple has no decoder for them.
    static let codecs = ["eac3"]

    /// The audio outputs, in the order mpv tries them. `audiounit` refuses
    /// compressed audio and `avfoundation` is never reached for PCM, so each
    /// gets only its own: PCM keeps the output whose clock is steady over HDMI.
    static let audioOutputs = "audiounit,avfoundation"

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

    /// The value of mpv's `audio-spdif`: empty decodes everything.
    static func spdif(for processing: Processing) -> String {
        processing.needsDecodedAudio ? "" : codecs.joined(separator: ",")
    }

    /// Whether mpv's `current-ao` is the output that plays a bitstream. With
    /// `audioOutputs`, `avfoundation` opens for nothing else.
    static func isPassthrough(audioOutput: String?) -> Bool {
        audioOutput == "avfoundation"
    }

    /// Whether to say "Dolby Atmos" on screen: the selected track is Atmos
    /// (Jellyfin's word for it) and it is the system decoding it. The app
    /// cannot read what the receiver shows, so this is "the Atmos stream went
    /// to Apple's decoder", not "the receiver confirmed Atmos".
    static func showsAtmos(audioOutput: String?, selectedTrackIsAtmos: Bool) -> Bool {
        selectedTrackIsAtmos && isPassthrough(audioOutput: audioOutput)
    }
}
