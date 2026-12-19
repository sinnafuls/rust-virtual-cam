# DeskCam

DeskCam turns one of your monitors into a webcam on Windows 10 and Windows 11. It adds a camera
named "DeskCam" that Discord, OBS, AMD Privacy View, browsers and other camera apps can pick.

It is written in Rust with no dependencies beyond the Windows APIs, runs in the tray, and is set up
with a small `config.ini`. It only captures the screen while an app is reading from the camera, so it
uses almost no CPU the rest of the time.

| | How the camera is added | Which apps see it |
|---|---|---|
| **Windows 11** (build 22000 or newer) | Windows' virtual camera API (`MFCreateVirtualCamera`); shows as "DeskCam (Windows Virtual Camera)" | Media Foundation, WinRT and DirectShow apps |
| **Windows 10** (1903 or newer, 64-bit) | DirectShow filters for 64- and 32-bit apps, plus a driverless software camera served by the Windows Camera Frame Server; shows as "DeskCam" | DirectShow, Media Foundation and WinRT apps, including AMD Privacy View and the Windows Camera app |

On Windows 10 the software camera lets apps find DeskCam through the same APIs they use for physical
cameras. Installing it needs administrator rights, but no kernel driver, purchased certificate, Test
Mode or Secure Boot changes. Some apps list both Windows 10 camera entries; both show the same
capture.

