FROM python:3.12-slim
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin siakad
WORKDIR /app
COPY api.py generate_data.py entrypoint.sh ./
RUN chmod +x entrypoint.sh
USER 10001
ENV SIAKAD_DB=/data/siakad.db SIAKAD_HOST=0.0.0.0 SIAKAD_PORT=5000
EXPOSE 5000
HEALTHCHECK --interval=15s --timeout=3s --retries=3 \
  CMD python -c "import urllib.request as u; u.urlopen('http://127.0.0.1:5000/api/status', timeout=2)"
ENTRYPOINT ["./entrypoint.sh"]
