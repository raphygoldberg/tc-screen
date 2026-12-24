#!/bin/bash
# Toras Chaim shul screen: one-off setup for the Raspberry Pi.
# Run with:  curl -sL https://raphygoldberg.github.io/tc-screen/setup.sh | bash
URL="https://raphygoldberg.github.io/tc-screen/"
echo "== Setting up the Toras Chaim screen =="

echo "0. Web browser (installing if needed, can take a few minutes)"
if ! command -v chromium >/dev/null && ! command -v chromium-browser >/dev/null; then
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq chromium || sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq chromium-browser
fi
command -v chromium >/dev/null || command -v chromium-browser >/dev/null || { echo "!! Could not install the browser. Stopping here, nothing restarted."; exit 1; }

echo "1. Slideshow opens full screen at start-up"
cat > "$HOME/kiosk.sh" <<EOF
#!/bin/bash
exec 9>/tmp/tc-kiosk.lock
flock -n 9 || exit 0
echo "\$(date) kiosk start" >> \$HOME/kiosk.log
B=\$(command -v chromium || command -v chromium-browser)
sleep 5
while true; do
  "\$B" --kiosk --noerrdialogs --disable-infobars --no-first-run \\
    --disable-session-crashed-bubble --disable-features=Translate \\
    --check-for-update-interval=31536000 --password-store=basic --incognito "$URL" >> \$HOME/kiosk.log 2>&1
  sleep 5
done
EOF
chmod +x "$HOME/kiosk.sh"
mkdir -p "$HOME/.config/labwc"
echo "$HOME/kiosk.sh &" > "$HOME/.config/labwc/autostart"
mkdir -p "$HOME/.config/lxsession/LXDE-pi"
printf '@xset s off\n@xset -dpms\n@%s\n' "$HOME/kiosk.sh" > "$HOME/.config/lxsession/LXDE-pi/autostart"
mkdir -p "$HOME/.config/autostart"
printf '[Desktop Entry]\nType=Application\nName=Toras Chaim screen\nExec=%s\nX-GNOME-Autostart-enabled=true\n' "$HOME/kiosk.sh" > "$HOME/.config/autostart/tc-screen.desktop"

echo "2. Screen never blanks"
sudo raspi-config nonint do_blanking 1 || true

echo "3. Standard 1080p picture, even if the TV doesn't identify itself"
CMD=/boot/firmware/cmdline.txt
[ -f "$CMD" ] || CMD=/boot/cmdline.txt
grep -q "video=HDMI-A-1" "$CMD" || sudo sed -i '1 s/$/ video=HDMI-A-1:1920x1080@60D/' "$CMD"

echo "4. Tell the Pi the power supply can give 5A"
if command -v rpi-eeprom-config >/dev/null; then
  sudo rpi-eeprom-config > /tmp/bootconf.txt 2>/dev/null || true
  grep -q "^PSU_MAX_CURRENT" /tmp/bootconf.txt || echo "PSU_MAX_CURRENT=5000" >> /tmp/bootconf.txt
  sudo rpi-eeprom-config --apply /tmp/bootconf.txt >/dev/null 2>&1 || echo "   (skipped: couldn't update the power setting)"
fi

echo "5. Restart every night at 04:00"
( sudo crontab -l 2>/dev/null | grep -v "shutdown -r" ; echo "0 4 * * * /sbin/shutdown -r now" ) | sudo crontab -

echo "6. Make the TV switch to the Pi (HDMI-CEC)"
command -v cec-ctl >/dev/null || sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq v4l-utils
cat > "$HOME/tc-cec.sh" <<'CECEOF'
#!/bin/bash
# $1 = "wake" also asks the TV to turn on; otherwise it only asks the TV to switch to the Pi's input.
for d in /dev/cec0 /dev/cec1; do
  [ -e "$d" ] || continue
  cec-ctl -d "$d" --playback -o TorasChaim >/dev/null 2>&1
  pa=$(cec-ctl -d "$d" 2>/dev/null | awk '/Physical Address/{print $NF; exit}')
  if [ -z "$pa" ] || [ "$pa" = "f.f.f.f" ]; then continue; fi
  [ "$1" = "wake" ] && cec-ctl -d "$d" --to 0 --image-view-on >/dev/null 2>&1
  cec-ctl -d "$d" --to 0 --active-source phys-addr="$pa" >/dev/null 2>&1
done
CECEOF
chmod +x "$HOME/tc-cec.sh"
( crontab -l 2>/dev/null | grep -v tc-cec.sh ; echo "@reboot sleep 40 && $HOME/tc-cec.sh wake" ; echo "*/5 * * * * $HOME/tc-cec.sh" ) | crontab -
"$HOME/tc-cec.sh" wake

echo "-- Check: desktop=$(pgrep -l -x 'labwc|wayfire|Xorg' | awk '{print $2}' | tr '\n' ' ') browser=$(command -v chromium || command -v chromium-browser || echo MISSING)"
echo "== All done. Restarting in 10 seconds =="
sleep 10
sudo reboot
