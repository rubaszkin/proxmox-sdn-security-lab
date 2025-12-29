# Исправление LVM Thin Pool Warnings

## Проблема

```
WARNING: You have not turned on protection against thin pools running out of space.
WARNING: Set activation/thin_pool_autoextend_threshold below 100 to trigger automatic extension of thin pools before they get full.
```

Эти предупреждения появляются потому что **thin pool может заполниться**, что приведет к:
- ⚠️ Потере данных
- ⚠️ Падению VM/CT
- ⚠️ Коррупции файловых систем

---

## ✅ Решение

### Способ 1: Быстрое исправление (Рекомендуется)

```bash
#!/bin/bash
# fix-lvm-thin-pool-warnings.sh

echo "=== Fixing LVM Thin Pool Warnings ==="

# Бэкап оригинального конфига
cp /etc/lvm/lvm.conf /etc/lvm/lvm.conf.backup.$(date +%Y%m%d)

# Настройка автоматического расширения thin pool
cat >> /etc/lvm/lvm.conf << 'EOF'

# Thin pool auto-extension settings
activation {
    # Порог для автоматического расширения (в процентах)
    # Когда thin pool заполнится на 80%, автоматически расширить
    thin_pool_autoextend_threshold = 80
    
    # Процент расширения от текущего размера
    # Расширить на 20% от текущего размера
    thin_pool_autoextend_percent = 20
}
EOF

# Применить изменения
systemctl restart lvm2-monitor

echo "✓ LVM thin pool auto-extension configured"
echo ""
echo "Settings:"
echo "  - Auto-extend threshold: 80%"
echo "  - Auto-extend percent: 20%"
echo ""
echo "This means:"
echo "  - When thin pool reaches 80% usage, it will automatically extend"
echo "  - Extension will add 20% to current size"
```

### Способ 2: Ручное редактирование конфига

```bash
# Открыть конфиг
nano /etc/lvm/lvm.conf

# Найти секцию activation и добавить:
activation {
    thin_pool_autoextend_threshold = 80
    thin_pool_autoextend_percent = 20
}

# Или если секция уже есть, изменить значения:
# thin_pool_autoextend_threshold = 100  →  80
# thin_pool_autoextend_percent = 20     →  20

# Сохранить и перезапустить
systemctl restart lvm2-monitor
```

---

## 📊 Объяснение параметров

### **thin_pool_autoextend_threshold**

Процент заполненности, при котором запускается автоматическое расширение.

| Значение | Когда расширяется | Рекомендация |
|----------|-------------------|--------------|
| `100` | Никогда (по умолчанию) | ❌ Опасно |
| `80` | При 80% заполнения | ✅ Рекомендуется |
| `70` | При 70% заполнения | ✅ Консервативно |
| `90` | При 90% заполнения | ⚠️ Поздно |

**Рекомендация:** `80` - хороший баланс

### **thin_pool_autoextend_percent**

На сколько процентов расширить thin pool.

| Значение | Размер расширения | Пример |
|----------|-------------------|---------|
| `10` | +10% | 100GB → 110GB |
| `20` | +20% | 100GB → 120GB |
| `50` | +50% | 100GB → 150GB |

**Рекомендация:** `20` - разумное значение

---

## 🔍 Проверка текущей конфигурации

```bash
#!/bin/bash
# check-lvm-thin-pool-config.sh

echo "=== Current LVM Thin Pool Configuration ==="
echo ""

# Проверить конфиг
echo "[Configuration]"
grep -A 5 "activation {" /etc/lvm/lvm.conf | grep -E "thin_pool_autoextend"

echo ""

# Проверить thin pools
echo "[Thin Pools Status]"
lvs -o lv_name,vg_name,lv_attr,lv_size,data_percent,metadata_percent,pool_lv

echo ""

# Детальная информация
echo "[Detailed Thin Pool Info]"
lvdisplay | grep -A 10 "LV Pool"

echo ""

# Проверка мониторинга
echo "[LVM Monitor Service]"
systemctl status lvm2-monitor --no-pager
```

---

## 💡 Примеры использования

### Пример 1: Консервативная настройка

```bash
# Расширять рано и большими кусками
activation {
    thin_pool_autoextend_threshold = 70  # При 70%
    thin_pool_autoextend_percent = 30     # +30%
}
```

**Плюсы:**
- ✅ Больше запас
- ✅ Меньше риск заполнения

