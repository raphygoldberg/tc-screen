#!/bin/bash
# Toras Chaim screen: hide the mouse arrow by giving the desktop an invisible cursor theme.
# Undo: bash hide-cursor.sh undo   (then it reboots)
set -e
ENVF="$HOME/.config/labwc/environment"
mkdir -p "$HOME/.config/labwc"
touch "$ENVF"
sed -i '/^XCURSOR_THEME=/d' "$ENVF"

if [ "$1" = "undo" ]; then
  gsettings reset org.gnome.desktop.interface cursor-theme 2>/dev/null || true
  echo "-- Cursor restored. Restarting in 10 seconds..."
  sleep 10; sudo reboot; exit 0
fi

python3 - <<'PY'
import os, struct
d = os.path.expanduser('~/.local/share/icons/tc-blank')
c = os.path.join(d, 'cursors')
os.makedirs(c, exist_ok=True)
open(os.path.join(d, 'index.theme'), 'w').write('[Icon Theme]\nName=tc-blank\nComment=Invisible cursor\n')
sizes = [16, 24, 32, 48, 64]; w = h = 8
n = len(sizes); first = 16 + 12 * n; chunk = 36 + 4 * w * h
data = b'Xcur' + struct.pack('<III', 16, 0x10000, n)
for i, s in enumerate(sizes):
    data += struct.pack('<III', 0xfffd0002, s, first + i * chunk)
for s in sizes:
    data += struct.pack('<9I', 36, 0xfffd0002, s, 1, w, h, 0, 0, 0) + b'\0' * (4 * w * h)
open(os.path.join(c, 'default'), 'wb').write(data)
names = """left_ptr arrow top_left_arrow pointer hand hand1 hand2 text xterm ibeam
wait watch progress left_ptr_watch half-busy crosshair cross move fleur grab grabbing
all-scroll not-allowed no-drop help question_arrow context-menu cell copy alias
col-resize row-resize ew-resize ns-resize nesw-resize nwse-resize sb_h_double_arrow
sb_v_double_arrow e-resize w-resize n-resize s-resize ne-resize nw-resize se-resize
sw-resize right_side left_side top_side bottom_side top_left_corner top_right_corner
bottom_left_corner bottom_right_corner size_hor size_ver size_bdiag size_fdiag
pirate X_cursor vertical-text zoom-in zoom-out dnd-none""".split()
for nm in names:
    p = os.path.join(c, nm)
    if os.path.lexists(p): os.remove(p)
    os.symlink('default', p)
PY

echo "XCURSOR_THEME=tc-blank" >> "$ENVF"
gsettings set org.gnome.desktop.interface cursor-theme tc-blank 2>/dev/null || true
echo "-- Cursor hidden. Restarting in 10 seconds..."
sleep 10
sudo reboot
