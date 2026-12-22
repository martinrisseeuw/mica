# Dora compatibility snapshot

Measured on 17 December 2026 with the default official CEF
`158.0.6+g23f1736+chromium-158.0.8127.89` engine on an Apple Silicon Mac.
Re-run `python3 test/smoke.py --capabilities` when changing the engine. Raw output:
`artifacts/web-capabilities.json`. This is a targeted capability audit, not a
complete Web Platform Tests conformance run.

## Media and files

| Feature | Current evidence |
| --- | --- |
| H.264 video and AAC audio, commonly used in MP4/M4A and HLS | Unsupported in the default engine. Direct `canPlayType` and `MediaSource` checks return empty/`false`, and the combined playback fixture fails with `DEMUXER_ERROR_NO_SUPPORTED_STREAMS`. |
| H.265/HEVC | Not advertised in the default engine. In Chromium 158 on macOS, `proprietary_codecs=true` also enables `enable_hevc_parser_and_hw_decoder` and `enable_platform_hevc` (VideoToolbox) by default, along with `enable_hls_demuxer` and `enable_mse_mpeg2ts_stream_parser`. |
| Dolby AC-3/E-AC-3 | Not advertised. Even with `proprietary_codecs=true`, `enable_platform_ac3_eac3_audio` stays `false` on macOS by default (and is not set in `resources/cef.json`). |
| VP9 video with Opus audio in WebM | Actual muted playback passes and advances the video clock. |
| VP8, AV1, MP3, Vorbis, FLAC, PCM/WAV | Media elements report codec support; individual playback fixtures are not included for each format. (`mediaSource.opus` is `false` in the raw report only because the probe queries `audio/ogg; codecs="opus"` rather than WebM/MP4.) |
| PNG, JPEG, GIF, WebP, SVG | Actual image decoding passes. |
| AVIF, JPEG XL | Image Decoder API advertises support; sample decoding is not yet covered. |
| HEIC, HEIF, TIFF | Image Decoder API does not advertise support; sample decoding is not yet covered. |
| PDF | Built-in PDF viewer is advertised; document rendering/printing is not covered by this probe. |
| Widevine protected streaming | A VP9/WebM key-system request fails with `NotSupportedError`. CEF compiles with Widevine hooks enabled, but Dora does not bundle or register a Widevine CDM (or CDM host-verification signatures). |
| Clear Key encrypted media | Key-system access succeeds; this is not a substitute for commercial streaming DRM. |
| Local `file:` pages | Dora's navigation policy blocks `file:` navigation. File inputs/uploads on web pages are unaffected. External app links (`mailto:`, `tel:`, custom protocols) are handled with a native confirmation prompt for top-level and same-origin helper-iframe handoffs (at most one automatic prompt per page load). |

MP4, WebM, and Ogg are containers. Whether media plays also depends on the codecs
inside them. Media Source support can differ from direct media-element playback,
and results for one container do not establish results for other containers.

## Web platform checks

CSS Grid, Subgrid, container queries, `:has()`, nesting, and Display P3 colors pass
feature checks. WebAssembly instantiation, Web Crypto hashing, localStorage,
IndexedDB, service-worker registration, and Cache Storage operations pass.
WebGL/WebGL2 contexts and a WebGPU adapter are available on the tested Mac.

WebRTC, camera/microphone access, screen capture, notifications, geolocation,
clipboard, file/directory pickers, WebUSB, WebBluetooth, WebHID, WebSerial,
WebTransport, fullscreen, Picture-in-Picture, and WebCodecs APIs are exposed.
Their presence is **not** an end-to-end integration test. Device permissions,
capture, native prompts, and real hardware need user-driven validation. Chrome
runtime defaults provide permission/file dialogs; absence of a Dora-specific
handler does not mean the underlying API is disabled. Note that the packaged
`Info.plist` and hardened-runtime entitlements currently declare camera,
microphone, and printing, not geolocation, Bluetooth, or USB.

WebAuthn is exposed, but the platform-authenticator availability check returned
false on this Mac. Passkey creation/sign-in, external security keys, and
authenticated 1Password integration remain unverified by this probe.

## Browser features are separate

Working service workers do not establish standalone PWA installation support.
Dora does not currently provide multiple windows, a PWA installation flow,
browser sync, private spaces, a browsable history or downloads manager, a tab
audio-mute/indicator control, built-in password management, or configurable
search engines.

## Proprietary codec build status

`scripts/build_cef.py` prepares a reproducible codec-enabled engine build from
the pinned upstream CEF source in `resources/cef.json`. `DORA_CEF_ROOT` (or the
legacy `MICA_CEF_ROOT`) selects the resulting engine for both compiling and
packaging Dora. The stock engine remains the default until that build completes.
`python3 test/smoke.py --capabilities --require-h264` verifies both `MediaSource`
and direct H.264/AAC playback on the resulting app; recognizing a MIME type alone
is insufficient.
