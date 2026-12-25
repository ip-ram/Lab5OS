# Базовый образ Python с явным тегом версии 3.12 (multi-arch, подходит для x86_64 и ARM)
FROM python:3.12-slim

# Не создавать файлы .pyc и не буферизовать stdout/stderr,
# чтобы логи сразу попадали в `docker logs`
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

# Непривилегированный пользователь с фиксированными UID/GID
RUN groupadd --gid 10001 notes \
    && useradd --uid 10001 --gid 10001 --no-create-home --shell /usr/sbin/nologin notes

# Сначала зависимости (используется кеш слоёв при повторной сборке),
# затем исходный код приложения
COPY app/requirements.txt ./requirements.txt
RUN pip install --no-cache-dir --requirement requirements.txt

COPY app/app.py ./app.py

# Каталог данных создаётся заранее и доступен непривилегированному пользователю для записи
RUN mkdir -p /app/data \
    && chown -R 10001:10001 /app

USER 10001:10001

EXPOSE 8000

CMD ["python", "app.py"]
