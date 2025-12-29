# Как узнать правильные имена LXC Templates

## Проблема

```
400 Parameter verification failed.
template: no such template
```

Это значит что **имя template неправильное** или его **нет в репозитории**.

---

## ✅ Решение: Узнать актуальные имена

### Метод 1: Список всех доступных templates

```bash
# Обновить список
pveam update

# Показать ВСЕ доступные
pveam available

# Только Ubuntu
pveam available | grep ubuntu

# Только Debian
pveam available | grep debian

# Только Alpine
pveam available | grep alpine

# Только CentOS/Rocky
pveam available | grep -E "centos|rocky"
```

---

## 📋 Правильный формат команды

### Структура:

```bash
pveam download <storage> <template>
```

Где:
- `<storage>` = `local` (обычно)
- `<template>` = **ТОЧНОЕ** имя из `pveam available`

### Примеры:

```bash
# ✅ ПРАВИЛЬНО
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst

# ❌ НЕПРАВИЛЬНО (неполное имя)
pveam download local ubuntu-24.04

# ❌ НЕПРАВИЛЬНО (неверная версия)
pveam download local ubuntu-24.04-standard_24.04-1_amd64.tar.zst
```

---

## 🔍 Проверка актуальных имен (декабрь 2024)

### Ubuntu Templates

```bash
# Найти все Ubuntu templates
pveam available | grep ubuntu

# Вероятные результаты:
# ubuntu-24.04-standard_24.04-2_amd64.tar.zst
# ubuntu-22.04-standard_22.04-1_amd64.tar.zst
# ubuntu-20.04-standard_20.04-1_amd64.tar.gz
```

### Alpine Templates

```bash
# Найти Alpine
pveam available | grep alpine

# Alpine имена меняются часто, например:
# alpine-3.19-default_20231219_amd64.tar.xz
# alpine-3.20-default_20240908_amd64.tar.xz
# alpine-3.21-default_20241201_amd64.tar.xz  # Новая версия
```

### Debian Templates

```bash
# Найти Debian
pveam available | grep debian

# debian-12-standard_12.7-1_amd64.tar.zst
# debian-11-standard_11.7-1_amd64.tar.zst
```

---

## 💡 Скрипт для автоматического определения

```bash
#!/bin/bash
# find-latest-templates.sh

echo "=== Finding Latest Templates ==="
echo ""

pveam update

# Ubuntu 24.04
echo "[Ubuntu 24.04]"
UBUNTU_24=$(pveam available | grep "ubuntu-24.04-standard" | head -1 | awk '{print $2}')
if [ -n "$UBUNTU_24" ]; then
    echo "  Found: $UBUNTU_24"
    echo "  Command: pveam download local $UBUNTU_24"
else
    echo "  Not available"
fi

echo ""

# Ubuntu 22.04
echo "[Ubuntu 22.04 LTS]"
UBUNTU_22=$(pveam available | grep "ubuntu-22.04-standard" | head -1 | awk '{print $2}')
if [ -n "$UBUNTU_22" ]; then
    echo "  Found: $UBUNTU_22"
    echo "  Command: pveam download local $UBUNTU_22"
else
    echo "  Not available"
fi

echo ""

# Debian 12
echo "[Debian 12]"
DEBIAN=$(pveam available | grep "debian-12-standard" | head -1 | awk '{print $2}')
if [ -n "$DEBIAN" ]; then
    echo "  Found: $DEBIAN"
    echo "  Command: pveam download local $DEBIAN"
else
    echo "  Not available"
fi

echo ""

# Alpine (последняя версия)
echo "[Alpine Linux (latest)]"
ALPINE=$(pveam available | grep "alpine.*default.*amd64" | head -1 | awk '{print $2}')
if [ -n "$ALPINE" ]; then
    echo "  Found: $ALPINE"
    echo "  Command: pveam download local $ALPINE"
else
    echo "  Not available"
fi

echo ""
echo "==================================="
```

