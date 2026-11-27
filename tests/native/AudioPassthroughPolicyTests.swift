import Foundation

@main
enum AudioPassthroughPolicyTests {
    typealias Policy = AudioPassthroughPolicy
    typealias Processing = AudioPassthroughPolicy.Processing

    static func expect<T: Equatable>(_ actual: T, _ expected: T, _ label: String) {
        precondition(actual == expected, "\(label): got \(actual), expected \(expected)")
    }

    static func main() {
        func spdif(_ processing: Processing, system: Bool = true, spatial: Bool = false, refused: Set<String> = []) -> String {
            Policy.spdif(for: processing, systemDecoder: system, spatial: spatial, refused: refused)
        }

        // Apple TV before tvOS 26: Dolby Digital Plus goes to the system, and
        // nothing Apple cannot decode is passed through.
        expect(spdif(Processing()), "eac3", "plain playback")
        // tvOS 26: TrueHD and DTS-HD go to SpatialAudioBridge as well.
        expect(spdif(Processing(), spatial: true), "eac3,truehd,dts-hd", "with spatial audio")
        // iPhone and iPad on iOS 26: spatial audio only.
        expect(spdif(Processing(), system: false, spatial: true), "truehd,dts-hd", "iOS 26")
        expect(spdif(Processing(), system: false), "", "iOS before 26")

        // A track the library refused (TrueHD without Atmos) is decoded, and
        // the other codecs keep passing through.
        expect(spdif(Processing(), spatial: true, refused: ["truehd"]), "eac3,dts-hd", "TrueHD refused")
        expect(spdif(Processing(), spatial: true, refused: ["truehd", "dts-hd"]), "eac3", "both refused")

        // Each of mpv's own filters needs decoded audio: a bitstream would
        // skip it, and the setting would silently do nothing.
        expect(spdif(Processing(dialogueBoost: true), spatial: true), "", "dialogue boost")
        expect(spdif(Processing(monoDownmix: true), spatial: true), "", "mono downmix")
        expect(spdif(Processing(speed: 1.5), spatial: true), "", "1.5x")
        expect(spdif(Processing(speed: 0.75)), "", "0.75x")
        // Back at 1x with everything off, it passes through again.
        expect(spdif(Processing(dialogueBoost: false, monoDownmix: false, speed: 1)), "eac3", "all off")

        // PCM stays on audiounit: after the output that takes only TrueHD and
        // DTS-HD, ahead of the one that would take anything.
        expect(Policy.audioOutputs(systemDecoder: true, spatial: true), "spatial,audiounit,avfoundation", "tvOS 26")
        expect(Policy.audioOutputs(systemDecoder: true, spatial: false), "audiounit,avfoundation", "tvOS before 26")
        expect(Policy.audioOutputs(systemDecoder: false, spatial: true), "spatial,audiounit", "iOS 26")
        // iOS before 26 keeps mpv's own choice of output.
        expect(Policy.audioOutputs(systemDecoder: false, spatial: false), nil, "iOS before 26")

        expect(Policy.isPassthrough(audioOutput: "spatial"), true, "spatial output")
        expect(Policy.isPassthrough(audioOutput: "avfoundation"), true, "bitstream output")
        expect(Policy.isPassthrough(audioOutput: "audiounit"), false, "PCM output")
        expect(Policy.isPassthrough(audioOutput: nil), false, "no output open")

        func atmos(_ output: String?, _ codec: String?, labelled: Bool) -> Bool {
            Policy.showsAtmos(audioOutput: output, audioCodec: codec, selectedTrackIsAtmos: labelled)
        }

        // The system decoder takes every Dolby Digital Plus track, so there
        // Jellyfin's label decides.
        expect(atmos("avfoundation", "eac3", labelled: true), true, "DD+ Atmos passed through")
        expect(atmos("avfoundation", "eac3", labelled: false), false, "DD+ without Atmos")
        // The spatial output refuses TrueHD without Atmos, so an open one is
        // Atmos whatever Jellyfin calls the track: Guardians of the Galaxy
        // Vol. 2 is listed as "TRUEHD - 7.1" and plays as trueHDAtmos.
        expect(atmos("spatial", "truehd", labelled: false), true, "TrueHD Atmos Jellyfin does not label")
        expect(atmos("spatial", "truehd", labelled: true), true, "TrueHD Atmos, labelled")
        // DTS:X plays as spatial audio too, and is not Dolby Atmos.
        expect(atmos("spatial", "dts", labelled: false), false, "DTS:X")
        // Decoded by mpv (a filter is on, or the library refused it): objects lost.
        expect(atmos("audiounit", "truehd", labelled: true), false, "Atmos track decoded to PCM")
        expect(atmos("audiounit", "eac3", labelled: true), false, "DD+ Atmos at 1.5x")
        expect(atmos(nil, nil, labelled: true), false, "output not open yet")

        print("AudioPassthroughPolicy: all checks passed")
    }
}
