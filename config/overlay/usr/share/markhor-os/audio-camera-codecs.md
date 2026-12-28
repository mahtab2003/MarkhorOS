# Audio, camera and codecs — Markhor OS

Shipped in the development tree after 0.1.2 (not in the published
0.1.2 ISOs). Real sound/camera hardware is untested; see
`docs/TESTING.md` in the MarkhorOS repository for what the virtual
machine did and did not prove.

## Audio

- **PipeWire + WirePlumber** for every user (enabled globally),
  with the PulseAudio and ALSA compatibility layers, so `pactl`,
  `amixer`, Firefox, and Markhor's own volume controls all talk to
  the same server.
- **pavucontrol** for per-app volumes, device profiles and
  Bluetooth headset codecs. Bluetooth audio (libspa bluetooth) is
  included.
- ALSA firmware/UCM profiles and Intel SOF firmware ship for
  laptop sound chips; `alsa-utils` (`alsamixer`, `aplay`) for
  diagnostics.
- The live and installed user are in the `audio` group.

## Camera

- **guvcview** is the camera app Markhor Settings launches
  (preview, photo/video capture, UVC controls). It was missing
  before this stage — the Settings camera control was dead.
- **v4l-utils** (`v4l2-ctl --list-devices`) for diagnostics.
- The user is in the `video` group. Camera access is not sandboxed
  per-app in this release; any app you run can open the camera.
  The hardware LED/shutter on your laptop is the reliable indicator.

## Codecs — what plays, and the legal line

Included, all from Debian's own archive (main component):

- ffmpeg (Markhor Player's backend) + `libavcodec-extra`
- GStreamer plugin sets: base, good, bad, ugly, libav, pipewire —
  the sets Firefox/GTK media and most Linux players use. In
  practice: H.264/H.265, VP9/AV1, AAC, MP3, FLAC, Opus, MKV/WebM/MP4
  containers all play.
- VA-API hardware decode drivers (Mesa + Intel media driver on
  amd64) where the GPU supports it.

Deliberately **not** included:

- **libdvdcss** — not in Debian, and bundling CSS decryption is a
  legal grey area. Commercial encrypted DVDs will not play out of
  the box. Unencrypted DVDs and files play fine.
- No third-party codec packs or PPAs. If a format does not play,
  it is almost certainly a DRM/licence restriction, not a missing
  download.

## Known limits

- HDMI/DisplayPort audio, USB headsets, Bluetooth headset mic
  quality and webcam quirks are untested on real hardware.
- Screen recording with audio depends on the app (PipeWire portal
  support in Markhor is partial); OBS is installable from the Store.
