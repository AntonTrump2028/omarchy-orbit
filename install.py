"""Install the island and session integrations, preserving existing preferences."""
import shutil
from datetime import datetime
from pathlib import Path
from orbit_install import install as install_orbit

HERE = Path(__file__).resolve().parent
HOME = Path.home()
CONFIG = HOME / ".config"
STAMP = datetime.now().strftime("%Y%m%d-%H%M%S")
OLD_PROJECT = str(HOME / "Work" / "shmul-assistant")


def backup(path):
    if path.exists():
        shutil.copy2(path, path.with_name(path.name + ".bak.shmuli-" + STAMP))


install_orbit()

bindings_path = CONFIG / "hypr/bindings.lua"
backup(bindings_path)
bindings = bindings_path.read_text()
bindings = bindings.replace(
    "systemctl --user is-active --quiet shmul-assistant.service && systemctl --user stop shmul-assistant.service || systemctl --user start shmul-assistant.service",
    "systemctl --user is-active --quiet shmuli.service && systemctl --user stop shmuli.service || systemctl --user start shmuli.service",
)
bindings = bindings.replace(
    f'o.bind("SUPER + CTRL + M", "DP-1 left of primary monitor", "{OLD_PROJECT}/scripts/monitor-layout")',
    '-- Monitor layout is managed by Omarchy. The previous helper no longer exists.',
)
marker = "-- Шмули: global shortcuts for fixed display workspaces."
if marker not in bindings:
    bindings += f'''\n{marker}
-- Omarchy gives DP-1 its own block: slot 2 has internal ID 12.
-- The main monitor keeps its current workspace when focus goes to DP-1.
o.rebind("SUPER + code:10", "Main monitor workspace 1", o.workspaces.focus(1, "HDMI-A-1"))
o.rebind("SUPER + code:11", "Second monitor workspace 2", o.workspaces.focus(2, "DP-1"))
'''
bindings = bindings.replace(
    'o.workspaces.focus(1, "DP-1"))',
    'o.workspaces.focus(2, "DP-1"))',
)
bindings = bindings.replace('its first workspace has internal ID 11.', 'slot 2 has internal ID 12.')
text_binding = f'o.bind("SUPER + ALT + H", "Ask Шмули", "foot python3 {HERE / "assistant.py"} --text")'
if text_binding not in bindings:
    bindings += "\n" + text_binding + "\n"
bindings_path.write_text(bindings)

hyprland_path = CONFIG / "hypr/hyprland.lua"
hyprland = hyprland_path.read_text()
rule = 'hl.workspace_rule({ workspace = "12", monitor = "DP-1", default = true, persistent = true })'
updated_hyprland = hyprland.replace(
    'hl.workspace_rule({ workspace = "12", monitor = "DP-1", default = true })', rule
)
if rule not in updated_hyprland:
    updated_hyprland += "\n-- Omarchy numbers each monitor in blocks of ten; DP-1 slot 2 is workspace 12.\n" + rule + "\n"
if updated_hyprland != hyprland:
    backup(hyprland_path)
    hyprland_path.write_text(updated_hyprland)

autostart_path = CONFIG / "hypr/autostart.lua"
autostart = autostart_path.read_text()
stale = f'o.launch_on_start("{OLD_PROJECT}/scripts/monitor-layout")\n'
if stale in autostart:
    backup(autostart_path)
    autostart_path.write_text(autostart.replace(stale, ""))

service = CONFIG / "systemd/user/shmuli-ollama.service"
service.parent.mkdir(parents=True, exist_ok=True)
backup(service)
shutil.copy2(HERE / "ollama.service", service)
print("Installed plugin, bar layout, bindings and Ollama user service")
