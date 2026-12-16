"""Workspace and MPRIS actions for the user's desktop."""
import json
import re
import subprocess as sp

NUMBERS = {"один": 1, "одну": 1, "два": 2, "две": 2, "три": 3, "четыре": 4,
           "пять": 5, "десять": 10, "пятнадцать": 15, "двадцать": 20,
           "тридцать": 30, "шестьдесят": 60}
DESTINATION = re.compile(
    r"\s+(?:в|во|на)\s+(?:(?:пространство|пространстве|рабочее пространство|рабочем пространстве)\s*)?"
    r"(первое|первом|первый|единицу|единице|второе|втором|второй|двойку|двойке|[1-9])"
    r"(?:\s+(?:пространство|пространстве|рабочее пространство|рабочем пространстве))?\s*$")


def destination(text):
    match = DESTINATION.search(text)
    if not match:
        return text, None
    value = match[1]
    slot = int(value) if value.isdigit() else (1 if value.startswith(("перв", "едини")) else 2)
    return text[:match.start()].strip(), slot


def hypr(expression):
    result = sp.run(["hyprctl", "dispatch", expression], capture_output=True, text=True, timeout=5)
    if result.returncode or "error" in result.stdout.lower():
        raise RuntimeError(result.stderr.strip() or result.stdout.strip())


def focus(slot):
    monitor = "HDMI-A-1" if slot == 1 else "DP-1"
    monitors = json.loads(sp.check_output(["hyprctl", "-j", "monitors"], text=True, timeout=3))
    if not any(item["name"] == monitor for item in monitors):
        raise RuntimeError(f"Монитор {monitor} недоступен")
    hypr(f'o.workspaces.focus({slot}, "{monitor}")')


def move_window(slot, name=""):
    clients = json.loads(sp.check_output(["hyprctl", "-j", "clients"], text=True, timeout=3))
    if name:
        aliases = {"ютуб": "youtube", "дискорд": "discord", "дс": "discord", "телеграм": "telegram",
                   "браузер": "opera", "стим": "steam", "терминал": "foot", "кодекс": "codex"}
        needle = aliases.get(name, name)
        matches = [w for w in clients if needle in (w["class"] + " " + w["title"]).lower()]
        if len(matches) != 1:
            raise ValueError("Уточните окно, сэр." if matches else "Окно не найдено, сэр.")
        address = matches[0]["address"]
    else:
        window = json.loads(sp.check_output(["hyprctl", "-j", "activewindow"], text=True, timeout=3))
        address = window.get("address", "")
    if not re.fullmatch(r"0x[0-9a-fA-F]+", address):
        raise ValueError("Нет активного окна, сэр.")
    focus(slot)
    # Resolve the destination through Omarchy, which assigns monitor-local IDs.
    workspace = json.loads(sp.check_output(["hyprctl", "-j", "activeworkspace"], text=True, timeout=3))["id"]
    hypr('hl.dsp.window.move({workspace="' + str(workspace) +
         '", window="address:' + address + '", follow=false})')
    return "Окно перенесено, сэр."


def number(text):
    return float(text.replace(",", ".")) if re.fullmatch(r"\d+(?:[.,]\d+)?", text) else NUMBERS.get(text)


def youtube(action, value):
    from gi.repository import Gio, GLib
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    names = bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus",
                          "org.freedesktop.DBus", "ListNames", None, None,
                          Gio.DBusCallFlags.NONE, 3000, None).unpack()[0]
    candidates = []
    for service in names:
        if not service.startswith("org.mpris.MediaPlayer2."):
            continue
        props = bus.call_sync(service, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties",
                              "GetAll", GLib.Variant("(s)", ("org.mpris.MediaPlayer2.Player",)),
                              None, Gio.DBusCallFlags.NONE, 3000, None).unpack()[0]
        metadata = props.get("Metadata", {})
        url = str(metadata.get("xesam:url", "")).lower()
        if "youtube.com" in url or "youtu.be" in url:
            candidates.append((service, props))
    if len(candidates) != 1:
        return "Откройте одно видео YouTube в браузере, сэр."
    service, props = candidates[0]
    if action == "seek":
        if not props.get("CanSeek", False):
            return "Этот браузер не разрешает перемотку через медиаплеер."
        bus.call_sync(service, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player",
                      "Seek", GLib.Variant("(x)", (int(value * 1000000),)), None,
                      Gio.DBusCallFlags.NONE, 3000, None)
    else:
        if not props.get("MinimumRate", 1) <= value <= props.get("MaximumRate", 1):
            return "Браузер не предоставляет такую скорость через медиаплеер."
        bus.call_sync(service, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "Set",
                      GLib.Variant("(ssv)", ("org.mpris.MediaPlayer2.Player", "Rate", GLib.Variant("d", value))),
                      None, Gio.DBusCallFlags.NONE, 3000, None)
        actual = bus.call_sync(service, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "Get",
                               GLib.Variant("(ss)", ("org.mpris.MediaPlayer2.Player", "Rate")), None,
                               Gio.DBusCallFlags.NONE, 3000, None).unpack()[0]
        if abs(actual-value) > .01:
            return "Браузер не применил скорость, сэр."
    return "Готово, сэр."
