# Proxmox VE 9.1 SDN - Quick Reference

## ⚠️ ВАЖНО: Ограничения именования

**Proxmox SDN имеет строгие ограничения:**
- Zone ID: **максимум 8 символов**
- VNet ID: **максимум 8 символов**
- Только: a-z, 0-9, дефис (-)
- Должно начинаться с буквы

---

## 📋 Правильные имена для лаборатории

### Zones (максимум 8 символов)

| Назначение | Zone ID | Type | Bridge |
|------------|---------|------|--------|
| Management | `mgmt` | simple | vmbr0 |
| DMZ | `dmz` | vlan | vmbr0 |
| Internal | `internal` | vlan | vmbr0 |
| Security | `sec` | vlan | vmbr0 |
| Isolated | `isol` | vlan | vmbr0 |
| Red Team | `red` | vlan | vmbr0 |

### VNets (максимум 8 символов)

| Назначение | VNet ID | Zone | VLAN | Subnet |
|------------|---------|------|------|--------|
| Management | `mgt` | mgmt | - | 172.16.10.0/24 |
| DMZ | `dmz` | dmz | 20 | 192.168.20.0/24 |
| Internal | `int` | internal | 30 | 10.0.30.0/24 |
| Security | `sec` | sec | 40 | 172.16.40.0/24 |
| Isolated | `isol` | isol | 50 | 192.168.50.0/24 |
| Red Team | `red` | red | 60 | 10.0.60.0/24 |

---

## 🚀 Исправленный скрипт установки

```bash
#!/bin/bash
# setup-sdn-fixed.sh - С ПРАВИЛЬНЫМИ ИМЕНАМИ

# 1. Zones (максимум 8 символов!)
# ВАЖНО: simple zone НЕ требует --bridge
pvesh create /cluster/sdn/zones --zone mgmt --type simple

# VLAN zones требуют --bridge
pvesh create /cluster/sdn/zones --zone dmz --type vlan --bridge vmbr0
pvesh create /cluster/sdn/zones --zone internal --type vlan --bridge vmbr0
pvesh create /cluster/sdn/zones --zone sec --type vlan --bridge vmbr0
pvesh create /cluster/sdn/zones --zone isol --type vlan --bridge vmbr0
pvesh create /cluster/sdn/zones --zone red --type vlan --bridge vmbr0

# 2. VNets (максимум 8 символов!)
pvesh create /cluster/sdn/vnets --vnet mgt --zone mgmt
pvesh create /cluster/sdn/vnets --vnet dmz --zone dmz --tag 20
pvesh create /cluster/sdn/vnets --vnet int --zone internal --tag 30
pvesh create /cluster/sdn/vnets --vnet sec --zone sec --tag 40
pvesh create /cluster/sdn/vnets --vnet isol --zone isol --tag 50
pvesh create /cluster/sdn/vnets --vnet red --zone red --tag 60

# 3. Subnets
pvesh create /cluster/sdn/vnets/mgt/subnets \
  --subnet 172.16.10.0/24 --gateway 172.16.10.1 \
  --dhcp-range start-address=172.16.10.100,end-address=172.16.10.200

pvesh create /cluster/sdn/vnets/dmz/subnets \
  --subnet 192.168.20.0/24 --gateway 192.168.20.1 \
  --dhcp-range start-address=192.168.20.100,end-address=192.168.20.200

pvesh create /cluster/sdn/vnets/int/subnets \
  --subnet 10.0.30.0/24 --gateway 10.0.30.1 \
  --dhcp-range start-address=10.0.30.100,end-address=10.0.30.200

pvesh create /cluster/sdn/vnets/sec/subnets \
  --subnet 172.16.40.0/24 --gateway 172.16.40.1 \
  --dhcp-range start-address=172.16.40.100,end-address=172.16.40.200

pvesh create /cluster/sdn/vnets/isol/subnets \
  --subnet 192.168.50.0/24 --gateway 192.168.50.1
  # NO DHCP for isolated

pvesh create /cluster/sdn/vnets/red/subnets \
  --subnet 10.0.60.0/24 --gateway 10.0.60.1 \
  --dhcp-range start-address=10.0.60.100,end-address=10.0.60.200

# 4. Apply
pvesh set /cluster/sdn

echo "✓ SDN configured with correct names"
```

---

## 💡 Использование в VM/CT

### Создание VM с правильным VNet

```bash
# Management VNet
qm create 500 --name management-vm --net0 virtio,bridge=mgt

# DMZ VNet
qm create 611 --name web-server-01 --net0 virtio,bridge=dmz

# Internal VNet
qm create 621 --name app-server-01 --net0 virtio,bridge=int

# Security VNet
qm create 700 --name security-onion --net0 virtio,bridge=sec

# Isolated VNet
qm create 720 --name malware-sandbox --net0 virtio,bridge=isol

# Red Team VNet
qm create 730 --name kali-linux --net0 virtio,bridge=red
```

### Создание LXC с правильным VNet

```bash
# Web Server в DMZ
pct create 611 ubuntu-24.04.tar.zst \
  --hostname web-01 \
  --net0 name=eth0,bridge=dmz,ip=dhcp

# App Server в Internal
pct create 621 ubuntu-24.04.tar.zst \
  --hostname app-01 \
  --net0 name=eth0,bridge=int,ip=dhcp

# Database в Internal (static IP)
pct create 630 ubuntu-24.04.tar.zst \
  --hostname db-01 \
  --net0 name=eth0,bridge=int,ip=10.0.30.10/24,gw=10.0.30.1
```

