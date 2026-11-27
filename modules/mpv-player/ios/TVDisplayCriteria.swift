#if os(tvOS)
import AVKit
import CoreMedia
import UIKit

/// Asks tvOS to switch the HDMI output to a video's dynamic range and frame
/// rate, for both players: the embedded view and the presented native one.
/// What to ask for is `DisplayCriteriaPolicy`'s; tvOS acts on it only for the
/// "Match Content" settings the user turned on.
enum TVDisplayCriteria {
    static func apply(_ request: DisplayCriteriaPolicy.Request, to window: UIWindow?) {
        guard #available(tvOS 17.0, *), let window else { return }
        guard let formatDescription = formatDescription(for: request.mode) else {
            Logger.shared.log("Display criteria: no format description for \(request.mode)", type: "Warn")
            return
        }
        // With no known frame rate the display keeps the one it has, so only
        // the dynamic range changes.
        let refreshRate = request.refreshRate.map { Float($0) }
            ?? Float(window.screen.maximumFramesPerSecond)
        Logger.shared.log(
            "Display criteria: \(request.mode) at \(refreshRate) Hz"
                + (request.refreshRate == nil ? " (frame rate unknown, keeping the display's)" : ""),
            type: "Info"
        )
        window.avDisplayManager.preferredDisplayCriteria = AVDisplayCriteria(
            refreshRate: refreshRate,
            formatDescription: formatDescription
        )
    }

    /// Back to the mode of the home screen, when playback ends.
    static func reset(_ window: UIWindow?) {
        guard #available(tvOS 17.0, *), let window else { return }
        window.avDisplayManager.preferredDisplayCriteria = nil
    }

    /// tvOS reads the dynamic range off the colour extensions; the codec and
    /// the size only have to make a valid description.
    private static func formatDescription(for mode: HDRMode) -> CMFormatDescription? {
        let primaries: CFString
        let transfer: CFString
        let matrix: CFString
        switch mode {
        case .sdr:
            primaries = kCMFormatDescriptionColorPrimaries_ITU_R_709_2
            transfer = kCMFormatDescriptionTransferFunction_ITU_R_709_2
            matrix = kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2
        case .hdr10, .dolbyVision:
            primaries = kCMFormatDescriptionColorPrimaries_ITU_R_2020
            transfer = kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ
            matrix = kCMFormatDescriptionYCbCrMatrix_ITU_R_2020
        case .hlg:
            primaries = kCMFormatDescriptionColorPrimaries_ITU_R_2020
            transfer = kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG
            matrix = kCMFormatDescriptionYCbCrMatrix_ITU_R_2020
        }
        let extensions: [String: Any] = [
            kCMFormatDescriptionExtension_FullRangeVideo as String: true,
            kCMFormatDescriptionExtension_ColorPrimaries as String: primaries,
            kCMFormatDescriptionExtension_TransferFunction as String: transfer,
            kCMFormatDescriptionExtension_YCbCrMatrix as String: matrix,
        ]
        var formatDescription: CMFormatDescription?
        let status = CMVideoFormatDescriptionCreate(
            allocator: kCFAllocatorDefault,
            codecType: kCMVideoCodecType_HEVC,
            width: 3840,
            height: 2160,
            extensions: extensions as CFDictionary,
            formatDescriptionOut: &formatDescription
        )
        return status == noErr ? formatDescription : nil
    }
}
#endif
