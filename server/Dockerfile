FROM python:3.13-alpine
RUN adduser -D -u 10001 app && mkdir /data && chown app /data
COPY server.py /app/server.py
USER app
ENV HOST=0.0.0.0 PORT=8787 DB=/data/bestenliste.db PYTHONDONTWRITEBYTECODE=1
VOLUME /data
CMD ["python", "/app/server.py"]