---

## 🔍 Проверка конфигурации

```bash
# Список zones
pvesh get /cluster/sdn/zones

# Список VNets
pvesh get /cluster/sdn/vnets

# Проверка конкретного VNet
pvesh get /cluster/sdn/vnets/dmz

# DHCP leases
cat /var/lib/misc/dnsmasq*.leases

# Статус SDN
pvesh get /cluster/sdn/status
```

---

## ❌ Типичные ошибки

### Ошибка: "zone ID can't be more length than 8 characters"

```bash
# ❌ НЕПРАВИЛЬНО:
pvesh create /cluster/sdn/zones --zone management ...

# ✅ ПРАВИЛЬНО:
pvesh create /cluster/sdn/zones --zone mgmt ...
```

### Ошибка: "vnet ID can't be more length than 8 characters"

```bash
# ❌ НЕПРАВИЛЬНО:
pvesh create /cluster/sdn/vnets --vnet management ...

# ✅ ПРАВИЛЬНО:
pvesh create /cluster/sdn/vnets --vnet mgt ...
```

### Ошибка: "invalid format - must start with a letter"

```bash
# ❌ НЕПРАВИЛЬНО:
pvesh create /cluster/sdn/zones --zone 1-mgmt ...

# ✅ ПРАВИЛЬНО:
pvesh create /cluster/sdn/zones --zone mgmt1 ...
```

---

## 📊 Таблица сокращений

| Полное название | Сокращение | Причина |
|-----------------|------------|---------|
| management | `mgmt` или `mgt` | > 8 символов |
| security | `sec` | > 8 символов |
| isolated | `isol` | > 8 символов |
| redteam | `red` | > 8 символов |
| internal | `internal` | ✅ Подходит (8 символов) |
| dmz | `dmz` | ✅ Подходит (3 символа) |

---

## 🎯 Быстрая справка команд

```bash
# СОЗДАНИЕ
pvesh create /cluster/sdn/zones --zone <ID> --type <simple|vlan> --bridge vmbr0
pvesh create /cluster/sdn/vnets --vnet <ID> --zone <zone-id> --tag <vlan>
pvesh create /cluster/sdn/vnets/<vnet-id>/subnets --subnet <cidr> --gateway <ip>

# ПРОСМОТР
pvesh get /cluster/sdn/zones
pvesh get /cluster/sdn/vnets
pvesh get /cluster/sdn/vnets/<vnet-id>/subnets

# УДАЛЕНИЕ
pvesh delete /cluster/sdn/vnets/<vnet-id>/subnets/<subnet-cidr>
pvesh delete /cluster/sdn/vnets/<vnet-id>
pvesh delete /cluster/sdn/zones/<zone-id>

# ПРИМЕНЕНИЕ
pvesh set /cluster/sdn
```

---

## ✅ Финальная схема

```
Proxmox SDN (максимум 8 символов!)
    ↓
Zones:
  ├─ mgmt (simple)
  ├─ dmz (vlan)
  ├─ internal (vlan) 
  ├─ sec (vlan)
  ├─ isol (vlan)
  └─ red (vlan)
    ↓
VNets:
  ├─ mgt → 172.16.10.0/24
  ├─ dmz → 192.168.20.0/24 (VLAN 20)
  ├─ int → 10.0.30.0/24 (VLAN 30)
  ├─ sec → 172.16.40.0/24 (VLAN 40)
  ├─ isol → 192.168.50.0/24 (VLAN 50)
  └─ red → 10.0.60.0/24 (VLAN 60)
```

---

## 🔧 Если нужно переименовать существующие

```bash
# 1. Удалить старые VNets
pvesh delete /cluster/sdn/vnets/management
pvesh delete /cluster/sdn/vnets/security
pvesh delete /cluster/sdn/vnets/isolated
pvesh delete /cluster/sdn/vnets/redteam

# 2. Удалить старые Zones
pvesh delete /cluster/sdn/zones/management
pvesh delete /cluster/sdn/zones/security
pvesh delete /cluster/sdn/zones/isolated
pvesh delete /cluster/sdn/zones/redteam

# 3. Создать новые с правильными именами
./setup-sdn-fixed.sh

# 4. Apply
pvesh set /cluster/sdn
```

---

## 📝 Важные замечания

1. **Zone ID и VNet ID - РАЗНЫЕ пространства имен**
   - Можно иметь zone `dmz` и vnet `dmz`
   - Но лучше различать для ясности

2. **Нельзя переименовать Zone/VNet**
   - Нужно удалить и создать заново
   - Сначала удалить все VNets в Zone
   - Потом удалить Zone

3. **VLAN tags не имеют ограничений**
   - Могут быть 1-4094
   - Не связаны с именами

4. **Alias может быть любой длины**
   - Используйте для описательных имен
   - `--alias "Management Network"`

---

## 🎉 Готово!

Теперь все имена соответствуют требованиям Proxmox SDN:
- ✅ Максимум 8 символов
- ✅ Только буквы, цифры, дефис
- ✅ Начинаются с буквы

**Запускайте:** `./setup-sdn-fixed.sh` 🚀
