//! Platform-backed H.264 encoder selection and quality mapping.
//!
//! `MediaForge` ships only LGPL `FFmpeg` components, so H.264 encoding relies on the operating
//! system's encoder as exposed by `FFmpeg`: `VideoToolbox` on Apple platforms and Media
//! Foundation on Windows. Other platforms have no H.264 encoder and report the capability as unavailable.

use ffmpeg::{codec, encoder, Codec, Dictionary};
use ffmpeg_next as ffmpeg;
use mediaforge_core::{MediaError, VideoQuality};

/// Operating-system encoder family that `FFmpeg` wraps for H.264 on a platform.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
#[allow(
    dead_code,
    reason = "each build constructs only its own platform's variant; the others document the \
              encoders sibling builds rely on"
)]
enum H264Platform {
    VideoToolbox,
    MediaFoundation,
}

#[cfg(target_vendor = "apple")]
const H264_PLATFORM: Option<H264Platform> = Some(H264Platform::VideoToolbox);
#[cfg(target_os = "windows")]
const H264_PLATFORM: Option<H264Platform> = Some(H264Platform::MediaFoundation);
#[cfg(not(any(target_vendor = "apple", target_os = "windows")))]
const H264_PLATFORM: Option<H264Platform> = None;

impl H264Platform {
    const fn encoder_name(self) -> &'static str {
        match self {
            Self::VideoToolbox => "h264_videotoolbox",
            Self::MediaFoundation => "h264_mf",
        }
    }
}

/// Encoder flags and private options that select this platform's H.264 quality control.
pub(crate) struct QualityControl {
    /// Flags to merge into the encoder context before opening it.
    pub(crate) flags: codec::Flags,
    /// Private encoder options to open the encoder with.
    pub(crate) options: Dictionary<'static>,
}

/// Looks up the platform H.264 encoder in the linked `FFmpeg` build.
pub(crate) fn find_h264_encoder() -> Option<Codec> {
    H264_PLATFORM.and_then(|platform| encoder::find_by_name(platform.encoder_name()))
}

/// Resolves the platform H.264 encoder or reports which encoder the platform expects.
///
/// # Errors
///
/// Returns [`MediaError::EncoderUnavailable`] when the platform has no H.264 encoder or the
/// linked `FFmpeg` build was configured without it.
pub(crate) fn require_h264_encoder() -> Result<Codec, MediaError> {
    find_h264_encoder().ok_or_else(|| {
        let expected = H264_PLATFORM.map_or("h264", H264Platform::encoder_name);
        MediaError::EncoderUnavailable(expected.to_owned())
    })
}

/// Applies the platform quality control for `quality` to an unopened H.264 encoder.
pub(crate) fn apply_quality(
    video_encoder: &mut codec::encoder::video::Video,
    quality: VideoQuality,
) -> QualityControl {
    let mut options = Dictionary::new();
    let flags = match H264_PLATFORM {
        Some(H264Platform::VideoToolbox) => {
            // Constraint: VideoToolbox treats `rc_max_rate` as a competing rate-control mode,
            // so quality is expressed only through the QSCALE global quality.
            video_encoder.set_global_quality(videotoolbox_global_quality(quality));
            // Constraint: permit Apple's VideoToolbox fallback without substituting a GPL encoder.
            options.set("allow_sw", "1");
            codec::Flags::QSCALE
        }
        Some(H264Platform::MediaFoundation) => {
            // Constraint: FFmpeg forwards a positive `global_quality` to Media Foundation as a
            // fixed encode QP, not as this 0-100 quality scale, so the quality rate control of
            // the synchronous software transform that `h264_mf` selects by default is the only
            // bitrate-free control available here.
            // Risk: `h264_mf` still hands FFmpeg's default 200 kb/s bitrate to the transform
            // and does not check that the quality mode was accepted; a transform that rejects
            // it encodes at that bitrate without reporting an error.
            options.set("rate_control", "quality");
            options.set("quality", &media_foundation_quality(quality).to_string());
            codec::Flags::empty()
        }
        None => codec::Flags::empty(),
    };
    QualityControl { flags, options }
}

fn videotoolbox_quality(quality: VideoQuality) -> i32 {
    match quality {
        VideoQuality::Smaller => 35,
        VideoQuality::Balanced => 45,
        VideoQuality::High => 55,
    }
}

fn videotoolbox_global_quality(quality: VideoQuality) -> i32 {
    videotoolbox_quality(quality).saturating_mul(ffmpeg::ffi::FF_QP2LAMBDA)
}

// Risk: these tiers are provisional until measured against the macOS quality reference; the
// Media Foundation scale (0-100, higher is better) is not the VideoToolbox scale.
fn media_foundation_quality(quality: VideoQuality) -> u8 {
    match quality {
        VideoQuality::Smaller => 55,
        VideoQuality::Balanced => 65,
        VideoQuality::High => 75,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn video_quality_maps_to_calibrated_videotoolbox_values() {
        assert_eq!(videotoolbox_quality(VideoQuality::Smaller), 35);
        assert_eq!(videotoolbox_quality(VideoQuality::Balanced), 45);
        assert_eq!(videotoolbox_quality(VideoQuality::High), 55);
        assert_eq!(
            videotoolbox_global_quality(VideoQuality::Balanced),
            45 * ffmpeg::ffi::FF_QP2LAMBDA
        );
    }

    #[test]
    fn each_platform_names_a_distinct_ffmpeg_encoder() {
        assert_eq!(
            H264Platform::VideoToolbox.encoder_name(),
            "h264_videotoolbox"
        );
        assert_eq!(H264Platform::MediaFoundation.encoder_name(), "h264_mf");
    }

    #[test]
    fn video_quality_maps_to_ordered_media_foundation_tiers() {
        let smaller = media_foundation_quality(VideoQuality::Smaller);
        let balanced = media_foundation_quality(VideoQuality::Balanced);
        let high = media_foundation_quality(VideoQuality::High);
        assert!(smaller < balanced && balanced < high);
        assert!(high <= 100);
    }
}
