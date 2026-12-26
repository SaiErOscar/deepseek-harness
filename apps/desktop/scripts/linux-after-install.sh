#!/bin/sh
# Refresh desktop caches and place a launcher shortcut on each user's desktop.
set -u

DESKTOP_SOURCE="/usr/share/applications/deepseek-harness.desktop"
ICON_SOURCE="/usr/share/icons/hicolor/256x256/apps/deepseek-harness.png"
if [ ! -f "$ICON_SOURCE" ]; then
  ICON_SOURCE="/usr/share/icons/hicolor/512x512/apps/deepseek-harness.png"
fi

refresh_caches() {
  if command -v gtk-update-icon-cache >/dev/null 2>&1 && [ -d /usr/share/icons/hicolor ]; then
    gtk-update-icon-cache -q -t /usr/share/icons/hicolor >/dev/null 2>&1 || true
  fi
  if command -v update-desktop-database >/dev/null 2>&1 && [ -d /usr/share/applications ]; then
    update-desktop-database -q /usr/share/applications >/dev/null 2>&1 || true
  fi
}

create_desktop_shortcuts() {
  [ -f "$DESKTOP_SOURCE" ] || return 0
  getent passwd | while IFS=: read -r username _passwd uid gid _gecos home _shell; do
    case "$uid" in
      ''|*[!0-9]*) continue ;;
    esac
    [ "$uid" -ge 1000 ] || continue
    [ -n "$home" ] && [ -d "$home" ] || continue

    desktop_dir=""
    user_dirs="$home/.config/user-dirs.dirs"
    if [ -r "$user_dirs" ]; then
      raw_dir=$(sed -n 's/^[[:space:]]*XDG_DESKTOP_DIR="\(.*\)"[[:space:]]*$/\1/p' "$user_dirs" | head -n 1)
      if [ -n "$raw_dir" ]; then
        desktop_dir=$(printf '%s\n' "$raw_dir" | sed "s|^\\\$HOME|$home|")
      fi
    fi
    if [ -z "$desktop_dir" ] || [ ! -d "$desktop_dir" ]; then
      for candidate in "$home/桌面" "$home/Desktop"; do
        if [ -d "$candidate" ]; then
          desktop_dir="$candidate"
          break
        fi
      done
    fi
    [ -n "$desktop_dir" ] && [ -d "$desktop_dir" ] || continue

    target="$desktop_dir/DeepSeek Harness.desktop"
    cp -f "$DESKTOP_SOURCE" "$target" || continue
    if [ -f "$ICON_SOURCE" ]; then
      sed -i "s|^Icon=.*|Icon=$ICON_SOURCE|" "$target" || true
    fi
    chown "$uid:$gid" "$target" 2>/dev/null || true
    chmod 755 "$target" 2>/dev/null || true

    # Mark the launcher trusted for GNOME's desktop icons extension when a session is available.
    if command -v runuser >/dev/null 2>&1 && [ -d "/run/user/$uid" ]; then
      runuser -u "$username" -- env XDG_RUNTIME_DIR="/run/user/$uid" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
        gio set "$target" metadata::trusted true >/dev/null 2>&1 || true
    fi
  done
}

case "${1:-configure}" in
  configure|abort-upgrade|abort-remove|abort-deconfigure)
    refresh_caches
    create_desktop_shortcuts
    ;;
  *)
    refresh_caches
    ;;
esac

exit 0
