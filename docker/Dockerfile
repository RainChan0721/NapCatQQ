# syntax=docker/dockerfile:1.7

# ==============================================================================
# Stage 1: Build NapCat.Shell (WebUI + Shell + Builtin Plugin)
# ==============================================================================
FROM node:20-bookworm AS builder

ARG NAPCAT_VERSION=4.18.42
ENV NAPCAT_VERSION=${NAPCAT_VERSION}

RUN corepack enable && corepack prepare pnpm@9 --activate

WORKDIR /workspace

COPY package.json pnpm-lock.yaml pnpm-workspace.yaml tsconfig.base.json ./
COPY packages ./packages

RUN pnpm install --frozen-lockfile && \
    pnpm run build:webui && \
    pnpm run build:shell && \
    pnpm run build:plugin-builtin

RUN cd packages/napcat-shell/dist && \
    npm pkg delete devDependencies && \
    npm install --omit=dev --no-audit --no-fund && \
    rm -f package-lock.json

# ==============================================================================
# Stage 2: Runtime (Debian Bookworm + LinuxQQ 3.2.35-54395 + NapCat.Shell)
# ==============================================================================
FROM debian:bookworm-slim AS runtime

ARG TARGETARCH
ARG QQ_VERSION=3.2.35-54395
ARG QQ_DEB_URL_AMD64=https://qqdl.gtimg.cn/qqfile/QQNT/9.9.37/beta/816b3c79/linuxqq_3.2.35-54395_amd64.deb
ARG QQ_DEB_URL_ARM64=https://qqdl.gtimg.cn/qqfile/QQNT/9.9.37/beta/816b3c79/linuxqq_3.2.35-54395_arm64.deb

ENV DEBIAN_FRONTEND=noninteractive \
    TZ=Asia/Shanghai \
    LANG=zh_CN.UTF-8 \
    LC_ALL=zh_CN.UTF-8 \
    HOME=/app \
    NAPCAT_MAIN_PATH=/app/napcat/napcat.mjs \
    LD_LIBRARY_PATH=/opt/QQ:/opt/QQ/resources/app:/opt/QQ/resources/app/sharp-lib

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      dbus \
      dbus-x11 \
      dbus-user-session \
      ffmpeg \
      gosu \
      locales \
      procps \
      tini \
      tzdata \
      xvfb \
      xauth \
      libasound2 \
      libatk-bridge2.0-0 \
      libatk1.0-0 \
      libatspi2.0-0 \
      libcairo2 \
      libcups2 \
      libdbus-1-3 \
      libdrm2 \
      libexpat1 \
      libgbm1 \
      libglib2.0-0 \
      libgtk-3-0 \
      libkrb5-3 \
      libnspr4 \
      libnss3 \
      libpango-1.0-0 \
      libpangocairo-1.0-0 \
      libsecret-1-0 \
      libuuid1 \
      libx11-6 \
      libx11-xcb1 \
      libxcb1 \
      libxcomposite1 \
      libxdamage1 \
      libxext6 \
      libxfixes3 \
      libxkbcommon0 \
      libxrandr2 \
      libxss1 \
      libxtst6 \
      xdg-utils \
    && ln -snf "/usr/share/zoneinfo/${TZ}" /etc/localtime \
    && echo "${TZ}" > /etc/timezone \
    && sed -i 's/^# *zh_CN.UTF-8 UTF-8/zh_CN.UTF-8 UTF-8/' /etc/locale.gen \
    && sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen \
    && locale-gen \
    && case "${TARGETARCH}" in \
         amd64) QQ_URL="${QQ_DEB_URL_AMD64}" ;; \
         arm64) QQ_URL="${QQ_DEB_URL_ARM64}" ;; \
         *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
       esac \
    && curl -fSL --retry 3 --retry-delay 3 "${QQ_URL}" -o /tmp/linuxqq.deb \
    && (dpkg -i /tmp/linuxqq.deb || apt-get install -f -y --no-install-recommends) \
    && rm -f /tmp/linuxqq.deb \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --from=builder /workspace/packages/napcat-shell/dist /app/napcat
COPY docker/entrypoint.sh /app/entrypoint.sh

# Copy loader as .cjs into /opt/QQ/resources/app so Electron always executes it
# as CommonJS (avoiding /app/napcat/package.json "type": "module" conflict).
RUN sed -i 's/\r$//' /app/entrypoint.sh && \
    chmod +x /app/entrypoint.sh && \
    mkdir -p /app/napcat/config /app/napcat/logs /app/napcat/cache /app/napcat/plugins /app/.config/QQ && \
    cp /app/napcat/loadNapCat.js /opt/QQ/resources/app/loadNapCat.cjs && \
    cp -n /opt/QQ/resources/app/package.json /opt/QQ/resources/app/package.json.orig && \
    sed -i 's#"main": "[^"]*"#"main": "./loadNapCat.cjs"#' /opt/QQ/resources/app/package.json

EXPOSE 6099 3000 3001

VOLUME ["/app/napcat/config", "/app/.config/QQ", "/app/napcat/logs", "/app/napcat/plugins"]

ENTRYPOINT ["/usr/bin/tini", "--", "/app/entrypoint.sh"]
