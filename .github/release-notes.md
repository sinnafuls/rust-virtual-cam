## Security and reliability fixes

- Other users' processes can no longer read the shared desktop frames, and old frames are wiped
  when the camera stops instead of staying in memory.
- The installer now checks that the camera was registered. If registration fails it rolls back,
  says so and exits with code 1, instead of finishing with no camera.
- The installer and `install.ps1` refuse ARM64 Windows, where the x64 camera can't load.
- `install.ps1` ignores a camera name in `config.ini` that could break the elevated `regsvr32`
  command line, and uses "DeskCam" instead.
- DeskCam retries startup when it starts at sign-in before the display or GPU is ready, picks the
  monitor again after capture fails, and restarts capture after a GPU driver reset instead of
  showing a frozen image.
- The tray tooltip goes back to idle after an error once no app is using the camera.
- On Windows 10, a camera app no longer crashes if the DeskCam filter can't start its delivery thread;
  the app gets an error instead.

## Install

1. Download **DeskCam-Setup-*.exe** below and run it. Accept the administrator prompt.
   Windows may say "Windows protected your PC" because the installer isn't code-signed: click
   **More info → Run anyway**.
2. Pick whether DeskCam starts when you sign in and whether to add a desktop shortcut.
3. In Discord, OBS or your browser, choose the **DeskCam** camera.

Supports Windows 11 and 64-bit Windows 10 version 1903 (build 18362) or newer. The installer selects
the registrations for your Windows version. Some apps may list both Windows 10 camera paths.

Settings: right-click the tray icon → **Open config**. For Discord, keep `fps = 30`.

To update, run the newer installer. To remove: Settings → Apps → DeskCam → Uninstall.

## Something not working?

Create a diagnostic report and [open a bug report](https://github.com/sinnafuls/rust-virtual-cam/issues/new?template=bug_report.yml).

- **Installed with this release:** Start menu → **DeskCam Diagnostics**.
- **Installed from an older release:** download **DeskCam-Diagnostics.zip** below, extract all files
  and run **deskcam-diagnostics.exe** from the extracted folder (keep the `x86` folder beside it).

Run it as your normal user, not as administrator, while DeskCam and the affected app are running. It
saves a text report (the window shows where) and changes no settings. It briefly opens the camera,
which can show Windows' yellow capture border, but saves no screenshots or video and uploads nothing.
Passing diagnostic checks does not guarantee that every app will accept a camera. On Windows 10,
the software camera should appear in Media Foundation enumeration as well as the DirectShow filter.
The report contains your account name, device names, paths and log lines: review it before attaching
it to the issue. If the tool won't run, open the issue anyway with the exact error message or a
screenshot. Full steps: [Debugging and reporting problems](https://github.com/sinnafuls/rust-virtual-cam#debugging-and-reporting-problems).
