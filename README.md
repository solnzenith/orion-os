# Orion OS

A light, easy Linux desktop for everyday PCs. A dock and top bar in familiar places, a Start menu that works like Windows 11's, and a Store full of Windows apps. Open an `.exe` and it installs.

## Try it

1. Download the ISO from the Releases page.
2. Write it to a USB drive of 4 GB or more with [Rufus](https://rufus.ie) or [balenaEtcher](https://etcher.balena.io). This erases the drive.
3. Restart, open your PC's boot menu (often F12, F9 or Esc) and pick the USB drive.
4. Look around. Nothing on the PC changes until you choose **Install Orion**.

| | Minimum | Comfortable |
| --- | --- | --- |
| Processor | 64-bit Intel or AMD, 2 cores | 4 threads |
| Memory | 2 GB | 4 GB, or 8 GB for several big apps at once |
| Disk | 16 GB | 40 GB |

## What opens

| File | How |
| --- | --- |
| `.exe` `.msi` | Wine. Most apps work. Games with kernel anti-cheat and apps that install drivers don't. |
| `.jar` | Java, which is downloaded the first time |
| `.deb` `.rpm` AppImage `.dmg` `.apk` | Not for Orion. It offers to look for the Windows version in the Store. |

Apps draw through the graphics chip with [DXVK](https://github.com/doitsujin/dxvk) (zlib licence) where the chip supports Vulkan 1.3 or newer. If an app's window stays empty, choose **Window looks wrong?** next to it in Settings > Apps.

## How it's built

- `core/` the small C++ plugin and app host
- `qml/` the design system and the shell's views
- `system/` files copied into the OS: shell, apps, installer engine, settings
- `wm/` the title bars for windows that don't draw their own
- `iso/` the Debian live-build recipe
- `tests/` boots the ISO in a VM, installs real apps and takes screenshots. They run only when started by hand from the Actions page
- `preview/` runs the interface on any PC without Linux

Debian 13, Wayfire, Quickshell, Wine and DXVK do the heavy lifting underneath.
