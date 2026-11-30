#!/usr/bin/env bash
set -euo pipefail

export HOME="${HOME:-/app}"
export TZ="${TZ:-Asia/Shanghai}"
export LANG="${LANG:-zh_CN.UTF-8}"
export LC_ALL="${LC_ALL:-zh_CN.UTF-8}"
export NAPCAT_MAIN_PATH="${NAPCAT_MAIN_PATH:-/app/napcat/napcat.mjs}"
export LD_LIBRARY_PATH="${LD_LIBRARY_PATH:-/opt/QQ:/opt/QQ/resources/app:/opt/QQ/resources/app/sharp-lib}"
export LIBGL_ALWAYS_SOFTWARE="${LIBGL_ALWAYS_SOFTWARE:-1}"

WORKDIR="${NAPCAT_WORKDIR:-/app/napcat}"
mkdir -p "${WORKDIR}/config" "${WORKDIR}/logs" "${WORKDIR}/cache" "${WORKDIR}/plugins" "${HOME}/.config/QQ"

# Ensure stable machine-id for both OS and D-Bus
if [ ! -s /etc/machine-id ] && command -v dbus-uuidgen >/dev/null 2>&1; then
  dbus-uuidgen --ensure=/etc/machine-id
fi
if [ -s /etc/machine-id ]; then
  mkdir -p /var/lib/dbus
  cp -f /etc/machine-id /var/lib/dbus/machine-id
fi

# Start system D-Bus daemon when available
if command -v dbus-daemon >/dev/null 2>&1; then
  mkdir -p /run/dbus
  rm -f /run/dbus/pid /run/dbus/system_bus_socket
  dbus-daemon --system --fork || true
fi

# Ensure loader .cjs stays in sync if /app/napcat is bind-mounted in development
if [ -f /app/napcat/loadNapCat.js ] && [ ! -f /opt/QQ/resources/app/loadNapCat.cjs ]; then
  cp /app/napcat/loadNapCat.js /opt/QQ/resources/app/loadNapCat.cjs
fi

# Start Xvfb directly instead of xvfb-run so it never stalls on SIGUSR1 when run as PID 1
DISPLAY_NUM="${NAPCAT_DISPLAY:-1}"
rm -f "/tmp/.X${DISPLAY_NUM}-lock" "/tmp/.X11-unix/X${DISPLAY_NUM}"
Xvfb ":${DISPLAY_NUM}" -screen 0 1080x760x16 +extension RANDR -nolisten tcp >/dev/null 2>&1 &
XVFB_PID=$!
export DISPLAY=":${DISPLAY_NUM}"
trap 'kill "${XVFB_PID}" 2>/dev/null || true' EXIT

# Wait briefly for X11 socket to become ready
for _ in $(seq 1 30); do
  [ -S "/tmp/.X11-unix/X${DISPLAY_NUM}" ] && break
  sleep 0.1
done

QQ_ARGS=(--no-sandbox)
if [ -n "${ACCOUNT:-}" ]; then
  QQ_ARGS+=(-q "${ACCOUNT}")
fi

RUN_CMD=(/opt/QQ/qq "${QQ_ARGS[@]}")
if command -v dbus-run-session >/dev/null 2>&1; then
  RUN_CMD=(dbus-run-session -- "${RUN_CMD[@]}")
fi

TARGET_UID="${NAPCAT_UID:-0}"
TARGET_GID="${NAPCAT_GID:-0}"

export XDG_RUNTIME_DIR="/tmp/runtime-${TARGET_UID}"
mkdir -p "${XDG_RUNTIME_DIR}"
chmod 700 "${XDG_RUNTIME_DIR}"

if [ "${TARGET_UID}" != "0" ] || [ "${TARGET_GID}" != "0" ]; then
  if ! getent group "${TARGET_GID}" >/dev/null 2>&1; then
    groupadd -g "${TARGET_GID}" napcat
  fi
  if ! id -u "${TARGET_UID}" >/dev/null 2>&1; then
    useradd -u "${TARGET_UID}" -g "${TARGET_GID}" -d "${HOME}" -M -s /bin/bash napcat
  fi
  chown -R "${TARGET_UID}:${TARGET_GID}" "${XDG_RUNTIME_DIR}" "${WORKDIR}/config" "${WORKDIR}/logs" "${WORKDIR}/cache" "${WORKDIR}/plugins" "${HOME}/.config/QQ"
  exec gosu "${TARGET_UID}:${TARGET_GID}" "${RUN_CMD[@]}"
fi

exec "${RUN_CMD[@]}"
