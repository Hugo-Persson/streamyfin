import Foundation

@main
enum AudioPassthroughPolicyTests {
    typealias Policy = AudioPassthroughPolicy
    typealias Processing = AudioPassthroughPolicy.Processing

    static func expect<T: Equatable>(_ actual: T, _ expected: T, _ label: String) {
        precondition(actual == expected, "\(label): got \(actual), expected \(expected)")
    }

    static func main() {
        // Plain playback passes Dolby Digital Plus through, and nothing Apple
        // cannot decode.
        expect(Policy.spdif(for: Processing()), "eac3", "plain playback")

        // Each of mpv's own filters needs decoded audio: a bitstream would
        // skip it, and the setting would silently do nothing.
        expect(Policy.spdif(for: Processing(dialogueBoost: true)), "", "dialogue boost")
        expect(Policy.spdif(for: Processing(monoDownmix: true)), "", "mono downmix")
        expect(Policy.spdif(for: Processing(speed: 1.5)), "", "1.5x")
        expect(Policy.spdif(for: Processing(speed: 0.75)), "", "0.75x")
        // Back at 1x with everything off, it passes through again.
        expect(Policy.spdif(for: Processing(dialogueBoost: false, monoDownmix: false, speed: 1)), "eac3", "all off")

        // PCM stays on audiounit, ahead of the output for bitstreams.
        expect(Policy.audioOutputs.split(separator: ",").first.map(String.init), "audiounit", "PCM output first")

        expect(Policy.isPassthrough(audioOutput: "avfoundation"), true, "bitstream output")
        expect(Policy.isPassthrough(audioOutput: "audiounit"), false, "PCM output")
        expect(Policy.isPassthrough(audioOutput: nil), false, "no output open")

        // The badge needs both: an Atmos track the system is decoding.
        expect(Policy.showsAtmos(audioOutput: "avfoundation", selectedTrackIsAtmos: true), true, "DD+ Atmos passed through")
        // Plain DD+ 5.1 passes through too, and is not Atmos.
        expect(Policy.showsAtmos(audioOutput: "avfoundation", selectedTrackIsAtmos: false), false, "DD+ without Atmos")
        // TrueHD Atmos, or DD+ Atmos at 1.5x: decoded by mpv, objects lost.
        expect(Policy.showsAtmos(audioOutput: "audiounit", selectedTrackIsAtmos: true), false, "Atmos track decoded to PCM")
        expect(Policy.showsAtmos(audioOutput: nil, selectedTrackIsAtmos: true), false, "output not open yet")

        print("AudioPassthroughPolicy: all checks passed")
    }
}
