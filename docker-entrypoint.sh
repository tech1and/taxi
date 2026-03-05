#!/bin/bash
set -e

echo "⏳ Ожидание базы данных..."
while ! python -c "
import django
import os
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')
django.setup()
from django.db import connection
connection.ensure_connection()
print('DB OK')
" 2>/dev/null; do
    echo "  БД недоступна, ждём 2 сек..."
    sleep 2
done

echo "✅ База данных доступна"

echo "🔄 Применение миграций..."
python manage.py migrate --noinput

echo "📦 Сборка статики..."
python manage.py collectstatic --noinput --clear

echo "🌱 Загрузка тестовых данных..."
python manage.py seed_data || echo "Данные уже загружены или ошибка seed"

echo "🚀 Запуск Gunicorn..."
exec gunicorn config.wsgi:application \
    --bind 0.0.0.0:8000 \
    --workers 3 \
    --worker-class sync \
    --timeout 120 \
    --keep-alive 5 \
    --log-level info \
    --access-logfile - \
    --error-logfile -