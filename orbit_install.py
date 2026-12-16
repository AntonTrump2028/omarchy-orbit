"""Build the user's full-bar plugin from the installed Omarchy widget host."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import time
from tempfile import TemporaryDirectory
from datetime import datetime

SOURCE = Path(__file__).resolve().with_name("orbit")
BASE = Path("/usr/share/omarchy/shell/plugins/bar")
CONFIG = Path.home() / ".config/omarchy"
PLUGIN = "kharabar.orbit"


def build(target):
    # Keep Omarchy's own layout, popup, drag, widget and IPC implementations.
    # Refuse to replace an installed version if the packaged interfaces changed.
    src = (BASE / "Bar.qml").read_text()

    def edit(old, new):
        nonlocal src
        if src.count(old) != 1:
            raise RuntimeError(f"Omarchy bar changed. Check {old!r} before installing.")
        src = src.replace(old, new)

    edit("readonly property int barSize: vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal",
         """readonly property int barSize: position === "top"
    ? Math.max(Style.space(34), Style.bar.sizeHorizontal)
    : vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal""")
    edit('setRequestedTransparency(look === "none")',
         'setRequestedTransparency(position !== "top" && look === "none")')
    edit("property color themeForeground: Commons.Color.bar.text",
         'property color themeForeground: position === "top" ? "#f5efea" : Commons.Color.bar.text')
    # Keep the header height for widget layout and popup anchors only.
    # Orbit occupies the top layer without pushing tiled windows down.
    edit("exclusiveZone: surfaceThickness",
         "exclusiveZone: islandMode ? 0 : surfaceThickness")
    edit('implicitHeight: surfaceVertical ? 0 : surfaceThickness',
         'implicitHeight: surfaceVertical ? 0 : surfaceThickness + (islandMode ? island.extra : 0)')
    edit('if (span === barWindow.surfaceThickness && barWindow.settleFrames >= 1)',
         '''const expected = barWindow.surfaceThickness + (barWindow.islandMode ? island.extra : 0)
          if (span === expected && barWindow.settleFrames >= 1)''')
    edit('tooltipWindow.anchor.rect.y = Math.round(point.y)',
         '''const overlapsDeck = barWindow.islandMode && island.showDeck &&
            point.x < (barWindow.width + island.deckWidth) / 2 &&
            point.x + popupWidth > (barWindow.width - island.deckWidth) / 2
          tooltipWindow.anchor.rect.y = Math.round(overlapsDeck ? barWindow.thickness + island.deckHeight + 5 : point.y)''')
    edit('mask: underFullscreen && !dragActive ? noInputRegion : null',
         '''readonly property bool islandMode: surfaceEdge === "top" && root.position === "top"
    mask: (underFullscreen && !dragActive) || root.barHidden || root.sessionLocked ? noInputRegion
          : islandMode ? islandInput : null

    Region {
      id: islandInput
      x: Math.round((barWindow.width - width) / 2)
      width: Math.ceil(island.span)
      height: barWindow.surfaceThickness
      Region {
        x: Math.round((barWindow.width - width) / 2)
        y: barWindow.surfaceThickness
        width: island.deckWidth
        height: island.showDeck ? Math.ceil(island.front) : 0
      }
    }

    Island {
      id: island
      anchors.fill: parent
      bar: root
      surface: barWindow
      visible: barWindow.islandMode && !root.barHidden && !barWindow.underFullscreen && !root.sessionLocked
      headerHeight: barWindow.surfaceThickness
    }''')
    edit('opacity: barWindow.settle === "" && !barWindow.resizeDue ? 1 : 0',
         '''opacity: barWindow.settle !== "" || barWindow.resizeDue ? 0
        : barWindow.islandMode ? island.widgetsOpacity : 1
      enabled: !barWindow.islandMode || island.widgetsOpacity > 0.6''')
    edit('color: root.transparent ? "transparent" : (root.glassy ? root.glassBackground : root.background)',
         'color: barWindow.islandMode || root.transparent ? "transparent" : (root.glassy ? root.glassBackground : root.background)')
    edit('visible: opacity > 0 && (root.transparent || root.glassy)',
         'visible: !barWindow.islandMode && opacity > 0 && (root.transparent || root.glassy)')
    edit('anchors.leftMargin: Style.space(8)\n          anchors.verticalCenter: parent.verticalCenter\n        }\n\n        RightModules',
         '''anchors.leftMargin: barWindow.islandMode ? island.inset : Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
        }

        RightModules''')
    edit('id: rightModules\n          anchors.right: parent.right\n          anchors.rightMargin: Style.space(8)',
         '''id: rightModules
          anchors.right: parent.right
          anchors.rightMargin: barWindow.islandMode ? island.inset : Style.space(8)''')
    edit("columnSpacing: 0\n\n    Repeater {\n      // Keyed rows",
         'columnSpacing: root.position === "top" ? Style.space(4) : 0\n\n    Repeater {\n      // Keyed rows')
    shutil.copytree(SOURCE, target, dirs_exist_ok=True)
    shutil.copyfile(BASE / "BarModel.js", target / "BarModel.js")
    (target / "Bar.qml").write_text(src)
    subprocess.run(["omarchy", "plugin", "validate", str(target)], check=True)


def install():
    target = CONFIG / "plugins" / PLUGIN
    shell = CONFIG / "shell.json"
    backup = CONFIG / "backups" / ("orbit-" + datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
    with TemporaryDirectory(dir=CONFIG) as temp:
        stage = Path(temp) / PLUGIN
        build(stage)
        original = shell.read_text()
        config = json.loads(original)
        bar = config["bar"]
        layout = bar["layout"]
        # The new full bar draws its own collapsed clock. Keep the real clock
        # widget in the expanded row so its calendar and shortcuts still work.
        center = [item for item in layout["center"] if item.get("id") != "kharabar.island"]
        if not any(item.get("id") == "omarchy.clock" for item in center):
            center.insert(0, {"id": "omarchy.clock", "format": "ddd, d MMM   HH:mm"})
        layout["center"] = center
        bar.update(id=PLUGIN, position="top")
        backup.mkdir(parents=True)
        shutil.copy2(shell, backup / "shell.json")
        if target.exists():
            if not (target / "Island.qml").is_file() or target.is_symlink():
                raise RuntimeError("Unexpected plugin directory")
            target.rename(backup / PLUGIN)
        try:
            stage.rename(target)
            if original != shell.read_text():
                raise RuntimeError("shell.json changed during installation")
            new = Path(temp) / "shell.json"
            new.write_text(json.dumps(config, ensure_ascii=False, indent=2) + "\n")
            new.chmod(0o600)
            os.replace(new, shell)
        except Exception:
            if target.exists():
                target.rename(stage)
            if (backup / PLUGIN).exists():
                (backup / PLUGIN).rename(target)
            raise
    print("Backup", backup)
    if os.getenv("HYPRLAND_INSTANCE_SIGNATURE") and shutil.which("omarchy-shell"):
        # A first scan can coincide with the layout switch. Rebuild stale
        # widget registrations only if the expected clock never appeared.
        for attempt in range(2):
            for _ in range(10):
                time.sleep(0.35)
                try:
                    result = subprocess.run(["omarchy-shell", "shell", "debugBarGeometry"],
                                            capture_output=True, timeout=3, check=True)
                    if any(w["id"] == "omarchy.clock" and w["width"] > 0
                           for w in json.loads(result.stdout)):
                        return
                except (ValueError, subprocess.SubprocessError):
                    break
            if attempt == 0:
                subprocess.run(["omarchy-shell", "shell", "reloadPlugins"], check=True, timeout=8)
        raise RuntimeError("The live clock did not load. Check the Omarchy shell log.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--build", type=Path)
    args = parser.parse_args()
    if args.build:
        build(args.build)
    else:
        install()
