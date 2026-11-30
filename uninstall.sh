#!/system/bin/sh
pkill -f 'penbtnd' 2>/dev/null
rm -rf /data/adb/pen-buttons
rm -f /data/local/tmp/pen_buttons.log /data/local/tmp/pen_buttons.log.1