If something doesn't work, see [Troubleshooting](#troubleshooting) and then
[Debugging and reporting problems](#debugging-and-reporting-problems).

## Install

1. Download `DeskCam-Setup-x.y.z.exe` from the [latest release](https://github.com/sinnafuls/rust-virtual-cam/releases/latest).
2. Run it and accept the administrator prompt; registering a camera with Windows needs admin rights.
   - The installer isn't code-signed, so Windows may show "Windows protected your PC". Click
     **More info → Run anyway**.
   - Choose whether DeskCam starts when you sign in (recommended) and whether to add a desktop
     shortcut.
3. Leave **Start DeskCam now** ticked on the last page. DeskCam runs in the tray; the icon may be
   hidden behind the `^` arrow on the taskbar.
4. Pick the camera in your app: "DeskCam (Windows Virtual Camera)" on Windows 11, "DeskCam" on
   Windows 10. On Windows 10, restart apps that were already open.
   - Discord: **Settings → Voice & Video → Camera**
   - OBS: **Sources → + → Video Capture Device → DeskCam**

The installer chooses the camera registration for your Windows version. On Windows 10 it installs both
DirectShow filters and `deskcam_source.dll`, which registers the software camera for Media Foundation
and WinRT apps. If you installed an older release on Windows 10, run the new installer to add that
camera, then fully quit and reopen the apps that use it.

### Updating

Run the newer installer. It closes DeskCam (on Windows 10 it also asks to close apps using the camera),
updates it and keeps your settings.

### Uninstall

**Settings → Apps → Installed apps → DeskCam → Uninstall**, or *Add or remove programs*. This removes
the program, the camera and the autostart entry, and keeps your `config.ini`.

## Settings

Right-click the tray icon and choose **Open config**. Edit and save the file, then choose **Restart**
from the tray menu.

```ini
[camera]
monitor = primary   ; "primary" or a display number (see "Open log" for the list)
fps = 30            ; 1-240, or "monitor" to match the display's refresh rate
width = 1920        ; output size; the desktop is scaled to fit (black bars if needed)
height = 1080       ; even numbers, 320x180 up to 3840x2160
cursor = true       ; show the mouse cursor
name = DeskCam      ; camera name shown in apps (Windows 10: run install.ps1 again after changing it)
backend = auto      ; auto, mf (Windows 11 virtual camera) or dshow (DirectShow filter)
capture = auto      ; Windows 10: Desktop Duplication; Windows 11: Windows.Graphics.Capture
```

- Keep `fps = 30` for Discord. Discord sends video at 30 fps or less, but it still processes every
  frame it receives; at `fps = 144` it can load many CPU cores and make the whole PC stutter.
- To find a display number, choose **Open log** in the tray menu. The top of the log lists each display
  with its number, resolution and refresh rate.
- `backend = auto` uses the normal camera path for your Windows version. To test DirectShow alone on
  Windows 11, set `backend = dshow` and run `scripts\install.ps1 -Backend dshow`. Normal use doesn't
  need this.
- `capture = auto` uses Desktop Duplication on Windows 10, which avoids the yellow capture border, and
  falls back to Windows.Graphics.Capture if duplication is unavailable. Windows 11 uses
  Windows.Graphics.Capture. Set `wgc` or `duplication` to choose one yourself.

## Tray menu

| Item        | What it does                                          |
|-------------|-------------------------------------------------------|
| Open config | Opens `config.ini`                                    |
| Open log    | Opens `%LOCALAPPDATA%\DeskCam\deskcam.log`            |
| Restart     | Reloads settings and restarts the camera              |
| Exit        | Stops desktop capture and exits; removes the Windows 11 session camera |

The icon's tooltip shows the status: idle, streaming, or an error. From a terminal,
`deskcam.exe stop` closes a running instance.

On Windows 10 the camera entries stay installed until you uninstall; apps get black frames while
DeskCam isn't running.

## Troubleshooting

- **The camera doesn't show up in apps.** Check that DeskCam is running (tray icon), then restart the
  app. If the tooltip says the virtual camera failed to start, run `install.ps1` as Administrator
  again.
- **Windows 10: the camera doesn't show up in one app.** Upgrade with the current installer, then fully
  quit and reopen the app. Media Foundation and WinRT apps such as AMD Privacy View need the software
  camera from `deskcam_source.dll`; DirectShow apps need the 64- or 32-bit filter that matches them.
  The installer includes all of these.
- **The camera is black.** Open the log from the tray menu; it should say `capture started` while an
  app is using the camera. If you just changed settings, choose **Restart** in the tray menu.
- **"Access denied".** Install with the installer, or with `scripts\install.ps1` from a source build.
  Don't register the DLL from the `target` folder: Windows' camera service can't read files inside your
  user folder.
- **Windows 10: a yellow border appears around the screen while streaming.** That is
  Windows.Graphics.Capture's border, drawn on your screen and not in the video. `capture = auto`
  normally avoids it with Desktop Duplication; `capture = wgc`, or a fallback to it, shows it.
- **Windows 10: `install.ps1` says files are in use.** An app that used the camera still has the filter
  loaded. The installer works around this, but close those apps before uninstalling.
- **Checking that frames flow (source checkout, Windows 11 only).** `cargo run --release --example probe`
  opens the camera like an app, prints the resolution, measured fps and brightness, and saves a
  snapshot to `probe.bmp`.

## Debugging and reporting problems

Please [open a bug report](https://github.com/sinnafuls/rust-virtual-cam/issues/new?template=bug_report.yml).
A diagnostic report from your PC usually finds the cause much faster than a description, and takes a
few minutes to make. Nothing is uploaded automatically; you choose what to share.

### 1. Try the quick fixes

- Go through [Troubleshooting](#troubleshooting).
- Choose **Restart** from the DeskCam tray menu, then fully close and reopen the app that should see the
  camera. Discord keeps running in the tray: right-click its tray icon and choose **Quit Discord**.
- Make sure you have the [latest release](https://github.com/sinnafuls/rust-virtual-cam/releases/latest).

### 2. Run DeskCam Diagnostics

Before you start:

- Leave DeskCam running. If it won't start or keeps closing, run the diagnostics anyway.
- Leave the app with the problem open, ideally while it shows the problem (for example with DeskCam
  selected as its camera).
- Use your normal Windows account on the PC with the problem, and don't choose *Run as administrator*.

Start the tool from **Start menu → DeskCam Diagnostics**. The installer adds it as
`C:\Program Files\DeskCam\deskcam-diagnostics.exe`; `scripts\install.ps1` installs it there too.

Installs from older releases don't include it. In that case download
[DeskCam-Diagnostics.zip](https://github.com/sinnafuls/rust-virtual-cam/releases/latest/download/DeskCam-Diagnostics.zip),
right-click it, choose **Extract All**, and double-click `deskcam-diagnostics.exe` in the extracted
`DeskCam-Diagnostics` folder. Don't run it from inside the ZIP, and keep the `x86` folder next to it:
it checks what 32-bit apps see. Nothing needs to be installed. Like the installer, the tool isn't
code-signed; if Windows says "Windows protected your PC", click **More info → Run anyway**.

A console window lists each check as it runs. The tool briefly opens the DeskCam camera the way an app
would, so DeskCam may capture for a moment and Windows may draw its yellow border around the screen. It
saves no screenshots or video and changes no settings. When it prints **Report saved to:** and a path,
press Enter to close the window.

The report is a text file named `diagnostics-<numbers>.txt`, normally in `%LOCALAPPDATA%\DeskCam`
(paste that into the File Explorer address bar to open the folder).

### 3. Check the report before sharing it

GitHub issues are public. Open the report in Notepad and read it before attaching it. It contains your
Windows account name and SID, the PC's camera and device names, file and process paths, your DeskCam
settings and recent lines from the DeskCam log. Replace anything you don't want to share with
`<redacted>` rather than deleting whole sections. Keep the findings and error codes, redacting private
identifiers inside `[FAIL]` and `[WARN]` lines where needed.

### 4. Fill in the bug report

The [bug report form](https://github.com/sinnafuls/rust-virtual-cam/issues/new?template=bug_report.yml)
needs a free GitHub account. It asks for:

- **DeskCam version:** from **Settings → Apps → Installed apps → DeskCam**, or the
  `DeskCam x.y.z starting` line in the log.
- **Windows version:** press Win+R, type `winver`, press Enter, and copy the line that looks like
  *Version 24H2 (OS Build 26100.2033)*.
- **The app with the problem** and its version, for example *Discord 1.0.9170*, *OBS 31.0.2* or
  *Chrome 130*, and whether it is 32- or 64-bit if you know (Task Manager → Details → right-click a
  column header → Select columns → Platform).
- **Steps to reproduce**, what you expected, and what happened instead (no camera in the list, an error
  when opening it, black or frozen video, …).
- **Whether it ever worked**, and with which DeskCam version.
- **The report:** drag the `.txt` file onto the *Diagnostic report* box, or click the bar at the bottom
  of the box to pick it. GitHub uploads it and inserts a link. Paste the text only if attaching fails.

If the diagnostics tool won't start, is blocked, or closes without printing *Report saved to*, report
anyway. Write down the exact message from Windows, your antivirus or the console window (or attach a
screenshot), say whether you got the tool from the Start menu or the ZIP, and fill in the rest.

### What the report checks

This part is for whoever reads a report.

The report records the Windows build and edition; backend settings; running DeskCam, Discord and AMD
processes with their sessions and architectures; both COM/DirectShow registry views and per-user
overrides; installed DLL paths and architectures; Media Foundation availability; capture APIs, monitors
and D3D11 adapters; Frame Server services; camera and capture consent and policies; and the latest
DeskCam log.

It enumerates cameras through both DirectShow and Media Foundation. For the DirectShow backend it also
activates the DeskCam CLSID, builds a capture graph and counts delivered samples while checking the
shared-memory writer, so it can tell black fallback samples from published frames. Media Foundation
cameras are only enumerated, not opened: a matching friendly name isn't enough to be sure which camera
it would open. The 64-bit tool runs the `x86\deskcam-diagnostics.exe` helper to see the 32-bit registry
and DirectShow view.

Each check runs in a child process with a time limit, so a component that hangs or crashes doesn't lose
the rest of the report. Missing newer optional APIs are reported apart from required ones. The tool
doesn't register cameras, change privacy settings, install anything or upload data.

For scripted runs use `deskcam-diagnostics.exe --no-pause --out report.txt`; the output file must not
already exist. Exit code 0 means the report was collected, not that every check passed, so read the
`[FAIL]`, `[WARN]` and `[SKIP]` lines, the HRESULTs and each probe's exit code. On Windows 11 a missing
DirectShow registration can be normal. On Windows 10 the software camera should also appear in Media
Foundation enumeration; if it doesn't, check the media source registration and the Frame Server
service. Passing probes don't guarantee that a given app accepts the camera or allows it in its sandbox.

## Building from source

You need [Rust](https://rustup.rs/) (stable, `x86_64-pc-windows-msvc`) and
[Visual Studio Build Tools](https://visualstudio.microsoft.com/visual-cpp-build-tools/) with the
"Desktop development with C++" workload.

```powershell
git clone https://github.com/sinnafuls/rust-virtual-cam.git
cd rust-virtual-cam
cargo build --release
# 32-bit camera filter (32-bit apps on Windows 10) and the 32-bit diagnostics helper;
# scripts\install.ps1 and the installer need both:
rustup target add i686-pc-windows-msvc
cargo build --release --target i686-pc-windows-msvc -p deskcam-dshow -p deskcam-diagnostics
```

Install straight from the build in an Administrator PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install.ps1     # scripts\uninstall.ps1 to remove
```

Or build the installer with [Inno Setup 6](https://jrsoftware.org/isinfo.php):

```powershell
ISCC.exe /DAppVersion=0.1.3 installer\deskcam.iss   # writes target\installer\DeskCam-Setup-0.1.3.exe
```

To build the portable `DeskCam-Diagnostics.zip` (the 64-bit tool and its `x86` helper) on its own:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-diagnostics.ps1   # writes target\diagnostics\DeskCam-Diagnostics.zip
```

Pushing a `v*` tag builds a release through `.github/workflows/release.yml`.

## How it works

DeskCam has two parts: the app that captures the screen, and DLLs that camera apps talk to as if they
were a camera.

`deskcam.exe` runs in your session. When an app starts using the camera, it captures the monitor with
Windows.Graphics.Capture or Desktop Duplication, scales it and converts it to NV12 on the GPU, and
writes each frame to shared memory. It stops capturing when no app is reading frames.

On Windows 11, `deskcam.exe` registers the camera with `MFCreateVirtualCamera`. The Windows Camera
Frame Server loads `deskcam_source.dll`, a Media Foundation media source, which reads the newest frame
from shared memory and delivers it to apps.

On Windows 10 the installer registers `deskcam_dshow.dll` for DirectShow apps and `deskcam_source.dll`
for Media Foundation and WinRT apps. Registering the source creates `SWD\DeskCam\DeskCam0`, a camera
interface that points to the source's COM class through `CustomCaptureSourceClsid`; the Frame Server
loads the source in its own service. One capture and conversion pipeline in `deskcam.exe` fills both the
session-local DirectShow ring and the global Frame Server ring.

```
crates/
  deskcam/          tray app: config, screen capture, GPU conversion
  deskcam-source/   media source DLL loaded by Windows' camera service on Windows 10 and 11
  deskcam-dshow/    Windows 10: DirectShow capture filter DLL loaded by camera apps
  deskcam-diagnostics/ portable prerequisite, registration and camera-discovery reporter
  deskcam-proto/    shared-memory layout, format conversion and helpers shared by the crates
scripts/            install.ps1 / uninstall.ps1: install from a source build
installer/          deskcam.iss: the Inno Setup installer published in releases
```

The media source design follows [smourier/VCamSample](https://github.com/smourier/VCamSample) and
[bj-rn/VL.Video.VirtualCamera](https://github.com/bj-rn/VL.Video.VirtualCamera). The Windows 10 filter
was written from the DirectShow documentation, with OBS Studio's virtual camera as a reference for
behaviour; no OBS code is included.
