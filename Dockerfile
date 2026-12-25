FROM python:3.12-slim

WORKDIR /app

RUN groupadd --gid 10001 appuser \
    && useradd --uid 10001 --gid appuser --create-home appuser

COPY app/requirements.txt ./requirements.txt
RUN pip install --no-cache-dir -r requirements.txt

COPY app/app.py ./app.py

RUN mkdir -p /app/data \
    && touch /app/data/.keep \
    && chown -R appuser:appuser /app/data

USER appuser

EXPOSE 8000

CMD ["python", "app.py"]
