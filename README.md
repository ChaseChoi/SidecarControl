# SidecarControl

A native macOS app for managing Apple Sidecar connections in a simple graphical interface. It is a GUI rewrite of [SidecarLauncher](https://github.com/Ocasio-J/SidecarLauncher).

Built for **headless Macs**: when your Mac boots without a monitor attached, SidecarControl creates a virtual display so Screen Sharing and Sidecar always have a screen to draw on, and optionally connects your iPad automatically.

## What it does

- Lists reachable Sidecar devices and connects or disconnects them with one click.
- Supports **Wireless** and **Wired** connections (Wired is experimental and needs the cable attached for the whole session).
- Creates a **virtual display** while no monitor is attached, and removes it when a monitor is plugged in.
- Lets you choose the virtual display's resolution (1280×720 to 3840×2160) and HiDPI (Retina) setting in Settings.
- **Auto Connect**: when the Mac starts without a monitor, connects the device selected in Settings over Wireless or Wired.
- Plays an optional **Launch Sound** when the app starts — a useful cue that you've reached the desktop when logging in blind with no monitor attached.

## Requirements

- macOS 27.3 or later.
- Xcode 27.3 or later.
- An iPad with Sidecar enabled and paired to the Mac (for Auto Connect, the iPad should be trusted and available).

Tested on macOS 27.3.1 with iPadOS 27.3.1.

## Starting headless

"Headless" means running the Mac with no monitor attached. SidecarControl must stay running for the virtual display and Auto Connect to work, so launch it at login and configure it once while a monitor is attached.

### One-time setup (with a monitor attached)

1. Build and run SidecarControl, then connect to your iPad once to confirm Sidecar works. Pick a **Launch Sound** in the main window so you can hear when the desktop is ready.
2. Open **Settings** (⌘,):
   - Under **Auto Connect**, turn it on, choose the iPad, and pick **Connect Via** Wireless or Wired.
   - Choose the **Resolution** and whether **HiDPI (Retina)** is enabled. The status will show *Idle — monitor attached*; this is expected.
3. Add SidecarControl to your login items:
   - System Settings → **General** → **Login Items** → add SidecarControl under **Open at Login**.
4. Make sure the Mac does not sleep when unattended (System Settings → **Energy** / `pmset`).
5. Make sure the iPad is unlocked/available with Wi-Fi and Bluetooth on, and Sidecar is allowed on it.

### Booting without a monitor

1. Shut down or restart the Mac with the monitor disconnected.
2. Log in — SidecarControl starts automatically, and you'll hear your Launch Sound once the desktop is ready — handy for confirming your password worked when you can't see the login screen.
3. With no monitor attached, it creates the virtual display — Settings shows *Active — no monitor attached* — and Screen Sharing gets a screen at your configured resolution.
4. After 5 seconds, Auto Connect tries to connect the selected iPad using the chosen connection type, up to 5 attempts, 5 seconds apart. With Wired, the iPad can be plugged in after launch as long as it appears before the attempts run out.
5. Plugging in a monitor stops the virtual display; unplugging it starts it again. Auto Connect only runs once per launch.

Notes:
- Quitting SidecarControl removes the virtual display.

## Troubleshooting

If Auto Connect doesn't connect, run this in Terminal and look for the **AutoConnect** and **HeadlessDisplay** messages:

```
log stream --predicate 'subsystem == "com.chasechoi.SidecarControl"'
```

## Disclaimer

SidecarControl uses undocumented system features to control Sidecar and create the virtual screen. It is for personal use, is not on the App Store, and may break with macOS updates. Use at your own risk.

## License

MIT — see [LICENSE](LICENSE).