**Минусы:**
- ⚠️ Использует больше места
- ⚠️ Чаще расширяется

### Пример 2: Агрессивная настройка

```bash
# Расширять поздно и маленькими кусками
activation {
    thin_pool_autoextend_threshold = 90  # При 90%
    thin_pool_autoextend_percent = 10     # +10%
}
```

**Плюсы:**
- ✅ Экономит место
- ✅ Редкие расширения

**Минусы:**
- ⚠️ Больше риск заполнения
- ⚠️ Меньше времени на реакцию

### Пример 3: Рекомендуемая (сбалансированная)

```bash
# Баланс между безопасностью и эффективностью
activation {
    thin_pool_autoextend_threshold = 80  # При 80%
    thin_pool_autoextend_percent = 20     # +20%
}
```

---

## 🎯 Полный скрипт с проверками

```bash
#!/bin/bash
# configure-lvm-thin-pool-complete.sh

set -e

echo "=========================================="
echo "  LVM Thin Pool Auto-Extension Setup"
echo "=========================================="
echo ""

# Проверка прав
if [ "$EUID" -ne 0 ]; then 
    echo "❌ Please run as root"
    exit 1
fi

# Бэкап конфига
BACKUP_FILE="/etc/lvm/lvm.conf.backup.$(date +%Y%m%d_%H%M%S)"
echo "[1/5] Creating backup..."
cp /etc/lvm/lvm.conf "$BACKUP_FILE"
echo "✓ Backup created: $BACKUP_FILE"

# Проверка текущих настроек
echo ""
echo "[2/5] Checking current settings..."
CURRENT_THRESHOLD=$(grep "thin_pool_autoextend_threshold" /etc/lvm/lvm.conf | grep -v "^#" | awk '{print $3}' || echo "not set")
CURRENT_PERCENT=$(grep "thin_pool_autoextend_percent" /etc/lvm/lvm.conf | grep -v "^#" | awk '{print $3}' || echo "not set")

echo "  Current threshold: $CURRENT_THRESHOLD"
echo "  Current percent: $CURRENT_PERCENT"

# Применение настроек
echo ""
echo "[3/5] Applying new settings..."

# Удалить старые настройки (если есть)
sed -i '/thin_pool_autoextend_threshold/d' /etc/lvm/lvm.conf
sed -i '/thin_pool_autoextend_percent/d' /etc/lvm/lvm.conf

# Добавить новые настройки в секцию activation
if grep -q "activation {" /etc/lvm/lvm.conf; then
    # Секция activation уже существует
    sed -i '/activation {/a\    thin_pool_autoextend_threshold = 80\n    thin_pool_autoextend_percent = 20' /etc/lvm/lvm.conf
else
    # Создать новую секцию activation
    cat >> /etc/lvm/lvm.conf << 'EOF'

# Thin pool auto-extension
activation {
    thin_pool_autoextend_threshold = 80
    thin_pool_autoextend_percent = 20
}
EOF
fi

echo "✓ Settings applied"

# Проверка конфигурации
echo ""
echo "[4/5] Verifying configuration..."
if lvm dumpconfig activation | grep -q "thin_pool_autoextend_threshold=80"; then
    echo "✓ Configuration verified"
else
    echo "⚠️  Warning: Configuration may not be active"
fi

# Перезапуск сервиса
echo ""
echo "[5/5] Restarting LVM monitor..."
systemctl restart lvm2-monitor
systemctl enable lvm2-monitor

if systemctl is-active --quiet lvm2-monitor; then
    echo "✓ LVM monitor service restarted"
else
    echo "⚠️  Warning: LVM monitor service not running"
fi

# Итоговая информация
echo ""
echo "=========================================="
echo "  ✓ Configuration Complete!"
echo "=========================================="
echo ""
echo "New Settings:"
echo "  - Auto-extend threshold: 80%"
echo "  - Auto-extend percent: 20%"
echo ""
echo "What this means:"
echo "  When thin pool usage reaches 80%, it will automatically"
echo "  extend by 20% of current size."
echo ""
echo "Example:"
echo "  100GB thin pool at 80% usage (80GB used)"
echo "  → Auto-extends to 120GB (+20GB)"
echo ""
echo "Monitor thin pools:"
echo "  lvs -o lv_name,data_percent,metadata_percent"
echo ""
echo "Restore backup if needed:"
echo "  cp $BACKUP_FILE /etc/lvm/lvm.conf"
echo "  systemctl restart lvm2-monitor"
echo ""
```

