# The page that looks after the game server. Only Python, nothing to install.
FROM python:3.13-alpine
RUN adduser -D -u 10001 game && mkdir -p /desk /data && chown game:game /desk /data
WORKDIR /panel
COPY panel.py page.html page.css page.js title.ttf text.ttf *OFL.txt ./
USER game
ENV PANEL_DESK=/desk PANEL_DATA=/data PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
EXPOSE 8971
CMD ["python", "/panel/panel.py"]
