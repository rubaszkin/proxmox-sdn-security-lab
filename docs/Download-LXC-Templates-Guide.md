# Как получить LXC Templates в Proxmox VE

## Метод 1: Через Web UI (Самый простой) ✅

### Шаги:

1. **Открыть Proxmox Web UI**
   ```
   https://your-proxmox-ip:8006
   ```

2. **Перейти в раздел Templates:**
   ```
   Datacenter → pve (node) → local → CT Templates
   ```

3. **Нажать "Templates"** (сверху)

4. **Выбрать Ubuntu 24.04:**
   ```
   Найти: ubuntu-24.04-standard_24.04-2_amd64.tar.zst
   Нажать: Download
   ```

5. **Дождаться загрузки**
   - Прогресс отображается в Tasks
   - Обычно 1-2 минуты

---

## Метод 2: Через CLI (Быстрее) 🚀

### Команда:

```bash
# На Proxmox host
pveam update

# Скачать Ubuntu 24.04
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst
```

### Полный скрипт:

```bash
#!/bin/bash
# download-lxc-templates.sh

echo "=== Downloading LXC Templates ==="

# Обновить список доступных templates
echo "[1/3] Updating template list..."
pveam update

# Показать доступные Ubuntu templates
echo ""
echo "[2/3] Available Ubuntu templates:"
pveam available | grep ubuntu

# Скачать Ubuntu 24.04
echo ""
echo "[3/3] Downloading Ubuntu 24.04..."
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst

echo ""
echo "✓ Download complete!"
echo ""
echo "Template location:"
echo "  /var/lib/vz/template/cache/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"
echo ""
echo "Usage:"
echo "  pct create 100 local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst ..."
```

---

## Метод 3: Скачать несколько популярных templates

```bash
#!/bin/bash
# download-popular-templates.sh

echo "=== Downloading Popular LXC Templates ==="

# Обновить список
pveam update

# Ubuntu 24.04 (Noble)
echo "Downloading Ubuntu 24.04..."
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst

# Ubuntu 22.04 (Jammy) - LTS
echo "Downloading Ubuntu 22.04 LTS..."
pveam download local ubuntu-22.04-standard_22.04-1_amd64.tar.zst

# Debian 12 (Bookworm)
echo "Downloading Debian 12..."
pveam download local debian-12-standard_12.7-1_amd64.tar.zst

# Alpine Linux (очень маленький)
echo "Downloading Alpine Linux..."
pveam download local alpine-3.20-default_20240908_amd64.tar.xz

echo ""
echo "✓ All templates downloaded!"
echo ""
echo "List templates:"
echo "  pveam list local"
```

---

## 📋 Проверка доступных templates

```bash
# Показать все доступные для скачивания
pveam available

# Показать только Ubuntu
pveam available | grep ubuntu

# Показать только Debian
pveam available | grep debian

# Показать уже скачанные
pveam list local

# Показать размер templates
ls -lh /var/lib/vz/template/cache/
```

---

## 🔍 Популярные LXC Templates

### Ubuntu

| Версия | Template Name | Размер | LTS |
|--------|--------------|--------|-----|
| **24.04 (Noble)** | `ubuntu-24.04-standard_24.04-2_amd64.tar.zst` | ~120MB | ✅ |
| **22.04 (Jammy)** | `ubuntu-22.04-standard_22.04-1_amd64.tar.zst` | ~110MB | ✅ |
| **20.04 (Focal)** | `ubuntu-20.04-standard_20.04-1_amd64.tar.gz` | ~100MB | ✅ |

### Debian

| Версия | Template Name | Размер |
|--------|--------------|--------|
| **12 (Bookworm)** | `debian-12-standard_12.7-1_amd64.tar.zst` | ~115MB |
| **11 (Bullseye)** | `debian-11-standard_11.7-1_amd64.tar.zst` | ~110MB |

### Alpine Linux

| Версия | Template Name | Размер |
|--------|--------------|--------|
| **3.20** | `alpine-3.20-default_20240908_amd64.tar.xz` | ~3MB |

### Others

- **CentOS Stream 9**: `centos-9-stream-default_20221109_amd64.tar.xz`
- **Rocky Linux 9**: `rockylinux-9-default_20221109_amd64.tar.xz`
- **Fedora 39**: `fedora-39-default_20231118_amd64.tar.xz`

---

## 💡 Если template не найден

### Проблема: Template отсутствует в списке

```bash
# 1. Обновить список templates
pveam update

# 2. Проверить доступные
pveam available | grep ubuntu-24

# 3. Если всё еще нет, скачать вручную
```

### Ручная загрузка с официального репозитория

```bash
#!/bin/bash
# manual-download-ubuntu-template.sh

# Перейти в директорию templates
cd /var/lib/vz/template/cache/

# Скачать с официального зеркала Proxmox
wget http://download.proxmox.com/images/system/ubuntu-24.04-standard_24.04-2_amd64.tar.zst

# Проверить
ls -lh ubuntu-24.04-standard_24.04-2_amd64.tar.zst

echo "✓ Template downloaded manually"
```

### Альтернативные зеркала

