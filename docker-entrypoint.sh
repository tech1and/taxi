#!/bin/bash
set -e

echo "============================================"
echo " TAXI RATING BACKEND STARTUP"
echo "============================================"

# Читаем переменные из окружения
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-5432}"
DB_NAME="${DB_NAME:-taxirating}"
DB_USER="${DB_USER:-taxiuser}"
DB_PASSWORD="${DB_PASSWORD:-}"

echo "DB_HOST=$DB_HOST"
echo "DB_PORT=$DB_PORT"
echo "DB_NAME=$DB_NAME"
echo "DB_USER=$DB_USER"

# ── Ждём PostgreSQL через TCP ──────────────────
echo ""
echo "⏳ Ожидание PostgreSQL на $DB_HOST:$DB_PORT ..."

MAX=60
n=0
until PGPASSWORD="$DB_PASSWORD" \
    python -c "
import socket, sys
try:
    s = socket.create_connection(('${DB_HOST}', ${DB_PORT}), timeout=3)
    s.close()
    sys.exit(0)
except Exception as e:
    print(f'  TCP error: {e}')
    sys.exit(1)
" 2>/dev/null; do
    n=$((n+1))
    if [ $n -ge $MAX ]; then
        echo "❌ PostgreSQL недоступен на $DB_HOST:$DB_PORT после $MAX попыток"
        echo ""
        echo "=== Диагностика ==="
        echo "Переменные окружения:"
        env | grep -E '^DB_' || true
        echo ""
        echo "Сетевые интерфейсы:"
        ip addr show 2>/dev/null || hostname -I
        echo ""
        echo "Попытка подключения через psycopg2:"
        python -c "
import psycopg2, os
try:
    conn = psycopg2.connect(
        host='${DB_HOST}',
        port=${DB_PORT},
        dbname='${DB_NAME}',
        user='${DB_USER}',
        password='${DB_PASSWORD}',
        connect_timeout=5
    )
    conn.close()
    print('psycopg2: OK')
except Exception as e:
    print(f'psycopg2 error: {e}')
" 2>&1 || true
        exit 1
    fi
    echo "  Попытка $n/$MAX — повтор через 3с..."
    sleep 3
done

echo "✅ PostgreSQL TCP доступен"

# ── Проверяем через Django ─────────────────────
echo ""
echo "🔍 Проверка Django database check..."

n=0
until python manage.py check --database default 2>/dev/null; do
    n=$((n+1))
    if [ $n -ge 20 ]; then
        echo "❌ Django не может подключиться к БД"
        python manage.py check --database default
        exit 1
    fi
    echo "  Django check попытка $n/20..."
    sleep 3
done

echo "✅ Django database check пройден"

# ── Миграции ──────────────────────────────────
echo ""
echo "🔄 Применение миграций..."
python manage.py migrate --noinput
echo "✅ Миграции применены"

# ── Статика ───────────────────────────────────
echo ""
echo "📦 Сборка статических файлов..."
python manage.py collectstatic --noinput --clear
echo "✅ Статика собрана"

# ── Тестовые данные ───────────────────────────
echo ""
echo "🌱 Загрузка тестовых данных..."
if python manage.py seed_data 2>&1; then
    echo "✅ Данные загружены"
else
    echo "ℹ️  Данные уже загружены или ошибка seed (не критично)"
fi

# ── Запуск Gunicorn ───────────────────────────
echo ""
echo "🚀 Запуск Gunicorn (workers=3)..."
exec gunicorn config.wsgi:application \
    --bind 0.0.0.0:8000 \
    --workers 3 \
    --timeout 120 \
    --keep-alive 5 \
    --log-level info \
    --access-logfile - \
    --error-logfile -