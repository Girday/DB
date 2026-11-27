#!/bin/sh
# Полный прогон на исходных данных в одноразовом PostgreSQL без сетевого порта.
set -eu
cd "$(dirname "$0")/.."

container=$(docker run --rm -d --pull=never --network none     -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17.11)
trap 'docker stop "$container" >/dev/null' EXIT
trap 'exit 1' HUP INT TERM

attempt=0
until docker exec "$container" pg_isready -q -h localhost -U postgres; do
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 30 ]; then
        docker logs "$container" >&2
        exit 1
    fi
    sleep 1
done

# Копируем дерево, чтобы относительные включения psql работали и в контейнере.
docker exec "$container" mkdir -p /tmp/clinic
for dir in lab1 lab2 lab3; do
    docker cp "$dir" "$container:/tmp/clinic/$dir"
done

docker exec "$container" psql -X -U postgres -d postgres     -v ON_ERROR_STOP=1 -P pager=off     -f /tmp/clinic/lab1/schema.sql     -f /tmp/clinic/lab1/data.sql     -f /tmp/clinic/lab2/01_data.sql     -f /tmp/clinic/lab1/migration.sql     -f /tmp/clinic/lab3/install.sql     -f /tmp/clinic/lab3/demo.sql     -f /tmp/clinic/lab3/control.sql