```bash
# Turnkey Linux (много преднастроенных templates)
wget http://mirror.turnkeylinux.org/turnkeylinux/images/proxmox/

# LinuxContainers.org
wget https://images.linuxcontainers.org/images/
```

---

## 🎯 Использование template после загрузки

### Проверка что template загружен

```bash
# Список скачанных templates
pveam list local

# Вывод:
# local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst  120MB
```

### Создание контейнера из template

```bash
# Базовый пример
pct create 100 \
  local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst \
  --hostname test-ct \
  --memory 512 \
  --cores 1 \
  --net0 name=eth0,bridge=vmbr0,ip=dhcp \
  --rootfs local-lvm:8

# Запустить
pct start 100
```

---

## 🚀 Автоматическая загрузка всех нужных templates

```bash
#!/bin/bash
# download-all-needed-templates.sh

echo "=========================================="
echo "  Downloading All Needed Templates"
echo "=========================================="
echo ""

# Обновить список
pveam update

# Массив нужных templates
TEMPLATES=(
    "ubuntu-24.04-standard_24.04-2_amd64.tar.zst"
    "ubuntu-22.04-standard_22.04-1_amd64.tar.zst"
    "debian-12-standard_12.7-1_amd64.tar.zst"
    "alpine-3.20-default_20240908_amd64.tar.xz"
)

# Скачать каждый
for template in "${TEMPLATES[@]}"; do
    echo "Downloading: $template"
    
    # Проверить уже скачан ли
    if pveam list local | grep -q "$template"; then
        echo "  ✓ Already downloaded, skipping"
    else
        pveam download local "$template"
        echo "  ✓ Downloaded"
    fi
    echo ""
done

echo "=========================================="
echo "  ✓ All Templates Ready!"
echo "=========================================="
echo ""
echo "Downloaded templates:"
pveam list local
echo ""
```

---

## 📦 Где хранятся templates

```bash
# Директория templates
ls -lh /var/lib/vz/template/cache/

# Вывод:
# -rw-r--r-- 1 root root 120M ubuntu-24.04-standard_24.04-2_amd64.tar.zst
# -rw-r--r-- 1 root root 110M ubuntu-22.04-standard_22.04-1_amd64.tar.zst
```

### Структура:

```
/var/lib/vz/
├── template/
│   └── cache/              # Скачанные templates
│       ├── ubuntu-24.04-standard_24.04-2_amd64.tar.zst
│       ├── ubuntu-22.04-standard_22.04-1_amd64.tar.zst
│       └── debian-12-standard_12.7-1_amd64.tar.zst
└── images/
    └── 100/                # Контейнеры
```

---

## 🔧 Управление templates

### Удаление ненужного template

```bash
# Через CLI
pveam remove local:vztmpl/old-template.tar.zst

# Или вручную
rm /var/lib/vz/template/cache/old-template.tar.zst
```

### Проверка целостности

```bash
# Проверить размер файла
ls -lh /var/lib/vz/template/cache/ubuntu-24.04*.tar.zst

# Если файл поврежден, удалить и скачать заново
rm /var/lib/vz/template/cache/ubuntu-24.04*.tar.zst
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst
```

---

## ⚡ Quick Commands

```bash
# Обновить список templates
pveam update

# Показать доступные Ubuntu templates
pveam available | grep ubuntu

# Скачать Ubuntu 24.04
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst

# Показать скачанные
pveam list local

# Создать контейнер
pct create 100 local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst \
  --hostname test --memory 512 --net0 name=eth0,bridge=vmbr0,ip=dhcp \
  --rootfs local-lvm:8
```

---

## 🎯 Для нашей Security Lab

Нужны эти templates:

```bash
#!/bin/bash
# download-templates-for-security-lab.sh

pveam update

# Основной template для большинства контейнеров
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst

# Альтернатива (если 24.04 проблемы)
pveam download local ubuntu-22.04-standard_22.04-1_amd64.tar.zst

# Легкий контейнер для тестов
pveam download local alpine-3.20-default_20240908_amd64.tar.xz

echo "✓ Templates for Security Lab downloaded"
```

---

## 📊 Сравнение размеров

| Template | Размер архива | Размер после установки |
|----------|---------------|------------------------|
| Ubuntu 24.04 | 120 MB | ~500 MB |
| Ubuntu 22.04 | 110 MB | ~450 MB |
| Debian 12 | 115 MB | ~480 MB |
| Alpine 3.20 | 3 MB | ~15 MB |

**Рекомендация:** Начните с Ubuntu 24.04 для стабильности.

---

## 🆘 Troubleshooting

### Ошибка: "Template not found"

```bash
# Решение:
pveam update  # Обновить список
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst
```

### Ошибка: "No space left on device"

```bash
# Проверить место
df -h /var/lib/vz

# Очистить старые templates
pveam remove local:vztmpl/old-template.tar.zst
```

### Ошибка загрузки

```bash
# Попробовать другое зеркало или скачать вручную
cd /var/lib/vz/template/cache/
wget http://download.proxmox.com/images/system/ubuntu-24.04-standard_24.04-2_amd64.tar.zst
```

---

## ✅ Готовая команда (One-liner)

```bash
# Скачать Ubuntu 24.04 template
pveam update && pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst && pveam list local
```

Готово! Template скачан и готов к использованию! 🎉