---

## 🎯 Универсальный скрипт загрузки

```bash
#!/bin/bash
# download-any-template.sh
# Автоматически находит и скачивает последние версии

pveam update

# Функция загрузки
download_latest() {
    local pattern=$1
    local description=$2
    
    echo "Searching for $description..."
    local template=$(pveam available | grep "$pattern" | head -1 | awk '{print $2}')
    
    if [ -z "$template" ]; then
        echo "  ⚠️  Not found: $description"
        return 1
    fi
    
    if pveam list local | grep -q "$(basename $template)"; then
        echo "  ✓ Already have: $template"
        return 0
    fi
    
    echo "  Downloading: $template"
    if pveam download local "$template"; then
        echo "  ✓ Downloaded: $template"
        return 0
    else
        echo "  ✗ Failed: $template"
        return 1
    fi
}

# Скачать templates
download_latest "ubuntu-24.04-standard" "Ubuntu 24.04"
download_latest "ubuntu-22.04-standard" "Ubuntu 22.04 LTS"
download_latest "debian-12-standard" "Debian 12"
download_latest "alpine.*default.*amd64" "Alpine Linux"

echo ""
echo "Downloaded templates:"
pveam list local
```

---

## 🔧 Если template действительно отсутствует

### Причины:

1. **Template еще не выпущен** (слишком новый)
2. **Template устарел** (удален из репозитория)
3. **Ошибка в репозитории** Proxmox

### Решение:

```bash
# 1. Попробовать альтернативную версию
pveam available | grep ubuntu  # Показать что есть

# 2. Использовать Ubuntu 22.04 вместо 24.04
pveam download local ubuntu-22.04-standard_22.04-1_amd64.tar.zst

# 3. Или скачать вручную
cd /var/lib/vz/template/cache/
wget http://download.proxmox.com/images/system/ubuntu-22.04-standard_22.04-1_amd64.tar.zst
```

---

## 📊 Проверка скачанных templates

```bash
# Список скачанных
pveam list local

# Детально
ls -lh /var/lib/vz/template/cache/

# Проверить можно ли использовать
pct create 999 local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst \
  --hostname test --memory 512 --rootfs local-lvm:8 --net0 name=eth0,bridge=vmbr0
  
# Если успешно, удалить тест
pct destroy 999
```

---

## ⚡ Quick Commands

```bash
# Узнать что доступно
pveam update && pveam available | grep -E "ubuntu|debian|alpine"

# Скачать Ubuntu (последняя доступная версия)
UBUNTU=$(pveam available | grep "ubuntu.*standard" | head -1 | awk '{print $2}')
pveam download local $UBUNTU

# Скачать Debian
DEBIAN=$(pveam available | grep "debian.*standard" | head -1 | awk '{print $2}')
pveam download local $DEBIAN

# Проверить скачанное
pveam list local
```

---

## 🆘 Альтернативы Alpine

Если Alpine недоступен, используйте другой легкий template:

```bash
# BusyBox (очень маленький)
pveam available | grep busybox

# Turnkey Core (базовая система)
pveam available | grep turnkey-core
```

Или просто **пропустите Alpine** - он опциональный и нужен только для тестов.

---

## ✅ Рекомендация для Security Lab

**Минимально необходимый template:**

```bash
# Только один - Ubuntu 22.04 или 24.04
pveam update
pveam download local $(pveam available | grep "ubuntu.*standard" | head -1 | awk '{print $2}')
```

**Этого достаточно** для всей Security Lab! Alpine опционален.

---

## 📝 Checklist

- [ ] `pveam update` выполнена
- [ ] `pveam available` показывает templates
- [ ] Имя template **точное** (с версией и архитектурой)
- [ ] Template существует в `pveam available`
- [ ] Достаточно места в `/var/lib/vz`
- [ ] Скачанные templates видны в `pveam list local`

Готово! Теперь template скачается без ошибок! 🎉
