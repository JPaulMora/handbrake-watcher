FROM jlesage/handbrake:latest

# Preserve upstream autovideoconverter before overlaying our wrapper.
RUN mv /etc/services.d/autovideoconverter/run /etc/services.d/autovideoconverter/run.upstream

COPY rootfs/ /

RUN chmod +x /etc/cont-init.d/54-map-watch-workflows.sh \
    && chmod +x /etc/services.d/autovideoconverter/run

ENV WATCH_ROOT=/watches \
    WATCH_PRESET_DELIMITER=__ \
    WATCH_MAX_FOLDERS=20
