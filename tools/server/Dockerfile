# The game server: no screen, no sound, no graphics card. server.x86_64 (and server.pck when it is not inside) come from the
# "Linux Server" export and lie beside this file.
FROM debian:13-slim
RUN useradd --create-home --uid 10001 game && mkdir -p /desk && chown game:game /desk
WORKDIR /game
COPY server.* run.sh ./
RUN chmod 755 server.x86_64 run.sh
USER game
ENV GAME_PORT=24540 GAME_FIND=0
EXPOSE 24540/udp
ENTRYPOINT ["/bin/sh", "/game/run.sh"]
