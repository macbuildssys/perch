<picture>
  <source media="(prefers-color-scheme: dark)" srcset="logo/perch-logo-dark.svg">
  <img alt="Perch: a bird's-eye view of everything that's going on" src="logo/perch-logo.svg">
</picture>


# Perch

**A Dynamic Island-inspired desktop experience for KDE Plasma.**

Perch brings the idea behind Apple's Dynamic Island to the Linux desktop. It is a lightweight, adaptive activity indicator for KDE Plasma 6.6 on Wayland, sitting at the top of your screen and changing shape to reflect what is happening on your computer. From media playback and volume changes to notifications and ongoing activities, Perch keeps useful information within reach without taking you away from what you are doing.

[![A short tour of Perch: music, volume, a call from macbuildssys, a reply and connected devices](demo/perch-demo.gif)](demo/perch-demo.mp4)


## Features

- **Adaptive interface:** Expands, contracts and changes shape according to activity.
- **Activity awareness:** Surfaces supported media, notifications, calls and system events.
- **Custom positioning:** Move the island anywhere along the top of your screen.
- **File copies:** Progress, pause and cancel for files copied in Dolphin or on the desktop. Keep the progress on screen, or let copies run in the background.
- **Drives:** Mount, open and eject USB sticks and external disks from the island. While Plasma popups are hidden, Disks & Devices no longer opens by itself.
- **Volume control:** Scroll over the island to adjust volume.
- **Configurable behaviour:** Control activity sources, visibility, notification duration and fullscreen behaviour.
- **Privacy controls:** Choose how Perch behaves during screenshots, recordings and screen sharing.

## Requirements

- KDE Plasma 6.6 or newer
- Wayland session
- 64-bit (amd64) Ubuntu 26.04 based distribution, or Debian testing or unstable

Debian 13 (Trixie) comes with an older Plasma, so Perch does not run there.

Perch is designed specifically for KDE Plasma. On other desktop environments, such as GNOME, the island will remain hidden. Check your desktop environment with:

```
echo "$XDG_CURRENT_DESKTOP"
```

## Installation

Log in to a KDE Plasma Wayland session, then install the Debian package:

```
sudo apt install ./perch_*amd64.deb (# for example, sudo apt install ./perch_ubuntu-26.04_amd64.deb)
```

Restart Plasma Shell to load Perch:

```
systemctl --user restart plasma-plasmashell
```

## Usage

Scroll over the island to change the system volume. Its expanded panel closes when the pointer leaves it. Perch does not take keyboard focus away from the application you are using.
You can position the island anywhere along the top of your screen. Drag it horizontally to move it, for example, to avoid a window that occupies the same area. Perch remembers its position and snaps back to the centre when dropped near it.

## Settings

Open the system tray's expanded menu and select **Perch** to access its settings.

You can:

- Enable or disable individual activity sources.
- Choose how long notifications remain visible, or keep them until dismissed.
- Configure which notifications can appear over fullscreen applications. Initially, this is limited to urgent notifications.
- Hide Perch in selected applications.
- Enable an optional compact mode that reduces the island to a thin bar when a window is behind it.

## Screenshots and screen recordings

By default, Perch is included in screenshots and screen recordings as it appears on screen. When Spectacle starts, Perch temporarily holds its current appearance rather than shrinking. If there is nothing to display, the island is not rendered. You can disable capture visibility in the settings. In that mode, KWin excludes Perch from recordings and screen sharing. Perch also moves aside while Spectacle is open when taking screenshots. Other screenshot applications may still capture the island.

## Uninstallation

Remove Perch with:

```
sudo apt remove perch
```

Restart Plasma Shell:

```
systemctl --user restart plasma-plasmashell
```

## License

Distributed under the MIT License. See [LICENSE](LICENSE).
