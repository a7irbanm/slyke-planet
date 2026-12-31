# Slyke Planet - Civilization 1

**Creator and primary author** · [@om0906-lab](https://github.com/om0906-lab)

**[Watch A Dripleen Takes Flight](https://om0906-lab.github.io/slyke-planet/)** · [Open MP4](films/Dripleen.mp4) · 20 seconds · 1280 × 720 · 30 fps · stereo

In one continuous shot, a Dripleen fills up at an underground lake, flies through
a crack lined with crystals and waters the yellow plants just before nightfall.
Download the MP4 or play it locally with `open films/Dripleen.mp4` on macOS.

## Life on the planet

After the planet escaped its old star, the rocky Ringles became **Dripleens**.
These bumpy, translucent flying ovals turn from pink and yellow to red as they
fill with water. They keep the surface wet for the Slykes and clear blocked
cracks so golden seeds can rise.

**Slykes** glow green when low on UV light and purple when fully charged.
Three-layered **Hard Slykes** explore the cracks, carrying golden seeds from
the hot core to the yellow plants. Airy **Craysers** form from plant liquids
and underground liquids, then collect crystals. High above them, **Storm Rays**
warn of approaching storms.

The [illustrated map](assets/planet-map.png) shows the route from the core to
the surface. It preserves an earlier teardrop design for Dripleens. The final
film gives them their rounded, bumpy shape.

## Render on macOS

Install the Xcode Command Line Tools (`xcode-select --install`) for Apple
Clang and the macOS frameworks. Use FFmpeg with libx264 and AAC support.
With Homebrew, run `brew install ffmpeg`. To use a specific FFmpeg executable,
set `FFMPEG` to its full path.

Run these commands from the repository root. Each writes a new MP4 in
`build/` and leaves the originals in `films/` untouched.

| Film | Command | Renderer and score in [src](src/) |
| --- | --- | --- |
| [A Dripleen Takes Flight](films/Dripleen.mp4) · 20 s | `./render.sh` | `daylong.mm`, `slyke.inc`, `twenty.cpp` |
| [First iteration](films/Day.mp4) · 8 s | `./render.sh Day` | `frames.mm`, `score.cpp` |
| [Second iteration](films/Day2.mp4) · 8 s | `./render.sh Day2` | `new.mm`, `anatomy.inc`, `score.cpp` |

The Objective-C++ renderers draw over the [four background panels](assets/set.png)
using Core Graphics. The C++ scores synthesize stereo audio at 48 kHz.
FFmpeg combines the frames and audio into H.264/AAC video. Encoded bytes
can vary with the macOS and FFmpeg versions.
