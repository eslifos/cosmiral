# Uses the files already compiled by the release workflow (payload/linux-<arch> and payload/web).
FROM mcr.microsoft.com/dotnet/runtime-deps:10.0

ARG TARGETARCH

ENV JELLYFIN_DATA_DIR=/config \
    JELLYFIN_CACHE_DIR=/cache \
    JELLYFIN_LOG_DIR=/config/log \
    JELLYFIN_WEB_DIR=/opt/cosmiral/web \
    PATH=/opt/cosmiral/tools:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    MALLOC_TRIM_THRESHOLD_=131072 \
    MALLOC_ARENA_MAX=2 \
    DOTNET_GCConserveMemory=5 \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        ffmpeg \
        fonts-dejavu-core \
        libfontconfig1 \
        libfreetype6 \
        mkvtoolnix \
    && rm -rf /var/lib/apt/lists/* \
    && usermod -l cosmiral -d /config -s /usr/sbin/nologin -G video ubuntu \
    && groupmod -n cosmiral ubuntu \
    && mkdir -p /config /cache /media

COPY payload/linux-${TARGETARCH}/ /opt/cosmiral/
COPY payload/web/ /opt/cosmiral/web/
COPY entrypoint.sh /opt/cosmiral/entrypoint.sh

RUN chmod 755 /opt/cosmiral/server/jellyfin /opt/cosmiral/entrypoint.sh /opt/cosmiral/scripts/actualizar-web.sh \
    && chown -R cosmiral:cosmiral /config /cache /media /opt/cosmiral/tools

USER cosmiral

VOLUME ["/config", "/cache"]
EXPOSE 8096 8920

HEALTHCHECK --interval=30s --timeout=10s --start-period=2m --retries=3 \
    CMD curl -fsS http://localhost:8096/health || exit 1

ENTRYPOINT ["/opt/cosmiral/entrypoint.sh"]
