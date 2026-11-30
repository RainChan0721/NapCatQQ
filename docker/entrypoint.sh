#!/usr/bin/env bash
set -euo pipefail

export HOME="${HOME:-/app}"
export NAPCAT_MAIN_PATH="${NAPCAT_MAIN_PATH:-/app/napcat/napcat.mjs}"
export LD_LIBRARY_PATH="${LD_LIBRARY_PATH:-/opt/QQ:/opt/QQ/resources/app:/opt/QQ/resources/app/sharp-lib}"

WORKDIR="${NAPCAT_WORKDIR:-/app/napcat}"
mkdir -p "${WORKDIR}/config" "${WORKDIR}/logs" "${WORKDIR}/cache" "${WORKDIR}/plugins" "${HOME}/.config/QQ"

# Ensure loader .cjs stays in sync if /app/napcat is bind-mounted in development
if [ -f /app/napcat/loadNapCat.js ] && [ ! -f /opt/QQ/resources/app/loadNapCat.cjs ]; then
  cp /app/napcat/loadNapCat.js /opt/QQ/resources/app/loadNapCat.cjs
fi

QQ_ARGS=(--no-sandbox)
if [ -n "${ACCOUNT:-}" ]; then
  QQ_ARGS+=(-q "${ACCOUNT}")
fi

TARGET_UID="${NAPCAT_UID:-0}"
TARGET_GID="${NAPCAT_GID:-0}"

if [ "${TARGET_UID}" != "0" ] || [ "${TARGET_GID}" != "0" ]; then
  if ! getent group "${TARGET_GID}" >/dev/null 2>&1; then
    groupadd -g "${TARGET_GID}" napcat
  fi
  if ! id -u "${TARGET_UID}" >/dev/null 2>&1; then
    useradd -u "${TARGET_UID}" -g "${TARGET_GID}" -d "${HOME}" -M -s /bin/bash napcat
  fi
  chown -R "${TARGET_UID}:${TARGET_GID}" "${WORKDIR}/config" "${WORKDIR}/logs" "${WORKDIR}/cache" "${WORKDIR}/plugins" "${HOME}/.config/QQ"
  exec gosu "${TARGET_UID}:${TARGET_GID}" xvfb-run -a /opt/QQ/qq "${QQ_ARGS[@]}"
fi

exec xvfb-run -a /opt/QQ/qq "${QQ_ARGS[@]}"
