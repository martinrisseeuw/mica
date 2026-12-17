# Synthetic playback fixtures

These one-second, 64 × 48 videos contain a solid color and silent audio, created
for Dora's tests. They carry no external content or user data. The MP4 combines
H.264 Baseline video and AAC audio; the WebM combines VP9 video and Opus audio.
Both must advance playback when their codecs are available. Merely recognizing
an MP4 container or exposing a JavaScript API is not a playback pass.