---

## 📈 Мониторинг Thin Pools

### Проверка заполненности

```bash
#!/bin/bash
# monitor-thin-pools.sh

echo "=== Thin Pool Usage ==="
echo ""

# Показать все thin pools
lvs -o lv_name,vg_name,lv_size,data_percent,metadata_percent,lv_attr | grep "^  data\|^  LV"

echo ""
echo "Legend:"
echo "  data_percent   - Data usage percentage"
echo "  metadata_percent - Metadata usage percentage"
echo ""
echo "⚠️  Watch for:"
echo "  - Data > 80% → Pool will auto-extend"
echo "  - Data > 95% → Critical! Manual intervention needed"
echo "  - Metadata > 80% → Check metadata pool"
```

### Continuous monitoring

```bash
# Watch thin pool usage in real-time
watch -n 5 'lvs -o lv_name,data_percent,metadata_percent | grep data'
```

### Alert script

```bash
#!/bin/bash
# alert-thin-pool-usage.sh

THRESHOLD=85

lvs --noheadings -o data_percent | while read percent; do
    # Удалить десятичную точку
    percent_int=${percent%.*}
    
    if [ "$percent_int" -gt "$THRESHOLD" ]; then
        echo "⚠️  ALERT: Thin pool usage is ${percent}% (threshold: ${THRESHOLD}%)"
        # Можно добавить отправку email или webhook
    fi
done
```

---

## 🔧 Ручное расширение thin pool

Если нужно расширить вручную:

```bash
#!/bin/bash
# extend-thin-pool-manual.sh

POOL_NAME="data"
VG_NAME="pve"
EXTEND_SIZE="50G"  # или "+20%FREE"

echo "Extending thin pool: ${VG_NAME}/${POOL_NAME}"

# Расширить thin pool
lvextend -L+${EXTEND_SIZE} ${VG_NAME}/${POOL_NAME}

# Проверить результат
lvs -o lv_name,lv_size,data_percent ${VG_NAME}/${POOL_NAME}

echo "✓ Thin pool extended"
```

---

## 📋 Checklist после настройки

```
✅ Бэкап конфига создан
✅ thin_pool_autoextend_threshold = 80
✅ thin_pool_autoextend_percent = 20
✅ lvm2-monitor service запущен и enabled
✅ Конфигурация проверена (lvm dumpconfig)
✅ Warnings при создании LV пропали
✅ Мониторинг настроен
```

---

## 🎉 Проверка что warnings исчезли

```bash
# Создать тестовый LV и проверить warnings
lvcreate -L 1G -n test-lv pve

# Если warnings исчезли - всё работает!
# Удалить тестовый LV
lvremove -f pve/test-lv
```

---

## 🚨 Troubleshooting

### Warning всё еще появляется

```bash
# 1. Проверить что настройки применились
lvm dumpconfig activation | grep thin_pool

# 2. Перечитать конфиг
systemctl restart lvm2-monitor

# 3. Проверить синтаксис конфига
lvm dumpconfig > /dev/null
echo $?  # Должно быть 0
```

### LVM monitor не запускается

```bash
# Проверить логи
journalctl -u lvm2-monitor -n 50

# Перезапустить
systemctl restart lvm2-monitor

# Проверить статус
systemctl status lvm2-monitor
```

---

## 💾 Рекомендации для Proxmox

Для **Proxmox VE** с **local-lvm** storage:

```bash
# Рекомендуемые настройки
activation {
    thin_pool_autoextend_threshold = 80
    thin_pool_autoextend_percent = 20
    
    # Дополнительно для Proxmox
    monitoring = 1
    thin_pool_autoextend_metadata_threshold = 80
    thin_pool_autoextend_metadata_percent = 20
}
```

Это защитит как **data**, так и **metadata** thin pool.

---

## ✅ Итоговая команда (One-liner)

```bash
# Быстрое исправление
cp /etc/lvm/lvm.conf /etc/lvm/lvm.conf.backup && \
sed -i '/activation {/a\    thin_pool_autoextend_threshold = 80\n    thin_pool_autoextend_percent = 20' /etc/lvm/lvm.conf && \
systemctl restart lvm2-monitor && \
echo "✓ LVM thin pool auto-extension configured"
```

Готово! Warnings больше не будут появляться! 🎉
