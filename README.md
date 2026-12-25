# Лабораторная работа № 5. Виртуализация и контейнеризация

[репозиторий](https://github.com/ip-ram/Lab5OS.git)

Развертывание веб-приложения **Notes App** (Python + Flask + SQLite) на виртуальном
сервере Ubuntu с использованием Docker.

## Состав команды и вклад участников

| Участник         | Группа | Вклад                                                                                |
| ---------------- | ------ | ------------------------------------------------------------------------------------ |
| Караваев Иван    | ИТ-4   | Подготовка ВМ и SSH, настройка Docker                                                |
| Аббасова Айнур   | ИТ-4   | Написание Dockerfile, сборка и запуск контейнера, проверка тома и лимитов ресурсов   |
| Федотова Варвара | ИТ-3   | Оформление репозиторий и отчета, обновление приложения и проверка сохранности данных |

## Архитектура

```text
Физический компьютер
├── SSH: 127.0.0.1:2222
├── HTTP: 127.0.0.1:8080
└── Гипервизор (VirtualBox, NAT / проброс портов)
    └── ВМ Ubuntu Server 24.04 LTS (lab-server)
        ├── SSH: TCP 22
        └── Docker Engine: TCP 8080 → 8000
            └── Контейнер notes-app
                └── /app/data ← именованный том notes-data
```

## Параметры ВМ и сети

| Компонент        | Значение                          |
| ---------------- | --------------------------------- |
| Гипервизор       | VirtualBox (NAT + проброс портов) |
| Гостевая ОС      | Ubuntu Server 24.04 LTS           |
| Ресурсы ВМ       | 2 vCPU, 4 ГиБ RAM, диск 20 ГиБ    |
| Имя ВМ           | `lab-server`                      |
| Пользователь ВМ  | `student` (с правами `sudo`)      |
| SSH (хост → ВМ)  | `127.0.0.1:2222` → `22`           |
| HTTP (хост → ВМ) | `127.0.0.1:8080` → `8080`         |

Схема проброса портов в VirtualBox (NAT):

| Назначение | Адрес хоста | Порт хоста | Порт ВМ |
| ---------- | ----------- | ---------: | ------: |
| SSH        | 127.0.0.1   |       2222 |      22 |
| HTTP       | 127.0.0.1   |       8080 |    8080 |

Сервис публикуется только на `127.0.0.1` физического хоста и не выставляется
в интернет.

## Структура репозитория

```text
virtualization-lab/
├── app/
│   ├── app.py
│   └── requirements.txt
├── Dockerfile
├── .dockerignore
├── .gitignore
└── README.md
```

---

## Задание № 1. Подготовка виртуального сервера

### 1.1. Создание ВМ и пользователя

1. Создайте ВМ `lab-server` с Ubuntu Server 24.04 LTS (без графической оболочки).
2. Задайте ресурсы: 2 vCPU, 4 ГиБ RAM, диск 20 ГиБ.
3. При установке создайте обычного пользователя `student` (он получит право `sudo`).

### 1.2. Проверка ресурсов гостевой ОС

```bash
lscpu
free -h
lsblk
systemd-detect-virt
```

`systemd-detect-virt` должен сообщить гипервизор (например, `oracle` для VirtualBox).

### 1.3. Сеть и проброс портов

В настройках VirtualBox для ВМ `lab-server` настройте NAT и добавьте правила проброса
портов из таблицы выше (SSH `2222 → 22`, HTTP `8080 → 8080`).

Проверьте исходящее соединение из ВМ:

```bash
curl -I https://docs.docker.com/
```

### 1.4. Установка OpenSSH Server и вход по ключу

Установите OpenSSH Server, если он не установлен:

```bash
sudo apt-get update
sudo apt-get install -y openssh-server
```

Создайте SSH-ключ на физическом компьютере (или используйте учебный ключ):

```bash
ssh-keygen -t ed25519 -C "student@lab-server"
```

Добавьте **только публичный ключ** в `~/.ssh/authorized_keys` на сервере, не
перезаписывая существующие записи:

```bash
ssh-copy-id -p 2222 student@127.0.0.1
```

Проверьте подключение с аутентификацией по ключу:

```bash
ssh -o PreferredAuthentications=publickey -p 2222 student@127.0.0.1
```

Для диагностики: `ssh -v`, `ss -ltn`, `systemctl status ssh.service`
(в Ubuntu 24.04 также `systemctl status ssh.socket`).

### 1.5. Установка Docker Engine, Git и curl

Установите Docker Engine по
[официальной инструкции](https://docs.docker.com/engine/install/ubuntu/), а также
Git и curl:

```bash
sudo apt-get install -y git curl
```

Проверьте работу Docker:

```bash
docker version
docker run --rm hello-world
systemctl is-active docker
systemctl is-enabled docker
```

`systemctl is-enabled docker` должен вернуть `enabled` (автозапуск при загрузке ВМ).
При необходимости включите автозапуск:

```bash
sudo systemctl enable --now docker
```

Все последующие команды Docker выполняются внутри ВМ через SSH.

---

## Задание № 2. Сборка образа и запуск приложения

### 2.1. Клонирование репозитория и сборка образа

```bash
git clone <URL-репозитория> notes-app
cd notes-app
docker build -t notes-app:v1 .
```

Сборка выполняется на ВМ (Docker Engine установлен там же).

### 2.2. Создание тома и запуск контейнера

```bash
docker volume create notes-data
```

```bash
docker run -d \
  --name notes-app \
  --restart=unless-stopped \
  --cpus=0.5 \
  --memory=256m \
  -p 8080:8000 \
  -e APP_NAME="Notes App" \
  -v notes-data:/app/data \
  notes-app:v1
```

Пояснения к параметрам:

| Параметр      | Значение               | Назначение                        |
| ------------- | ---------------------- | --------------------------------- |
| `--name`      | `notes-app`            | Имя контейнера                    |
| `--restart`   | `unless-stopped`       | Автозапуск после перезагрузки ВМ  |
| `--cpus`      | `0.5`                  | Ограничение CPU (0.5 ядра)        |
| `--memory`    | `256m`                 | Ограничение RAM (256 МиБ)         |
| `-p`          | `8080:8000`            | Публикация порта (хост:контейнер) |
| `-e APP_NAME` | `Notes App`            | Название сервиса                  |
| `-v`          | `notes-data:/app/data` | Именованный том для БД SQLite     |
| образ         | `notes-app:v1`         | Собранный образ                   |

### 2.3. Проверка приложения

Из основной ОС откройте `http://127.0.0.1:8080`, создайте заметку `volume-test`.
Проверьте название, версию `1.0` и путь к базе данных на главной странице.

Проверка endpoint `/health` (ожидается HTTP 200 и JSON со статусом `ok`):

```bash
# из ВМ
curl -i http://127.0.0.1:8080/health

# из основной ОС
curl -i http://127.0.0.1:8080/health
```

Ручная проверка HTTP API:

```bash
curl -i http://127.0.0.1:8080/health
curl -i -X POST --data-urlencode 'text=Test note' http://127.0.0.1:8080/notes
curl -fsS http://127.0.0.1:8080/
```

### 2.4. Проверка состояния, логов, пользователя, тома и лимитов

```bash
docker ps
docker logs notes-app
docker exec notes-app id
docker inspect notes-app
docker stats --no-stream notes-app
```

Из `docker inspect notes-app` выписываются:

| Параметр                        | Ожидаемое значение         |
| ------------------------------- | -------------------------- |
| `HostConfig.NanoCpus`           | `500000000` (0.5 CPU)      |
| `HostConfig.Memory`             | `268435456` байт (256 МиБ) |
| `HostConfig.RestartPolicy.Name` | `unless-stopped`           |
| `Mounts`                        | `notes-data` → `/app/data` |

### 2.5. Сравнение ВМ и контейнера

```bash
# в гостевой ОС
uname -r
hostname
ps -p 1 -o comm=

# внутри контейнера
docker exec notes-app uname -r
docker exec notes-app hostname
docker exec notes-app cat /proc/1/comm
```

Контейнер использует ядро ВМ (значения `uname -r` совпадают), но имеет
изолированное окружение процессов (`/proc/1/comm` показывает `python` в контейнере
против `systemd` в ВМ) и собственный hostname по умолчанию.

---

## Задание № 3. Обновление и сохранность данных

### 3.1. Фиксация версии 1.0

```bash
# убедиться, что заметка volume-test существует
curl -fsS http://127.0.0.1:8080/ | grep volume-test

# зафиксировать ID контейнера и версию
docker inspect -f '{{.Id}}' notes-app

git add -A
git commit -m "v1.0: Notes App"
git tag v1.0
```

### 3.2. Изменение версии на 2.0 и сборка нового образа

В `app/app.py` измените:

```python
APP_VERSION = "1.0"
```

на:

```python
APP_VERSION = "2.0"
```

```bash
docker build -t notes-app:v2 .
git add -A
git commit -m "v2.0: bump APP_VERSION"
git tag v2.0
```

### 3.3. Пересоздание контейнера (том сохраняется)

```bash
docker stop notes-app
docker rm notes-app

docker run -d \
  --name notes-app \
  --restart=unless-stopped \
  --cpus=0.5 \
  --memory=256m \
  -p 8080:8000 \
  -e APP_NAME="Notes App" \
  -v notes-data:/app/data \
  notes-app:v2
```

### 3.4. Проверка после обновления

- ID контейнера изменился: `docker inspect -f '{{.Id}}' notes-app`
- Приложение сообщает версию `2.0`: `curl -fsS http://127.0.0.1:8080/`
- Заметка `volume-test` сохранилась (том `notes-data` тот же)
- `/health` возвращает 200

Пересборка образа сама по себе не обновляет уже запущенный контейнер — контейнер
продолжает работать на старом слое образа, пока не будет пересоздан. Без именованного
тома данные (файл `notes.db` в writable-слое контейнера) были бы удалены вместе с
контейнером; с томом данные живут независимо от жизненного цикла контейнера.

### 3.5. Проверка автозапуска после перезагрузки ВМ

```bash
# до перезагрузки
uptime -s
who -b

sudo reboot
```

После загрузки снова подключитесь по SSH и проверьте:

```bash
uptime -s
who -b
systemctl is-active docker
docker ps
docker inspect -f '{{.Id}}' notes-app
curl -i http://127.0.0.1:8080/health
```

Контейнер должен подняться автоматически (политика `unless-stopped` + автозапуск
Docker), заметка сохраниться, ID контейнера не измениться.

### 3.6. Таблица результатов

| Проверка                           | До обновления | После обновления | После перезагрузки ВМ |
| ---------------------------------- | ------------- | ---------------- | --------------------- |
| Версия приложения                  | 1.0           | 2.0              | 2.0                   |
| ID контейнера (первые 12 символов) |               |                  |                       |
| Наличие заметки `volume-test`      | есть          | есть             | есть                  |
| HTTP-статус `/health`              | 200           | 200              | 200                   |

_(ID контейнера заполняются фактическими значениями после выполнения.)_

---

## Полезные команды проверки состояния

```bash
docker ps
docker logs notes-app
docker exec notes-app id
docker exec notes-app uname -r
docker exec notes-app hostname
docker inspect notes-app
docker stats --no-stream notes-app
docker volume inspect notes-data
```

## Правила безопасности

- Работа выполняется только в учебной ВМ, сервис не публикуется в интернет.
- Реальные персональные данные не используются.
- Не применяются `--privileged`, `--network host`, монтирование Docker socket и `chmod 777`.
- Для команд Docker, требующих прав администратора, используется `sudo`.
