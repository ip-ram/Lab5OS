FROM python:3.12-slim

WORKDIR /app

RUN groupadd -g 10001 appuser && \
    useradd -u 10001 -g 10001 -m appuser && \
    mkdir -p /app/data && \
    chown -R appuser:appuser /app

COPY app/requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

COPY --chown=appuser:appuser app/app.py .

USER 10001:10001

EXPOSE 8000

CMD ["python", "app.py"]

