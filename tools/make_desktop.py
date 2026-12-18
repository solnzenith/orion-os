"""Generates the .desktop files and file associations for Orion's own apps."""
import pathlib, sys
root = pathlib.Path(sys.argv[1]); d = root / "usr/share/applications"; d.mkdir(parents=True, exist_ok=True)
TEXT = "text/plain;text/markdown;application/json;text/x-python;text/x-shellscript;text/css;text/x-c;text/csv;application/xml;text/x-log;text/x-ini;application/x-yaml"
IMG = "image/png;image/jpeg;image/gif;image/webp;image/bmp;image/svg+xml;image/tiff;image/avif"
AV = "video/mp4;video/x-matroska;video/webm;video/quicktime;video/x-msvideo;video/mpeg;audio/mpeg;audio/flac;audio/ogg;audio/x-wav;audio/mp4;audio/aac;audio/x-vorbis+ogg"
PKG = "application/x-ms-dos-executable;application/x-msdownload;application/vnd.microsoft.portable-executable;application/x-msi;application/vnd.android.package-archive;application/vnd.debian.binary-package;application/x-deb;application/x-rpm;application/vnd.appimage;application/x-iso9660-appimage;application/vnd.flatpak.ref;application/vnd.flatpak;application/java-archive;application/x-java-archive;application/x-apple-diskimage"
apps = [  # id, name, exec, comment, categories, mime, keywords
    ("files", "Files", "orion-app files %f", "Browse your files", "System;FileManager;", "inode/directory", "explorer;finder;folders;documents"),
    ("settings", "Settings", "orion-app settings", "Wi-Fi, display, sound, apps and more", "Settings;", "", "control panel;preferences;wifi;bluetooth;wallpaper;display;sound"),
    ("store", "Store", "orion-app store", "Get apps", "System;PackageManager;", "x-scheme-handler/appstream", "app store;install;download;software;microsoft store"),
    ("terminal", "Terminal", "foot", "Command line", "System;TerminalEmulator;", "", "console;shell;cmd;powershell;command prompt"),
    ("notes", "Notes", "orion-app notes %f", "Write and edit text", "Utility;TextEditor;", TEXT, "notepad;text;editor"),
    ("calculator", "Calculator", "orion-app calculator", "Do sums", "Utility;Calculator;", "", "math;sum"),
    ("photos", "Photos", "orion-app photos %f", "Look at pictures", "Graphics;Viewer;", IMG, "images;pictures;viewer;gallery"),
    ("media", "Media Player", "mpv --player-operation-mode=pseudo-gui --wayland-app-id=orion-media %U", "Play music and video", "AudioVideo;Player;", AV, "music;video;movies;audio"),
    ("monitor", "Task Manager", "orion-app monitor", "See what's using your PC", "System;Monitor;", "", "processes;cpu;memory;ram;activity monitor"),
    ("clock", "Clock", "orion-app clock", "Timer, stopwatch and world clock", "Utility;Clock;", "", "timer;stopwatch;alarm;time"),
    ("paint", "Paint", "orion-app paint %f", "Draw and mark up pictures", "Graphics;", "", "draw;sketch"),
    ("snip", "Screenshot", "orion-snip", "Capture part of the screen", "Utility;", "", "snipping tool;capture;screen"),
    ("camera", "Camera", "orion-camera", "Take photos", "AudioVideo;", "", "webcam;photo"),
    ("windows", "C: Drive", "/usr/lib/orion/orion-windows", "Browse the C: drive", "System;", "", "exe;c drive"),
    ("android", "Android", "/usr/lib/orion/orion-android", "Open the Android home screen", "System;", "", "waydroid;apk;phone"),
    ("welcome", "Welcome", "orion-app welcome", "First steps with Orion", "System;", "", ""),
    ("install", "App Installer", "orion-app install %f", "Installs app files", "System;", PKG, ""),
]
wm = {"terminal": "foot"}
for i, name, ex, com, cat, mime, kw in apps:
    t = f"[Desktop Entry]\nType=Application\nName={name}\nComment={com}\nExec={ex}\nIcon=orion-{"logo" if i == "welcome" else i}\nCategories={cat}\nTerminal=false\nStartupWMClass={wm.get(i, 'orion-' + i)}\n"
    if mime: t += f"MimeType={mime};\n"
    if kw: t += f"Keywords={kw};\n"
    if i in ("install", "welcome", "android"): t += "NoDisplay=true\n"
    (d / f"orion-{i}.desktop").write_text(t, newline="\n")
out = ["[Default Applications]"]
for i, *_, mime, _kw in apps:
    out += [f"{m}=orion-{i}.desktop" for m in mime.split(";") if m]
out += [f"{m}=firefox-esr.desktop" for m in ("x-scheme-handler/http", "x-scheme-handler/https", "text/html", "application/pdf", "application/xhtml+xml")]
p = root / "etc/xdg/mimeapps.list"; p.parent.mkdir(parents=True, exist_ok=True); p.write_text("\n".join(out) + "\n", newline="\n")
print(len(apps), "launchers")
