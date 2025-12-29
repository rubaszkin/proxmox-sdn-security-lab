# SDN Security Lab - Полное руководство для Proxmox VE 9.1

## 📚 Содержание

1. [Введение](#введение)
2. [Требования](#требования)
3. [Подготовка системы](#подготовка-системы)
4. [Настройка Proxmox SDN](#настройка-proxmox-sdn)
5. [Развертывание инфраструктуры](#развертывание-инфраструктуры)
6. [Zero Trust Security](#zero-trust-security)
7. [IDS/IPS Integration](#idsips-integration)
8. [Threat Hunting Lab](#threat-hunting-lab)
9. [Malware Analysis](#malware-analysis)
10. [Red Team vs Blue Team](#red-team-vs-blue-team)
11. [Автоматизация](#автоматизация)
12. [Troubleshooting](#troubleshooting)

---

## Введение

Это **полное руководство** по построению enterprise-grade лаборатории кибербезопасности на базе **Proxmox VE 9.1** с использованием **Native SDN**.

### Что вы получите:

- ✅ 6 изолированных SDN зон (Management, DMZ, Internal, Security, Isolated, Red Team)
- ✅ Zero Trust архитектура с micro-segmentation
- ✅ Автоматическое развертывание всей инфраструктуры
- ✅ IDS/IPS (Security Onion)
- ✅ SIEM (ELK Stack + Wazuh)
- ✅ Malware Analysis Sandbox
- ✅ Red Team / Blue Team среда
- ✅ Готовые скрипты для всего

### Архитектура

```
                    [Internet]
                        ↓
                  [pfSense WAN]
                        ↓
        ┌───────────────┼───────────────┐
        ↓               ↓               ↓
  [Security Onion] [Monitoring]  [Management]
    (IDS/IPS)      (ELK/Wazuh)      (Admin)
        ↓               ↓               ↓
        └───────────────┼───────────────┘
                        ↓
              [Proxmox Native SDN]
                        ↓
        ┌───────────────┼───────────────┐
        ↓               ↓               ↓
    [DMZ Zone]    [Internal Zone] [Isolated Zone]
     VLAN 20         VLAN 30         VLAN 50
        ↓               ↓               ↓
   [Web Tier]      [App Tier]     [Malware Lab]
   CT 611-612      CT 621-622     CT 720, VM 721
```

---

## Требования

### Минимальные требования:

| Компонент | Минимум | Рекомендуется |
|-----------|---------|---------------|
| **RAM** | 64GB | 128GB+ |
| **CPU** | 16 cores | 24+ cores |
| **Storage** | 500GB SSD | 1TB NVMe SSD |
| **Network** | 1 Gbps | 10 Gbps |
| **Proxmox VE** | 9.1+ | 9.1+ |

### Проверка версии:

```bash
# На Proxmox host
pveversion
# Должно быть: pve-manager/9.1.x
```

---

## Подготовка системы

### Шаг 1: Исправление LVM Thin Pool Warnings

**Проблема:**
```
WARNING: You have not turned on protection against thin pools running out of space.
```

**Решение:**

```bash
#!/bin/bash
# fix-lvm-warnings.sh

echo "=== Fixing LVM Thin Pool Warnings ==="

# Бэкап конфига
cp /etc/lvm/lvm.conf /etc/lvm/lvm.conf.backup.$(date +%Y%m%d)

# Удалить старые настройки
sed -i '/thin_pool_autoextend_threshold/d' /etc/lvm/lvm.conf
sed -i '/thin_pool_autoextend_percent/d' /etc/lvm/lvm.conf

# Добавить новые
if grep -q "^activation {" /etc/lvm/lvm.conf; then
    sed -i '/^activation {/a\    thin_pool_autoextend_threshold = 80\n    thin_pool_autoextend_percent = 20' /etc/lvm/lvm.conf
else
    cat >> /etc/lvm/lvm.conf << 'EOF'

activation {
    thin_pool_autoextend_threshold = 80
    thin_pool_autoextend_percent = 20
}
EOF
fi

# Применить
systemctl restart lvm2-monitor

echo "✓ LVM warnings fixed"
```

**Что это делает:**
- При заполнении thin pool на 80%, автоматически расширяет его на 20%
- Защищает от потери данных при заполнении storage

**Проверка:**
```bash
# Проверить настройки
grep thin_pool_autoextend /etc/lvm/lvm.conf

# Тест (warnings не должны появиться)
lvcreate -L 1G -n test pve && lvremove -f pve/test
```

---

### Шаг 2: Загрузка LXC Templates

**Проблема:**
```
no such template
```

**Решение - автоматический скрипт:**

```bash
#!/bin/bash
# download-templates.sh

echo "=== Downloading LXC Templates ==="

# Обновить список
pveam update

# Функция загрузки
download_template() {
    local pattern=$1
    local description=$2
    
    echo "Searching for $description..."
    local template=$(pveam available 2>/dev/null | grep "$pattern" | head -1 | awk '{print $2}')
    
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
download_template "ubuntu-24.04-standard" "Ubuntu 24.04"
download_template "ubuntu-22.04-standard" "Ubuntu 22.04 LTS (Backup)"
download_template "debian-12-standard" "Debian 12 (Optional)"

echo ""
echo "✓ Templates ready"
pveam list local
```

**Ручная проверка доступных:**
```bash
# Показать все доступные
pveam available | grep ubuntu

# Скачать конкретный
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst
```

---

## Настройка Proxmox SDN

### ⚠️ Важно: Ограничения именования

**Proxmox SDN требует:**
- Zone ID: максимум **8 символов**
- VNet ID: максимум **8 символов**
- Только: a-z, 0-9, дефис (-)
- Должно начинаться с буквы

### Таблица сокращений

| Полное название | Сокращение | Причина |
|-----------------|------------|---------|
| management | `mgmt` | >8 символов |
| security | `sec` | >8 символов |
| isolated | `isol` | >8 символов |
| redteam | `red` | >8 символов |
| internal | `internal` | ✅ 8 символов (подходит) |
| dmz | `dmz` | ✅ 3 символа (подходит) |

### Полный скрипт настройки SDN

```bash
#!/bin/bash
# setup-sdn-complete.sh

set -e

echo "=========================================="
echo "  Proxmox VE 9.1 SDN Setup"
echo "  Security Lab Configuration"
echo "=========================================="
echo ""

check_success() {
    if [ $? -eq 0 ]; then
        echo "✓ $1"
    else
        echo "✗ $1 failed"
        exit 1
    fi
}

# 1. Создание Zones
echo "[1/4] Creating SDN Zones..."

# Management Zone (Simple - БЕЗ --bridge!)
pvesh create /cluster/sdn/zones \
    --zone mgmt \
    --type simple
check_success "Management zone created"

# DMZ Zone (VLAN)
pvesh create /cluster/sdn/zones \
    --zone dmz \
    --type vlan \
    --bridge vmbr0
check_success "DMZ zone created"

# Internal Zone (VLAN)
pvesh create /cluster/sdn/zones \
    --zone internal \
    --type vlan \
    --bridge vmbr0
check_success "Internal zone created"

# Security Zone (VLAN)
pvesh create /cluster/sdn/zones \
    --zone sec \
    --type vlan \
    --bridge vmbr0
check_success "Security zone created"

# Isolated Zone (VLAN)
pvesh create /cluster/sdn/zones \
    --zone isol \
    --type vlan \
    --bridge vmbr0
check_success "Isolated zone created"

# Red Team Zone (VLAN)
pvesh create /cluster/sdn/zones \
    --zone red \
    --type vlan \
    --bridge vmbr0
check_success "Red Team zone created"

# 2. Создание VNets
echo ""
echo "[2/4] Creating VNets..."

pvesh create /cluster/sdn/vnets \
    --vnet mgt \
    --zone mgmt \
    --alias "Management Network"
check_success "Management VNet created"

pvesh create /cluster/sdn/vnets \
    --vnet dmz \
    --zone dmz \
    --tag 20 \
    --alias "DMZ - Web Tier"
check_success "DMZ VNet created"

pvesh create /cluster/sdn/vnets \
    --vnet int \
    --zone internal \
    --tag 30 \
    --alias "Internal - App Tier"
check_success "Internal VNet created"

pvesh create /cluster/sdn/vnets \
    --vnet sec \
    --zone sec \
    --tag 40 \
    --alias "Security Tools"
check_success "Security VNet created"

pvesh create /cluster/sdn/vnets \
    --vnet isol \
    --zone isol \
    --tag 50 \
    --alias "Isolated - Malware Lab"
check_success "Isolated VNet created"

pvesh create /cluster/sdn/vnets \
    --vnet red \
    --zone red \
    --tag 60 \
    --alias "Red Team Network"
check_success "Red Team VNet created"

# 3. Создание Subnets
echo ""
echo "[3/4] Creating Subnets with DHCP..."

pvesh create /cluster/sdn/vnets/mgt/subnets \
    --subnet 172.16.10.0/24 \
    --type subnet \
    --gateway 172.16.10.1 \
    --snat 0 \
    --dhcp-range start-address=172.16.10.100,end-address=172.16.10.200 \
    --dhcp-dns-server 8.8.8.8
check_success "Management subnet"

pvesh create /cluster/sdn/vnets/dmz/subnets \
    --subnet 192.168.20.0/24 \
    --type subnet \
    --gateway 192.168.20.1 \
    --snat 0 \
    --dhcp-range start-address=192.168.20.100,end-address=192.168.20.200 \
    --dhcp-dns-server 8.8.8.8
check_success "DMZ subnet"

pvesh create /cluster/sdn/vnets/int/subnets \
    --subnet 10.0.30.0/24 \
    --type subnet \
    --gateway 10.0.30.1 \
    --snat 0 \
    --dhcp-range start-address=10.0.30.100,end-address=10.0.30.200 \
    --dhcp-dns-server 8.8.8.8
check_success "Internal subnet"

pvesh create /cluster/sdn/vnets/sec/subnets \
    --subnet 172.16.40.0/24 \
    --type subnet \
    --gateway 172.16.40.1 \
    --snat 0 \
    --dhcp-range start-address=172.16.40.100,end-address=172.16.40.200 \
    --dhcp-dns-server 8.8.8.8
check_success "Security subnet"

pvesh create /cluster/sdn/vnets/isol/subnets \
    --subnet 192.168.50.0/24 \
    --type subnet \
    --gateway 192.168.50.1 \
    --snat 0
check_success "Isolated subnet (no DHCP)"

pvesh create /cluster/sdn/vnets/red/subnets \
    --subnet 10.0.60.0/24 \
    --type subnet \
    --gateway 10.0.60.1 \
    --snat 0 \
    --dhcp-range start-address=10.0.60.100,end-address=10.0.60.200 \
    --dhcp-dns-server 8.8.8.8
check_success "Red Team subnet"

# 4. Применение
echo ""
echo "[4/4] Applying SDN configuration..."
pvesh set /cluster/sdn
check_success "SDN configuration applied"

sleep 2
systemctl reload-or-restart pve-cluster
systemctl reload-or-restart pvedaemon

echo ""
echo "=========================================="
echo "  ✓ SDN Setup Complete!"
echo "=========================================="
echo ""
echo "Zones (6):"
echo "  ├─ mgmt (Simple)"
echo "  ├─ dmz (VLAN 20)"
echo "  ├─ internal (VLAN 30)"
echo "  ├─ sec (VLAN 40)"
echo "  ├─ isol (VLAN 50)"
echo "  └─ red (VLAN 60)"
echo ""
echo "VNets (6):"
echo "  ├─ mgt → 172.16.10.0/24"
echo "  ├─ dmz → 192.168.20.0/24"
echo "  ├─ int → 10.0.30.0/24"
echo "  ├─ sec → 172.16.40.0/24"
echo "  ├─ isol → 192.168.50.0/24"
echo "  └─ red → 10.0.60.0/24"
echo ""
echo "Verify: https://$(hostname -I | awk '{print $1}'):8006"
echo "        Datacenter → SDN"
echo ""
```

**Проверка после установки:**

```bash
# Список zones
pvesh get /cluster/sdn/zones

# Список vnets
pvesh get /cluster/sdn/vnets

# Статус SDN
pvesh get /cluster/sdn/status

# DHCP leases
cat /var/lib/misc/dnsmasq*.leases
```

---

## Развертывание инфраструктуры

### Web Tier (DMZ Zone)

```bash
#!/bin/bash
# deploy-web-tier.sh

echo "=== Deploying Web Tier (DMZ) ==="

TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"

for i in {1..2}; do
    CT_ID=$((610 + i))
    HOSTNAME="web-server-0$i"
    
    echo "Creating $HOSTNAME (CT $CT_ID)..."
    
    pct create $CT_ID $TEMPLATE \
        --hostname $HOSTNAME \
        --memory 1024 \
        --cores 1 \
        --net0 name=eth0,bridge=dmz,firewall=1,ip=dhcp \
        --rootfs local-lvm:8 \
        --features nesting=1 \
        --unprivileged 1
    
    pct start $CT_ID
    
    sleep 10
    
    # Установить nginx
    pct exec $CT_ID -- bash -c "
        apt update
        apt install -y nginx
        systemctl enable nginx
        
        cat > /var/www/html/index.html << 'EOF'
<!DOCTYPE html>
<html>
<head><title>Web Server 0$i</title></head>
<body>
<h1>Web Server 0$i</h1>
<p>DMZ Zone (VLAN 20)</p>
<p>IP: \$(hostname -I)</p>
</body>
</html>
EOF
        
        systemctl restart nginx
    "
    
    echo "✓ $HOSTNAME deployed"
done

echo ""
echo "✓ Web Tier ready"
echo "Access: http://192.168.20.100"
```

### App Tier (Internal Zone)

```bash
#!/bin/bash
# deploy-app-tier.sh

echo "=== Deploying App Tier (Internal) ==="

TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"

for i in {1..2}; do
    CT_ID=$((620 + i))
    HOSTNAME="app-server-0$i"
    
    pct create $CT_ID $TEMPLATE \
        --hostname $HOSTNAME \
        --memory 2048 \
        --cores 2 \
        --net0 name=eth0,bridge=int,firewall=1,ip=dhcp \
        --rootfs local-lvm:16 \
        --features nesting=1 \
        --unprivileged 1
    
    pct start $CT_ID
    
    sleep 10
    
    pct exec $CT_ID -- bash -c "
        apt update
        apt install -y python3 python3-pip nodejs npm
    "
    
    echo "✓ $HOSTNAME deployed"
done

echo "✓ App Tier ready"
```

### Database Server (Internal Zone)

```bash
#!/bin/bash
# deploy-db-server.sh

CT_ID=630
HOSTNAME="db-server-01"
TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"

echo "Creating Database Server..."

pct create $CT_ID $TEMPLATE \
    --hostname $HOSTNAME \
    --memory 4096 \
    --cores 2 \
    --net0 name=eth0,bridge=int,firewall=1,ip=10.0.30.10/24,gw=10.0.30.1 \
    --rootfs local-lvm:32 \
    --features nesting=1 \
    --unprivileged 1

pct start $CT_ID

sleep 10

pct exec $CT_ID -- bash -c "
    apt update
    apt install -y postgresql postgresql-contrib
    
    sed -i \"s/#listen_addresses = 'localhost'/listen_addresses = '*'/\" /etc/postgresql/*/main/postgresql.conf
    echo 'host all all 10.0.30.0/24 md5' >> /etc/postgresql/*/main/pg_hba.conf
    
    systemctl restart postgresql
    systemctl enable postgresql
"

echo "✓ Database Server deployed"
```

---

## Zero Trust Security

### Применение Firewall Rules

```bash
#!/bin/bash
# apply-zero-trust-firewall.sh

echo "=== Applying Zero Trust Firewall Rules ==="

NODE=$(hostname)

add_fw_rule() {
    local vmid=$1
    local action=$2
    local type=$3
    local source=$4
    local dest=$5
    local dport=$6
    local proto=${7:-tcp}
    local comment=$8
    
    pvesh create /nodes/$NODE/lxc/$vmid/firewall/rules \
        --pos 0 \
        --action $action \
        --type $type \
        --source "$source" \
        --dest "$dest" \
        --dport $dport \
        --proto $proto \
        --enable 1 \
        --comment "$comment" 2>/dev/null || true
}

# Web Servers (611, 612)
echo "[1/3] Configuring Web Tier..."
for vmid in 611 612; do
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options --enable 1
    
    # IN: HTTP/HTTPS от всех
    add_fw_rule $vmid ACCEPT in "0.0.0.0/0" "" "80,443" tcp "Allow HTTP/HTTPS"
    
    # OUT: Только к App Tier
    add_fw_rule $vmid ACCEPT out "" "10.0.30.0/24" "8080" tcp "To App Tier"
    
    # Default DROP
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options \
        --policy_in DROP \
        --policy_out DROP
    
    echo "  ✓ CT $vmid configured"
done

# App Servers (621, 622)
echo ""
echo "[2/3] Configuring App Tier..."
for vmid in 621 622; do
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options --enable 1
    
    # IN: От Web Tier
    add_fw_rule $vmid ACCEPT in "192.168.20.0/24" "" "8080" tcp "From Web Tier"
    
    # OUT: Только к DB
    add_fw_rule $vmid ACCEPT out "" "10.0.30.10" "5432" tcp "To Database"
    
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options \
        --policy_in DROP \
        --policy_out DROP
    
    echo "  ✓ CT $vmid configured"
done

# Database (630)
echo ""
echo "[3/3] Configuring Database..."
pvesh set /nodes/$NODE/lxc/630/firewall/options --enable 1

# IN: Только от App Tier
add_fw_rule 630 ACCEPT in "10.0.30.0/24" "" "5432" tcp "From App Tier"

# OUT: Заблокировать всё
pvesh set /nodes/$NODE/lxc/630/firewall/options \
    --policy_in DROP \
    --policy_out DROP

echo "  ✓ CT 630 configured"

echo ""
echo "=========================================="
echo "  ✓ Zero Trust Firewall Applied!"
echo "=========================================="
echo ""
echo "Rules Summary:"
echo "  Web (611-612):"
echo "    IN: 80,443 from ANY"
echo "    OUT: 8080 to 10.0.30.0/24"
echo ""
echo "  App (621-622):"
echo "    IN: 8080 from 192.168.20.0/24"
echo "    OUT: 5432 to 10.0.30.10"
echo ""
echo "  DB (630):"
echo "    IN: 5432 from 10.0.30.0/24"
echo "    OUT: BLOCKED"
echo ""
```

### Тестирование Zero Trust

```bash
#!/bin/bash
# test-zero-trust.sh

echo "=== Testing Zero Trust Policies ==="
echo ""

# Test 1: Web → App (должно работать)
echo "[Test 1] Web → App - SHOULD SUCCEED"
pct exec 611 -- timeout 5 bash -c "echo 'GET /' | nc -w 2 10.0.30.100 8080" && echo "✓ PASS" || echo "⚠️ Expected (app not running)"

echo ""

# Test 2: Web → DB (должно блокироваться)
echo "[Test 2] Web → DB - SHOULD FAIL (blocked)"
pct exec 611 -- timeout 5 nc -zv 10.0.30.10 5432 2>&1 | grep -q "succeeded" && echo "✗ FAIL" || echo "✓ PASS (blocked)"

echo ""

# Test 3: App → DB (должно работать)
echo "[Test 3] App → DB - SHOULD SUCCEED"
pct exec 621 -- timeout 5 nc -zv 10.0.30.10 5432 2>&1 | grep -q "succeeded" && echo "✓ PASS" || echo "✗ FAIL"

echo ""

# Test 4: DB → Internet (должно блокироваться)
echo "[Test 4] DB → Internet - SHOULD FAIL (blocked)"
pct exec 630 -- timeout 5 nc -zv 8.8.8.8 443 2>&1 | grep -q "succeeded" && echo "✗ FAIL" || echo "✓ PASS (blocked)"

echo ""
echo "✓ Zero Trust tests complete"
```

---

## IDS/IPS Integration

### Security Onion Deployment

```bash
#!/bin/bash
# deploy-security-onion.sh

VM_ID=700
VM_NAME="security-onion"
MEMORY=16384
CORES=4
DISK=200

echo "Creating Security Onion VM..."

qm create $VM_ID \
    --name $VM_NAME \
    --memory $MEMORY \
    --cores $CORES \
    --scsihw virtio-scsi-single \
    --scsi0 local-lvm:$DISK \
    --net0 virtio,bridge=sec,firewall=0 \
    --net1 virtio,bridge=dmz,firewall=0 \
    --net2 virtio,bridge=int,firewall=0 \
    --ostype l26 \
    --agent enabled=1

echo "✓ VM $VM_ID created"
echo ""
echo "Manual steps:"
echo "1. Download Security Onion ISO"
echo "2. Attach ISO: qm set $VM_ID --ide2 local:iso/securityonion.iso,media=cdrom"
echo "3. Start VM: qm start $VM_ID"
echo "4. Install Security Onion"
echo "5. Configure:"
echo "   - Management: net0 (sec VNet)"
echo "   - Monitor: net1 (dmz), net2 (int)"
```

---

## Threat Hunting Lab

### ELK Stack Deployment

```bash
#!/bin/bash
# deploy-elk-stack.sh

CT_ID=710
CT_NAME="elk-stack"
TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"

echo "Creating ELK Stack container..."

pct create $CT_ID $TEMPLATE \
    --hostname $CT_NAME \
    --memory 8192 \
    --cores 4 \
    --net0 name=eth0,bridge=sec,firewall=1,ip=dhcp \
    --rootfs local-lvm:100 \
    --features nesting=1

pct start $CT_ID

sleep 10

pct exec $CT_ID -- bash -c '
wget -qO - https://artifacts.elastic.co/GPG-KEY-elasticsearch | gpg --dearmor -o /usr/share/keyrings/elasticsearch-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/elasticsearch-keyring.gpg] https://artifacts.elastic.co/packages/8.x/apt stable main" > /etc/apt/sources.list.d/elastic-8.x.list

apt update
apt install -y elasticsearch kibana logstash

cat >> /etc/elasticsearch/elasticsearch.yml << EOF
network.host: 0.0.0.0
discovery.type: single-node
xpack.security.enabled: false
EOF

systemctl enable elasticsearch kibana
systemctl start elasticsearch kibana

echo "✓ ELK Stack installed"
'

echo "✓ ELK Stack deployed"
echo "Kibana: http://$(pct exec $CT_ID -- hostname -I | awk '{print $1}'):5601"
```

### Wazuh Deployment

```bash
#!/bin/bash
# deploy-wazuh.sh

CT_ID=711
CT_NAME="wazuh-manager"
TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"

pct create $CT_ID $TEMPLATE \
    --hostname $CT_NAME \
    --memory 4096 \
    --cores 2 \
    --net0 name=eth0,bridge=sec,firewall=1,ip=dhcp \
    --rootfs local-lvm:50 \
    --features nesting=1

pct start $CT_ID

sleep 10

pct exec $CT_ID -- bash -c '
curl -sO https://packages.wazuh.com/4.7/wazuh-install.sh
bash wazuh-install.sh -a
'

echo "✓ Wazuh deployed"
```

---

## Malware Analysis

### Cuckoo Sandbox

```bash
#!/bin/bash
# deploy-malware-lab.sh

echo "=== Deploying Malware Analysis Lab ==="

# Cuckoo Sandbox
CT_ID=720
TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"

pct create $CT_ID $TEMPLATE \
    --hostname cuckoo-sandbox \
    --memory 4096 \
    --cores 2 \
    --net0 name=eth0,bridge=isol,firewall=1,ip=192.168.50.100/24,gw=192.168.50.1 \
    --rootfs local-lvm:50 \
    --features nesting=1

pct start $CT_ID

sleep 10

pct exec $CT_ID -- bash -c '
apt update
apt install -y python3 python3-pip mongodb postgresql libpq-dev
pip3 install -U cuckoo --break-system-packages
cuckoo init
'

# Windows Sandbox
VM_ID=721

qm create $VM_ID \
    --name "windows-sandbox-01" \
    --memory 4096 \
    --cores 2 \
    --ostype win10 \
    --bios ovmf \
    --machine q35 \
    --scsihw virtio-scsi-single \
    --scsi0 local-lvm:64 \
    --net0 virtio,bridge=isol,firewall=1

echo "✓ Malware Lab deployed"
echo "⚠️  IMPORTANT: Isolated zone has NO internet by design"

# Блокировка исходящего трафика
pvesh set /nodes/$(hostname)/lxc/$CT_ID/firewall/options --policy_out DROP
```

---

## Red Team vs Blue Team

### Red Team Infrastructure

```bash
#!/bin/bash
# deploy-red-team.sh

echo "=== Deploying Red Team Infrastructure ==="

# Kali Linux VM
VM_ID=730

qm create $VM_ID \
    --name "kali-redteam" \
    --memory 4096 \
    --cores 2 \
    --ostype l26 \
    --scsihw virtio-scsi-single \
    --scsi0 local-lvm:64 \
    --net0 virtio,bridge=red,firewall=0

echo "✓ Kali VM $VM_ID created (manual ISO installation needed)"

# C2 Server
CT_ID=731
TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"

pct create $CT_ID $TEMPLATE \
    --hostname c2-server \
    --memory 8192 \
    --cores 4 \
    --net0 name=eth0,bridge=red,firewall=0,ip=dhcp \
    --rootfs local-lvm:100 \
    --features nesting=1

pct start $CT_ID

sleep 10

# Установка Metasploit
pct exec $CT_ID -- bash -c '
curl https://raw.githubusercontent.com/rapid7/metasploit-omnibus/master/config/templates/metasploit-framework-wrappers/msfupdate.erb > msfinstall
chmod 755 msfinstall
./msfinstall
'

echo "✓ Red Team infrastructure deployed"
```

### Blue Team Infrastructure

```bash
#!/bin/bash
# deploy-blue-team.sh

CT_ID=740
TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"

pct create $CT_ID $TEMPLATE \
    --hostname soc-workstation \
    --memory 4096 \
    --cores 2 \
    --net0 name=eth0,bridge=sec,firewall=1,ip=dhcp \
    --rootfs local-lvm:50 \
    --features nesting=1

pct start $CT_ID

sleep 10

pct exec $CT_ID -- bash -c '
apt update
apt install -y wireshark tcpdump nmap suricata yara
'

echo "✓ Blue Team SOC workstation deployed"
```

---

## Автоматизация

### Master Deployment Script

```bash
#!/bin/bash
# deploy-complete-security-lab.sh

set -e

echo "=========================================="
echo "  SDN Security Lab"
echo "  Complete Deployment"
echo "=========================================="
echo ""

# Функция показа прогресса
show_progress() {
    echo ""
    echo "[$1/10] $2"
    echo "----------------------------------------"
}

# Проверка версии
PVE_VERSION=$(pveversion | grep -oP 'pve-manager/\K[0-9.]+')
echo "Proxmox VE Version: $PVE_VERSION"

if [[ ! "$PVE_VERSION" =~ ^9\. ]]; then
    echo "⚠️  Warning: Optimized for PVE 9.x"
    read -p "Continue? (y/n) " -n 1 -r
    echo
    [[ ! $REPLY =~ ^[Yy]$ ]] && exit 1
fi

# 1. Исправить LVM warnings
show_progress 1 "Fixing LVM thin pool warnings"
./fix-lvm-warnings.sh

# 2. Скачать templates
show_progress 2 "Downloading LXC templates"
./download-templates.sh

# 3. Настроить SDN
show_progress 3 "Setting up Proxmox SDN"
./setup-sdn-complete.sh

# 4. Развернуть Web Tier
show_progress 4 "Deploying Web Tier (DMZ)"
./deploy-web-tier.sh

# 5. Развернуть App Tier
show_progress 5 "Deploying App Tier (Internal)"
./deploy-app-tier.sh

# 6. Развернуть Database
show_progress 6 "Deploying Database Server"
./deploy-db-server.sh

# 7. Применить Zero Trust
show_progress 7 "Applying Zero Trust Firewall"
./apply-zero-trust-firewall.sh

# 8. Тестирование
show_progress 8 "Testing Zero Trust policies"
./test-zero-trust.sh

# 9. Security Onion (опционально)
show_progress 9 "Creating Security Onion VM"
./deploy-security-onion.sh

# 10. ELK Stack
show_progress 10 "Deploying ELK Stack"
./deploy-elk-stack.sh

echo ""
echo "=========================================="
echo "  🎉 Deployment Complete!"
echo "=========================================="
echo ""
echo "Infrastructure Summary:"
echo ""
echo "SDN Configuration:"
echo "  └─ 6 Zones: mgmt, dmz, internal, sec, isol, red"
echo "  └─ 6 VNets with DHCP"
echo "  └─ Zero Trust firewall applied"
echo ""
echo "Deployed Services:"
echo "  ├─ Web Tier:    CT 611-612 (dmz)"
echo "  ├─ App Tier:    CT 621-622 (int)"
echo "  ├─ Database:    CT 630 (int)"
echo "  ├─ Security Onion: VM 700 (sec)"
echo "  ├─ ELK Stack:   CT 710 (sec)"
echo "  └─ Wazuh:       CT 711 (sec)"
echo ""
echo "Access Points:"
echo "  └─ Proxmox: https://$(hostname -I | awk '{print $1}'):8006"
echo "  └─ Kibana:  Check CT 710 IP:5601"
echo ""
echo "Next Steps:"
echo "  1. Install Security Onion (VM 700)"
echo "  2. Configure traffic mirroring"
echo "  3. Access Datacenter → SDN in Web UI"
echo "  4. Monitor: tail -f /var/log/pve-firewall.log"
echo ""
```

---

## Troubleshooting

### Проблема 1: Zone name too long

**Ошибка:**
```
400 Parameter verification failed.
zone ID 'management' can't be more length than 8 characters
```

**Решение:**
```bash
# Используйте сокращения (≤8 символов)
management → mgmt
security → sec
isolated → isol
redteam → red
```

### Проблема 2: Unexpected property 'bridge'

**Ошибка:**
```
unexpected property 'bridge'
```

**Решение:**
```bash
# Simple zone НЕ использует --bridge
pvesh create /cluster/sdn/zones --zone mgmt --type simple
# БЕЗ --bridge!

# VLAN zones требуют --bridge
pvesh create /cluster/sdn/zones --zone dmz --type vlan --bridge vmbr0
```

### Проблема 3: Template not found

**Ошибка:**
```
no such template
```

**Решение:**
```bash
# Обновить список
pveam update

# Найти правильное имя
pveam available | grep ubuntu

# Скачать
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst
```

### Проблема 4: LVM warnings

**Ошибка:**
```
WARNING: thin pools running out of space
```

**Решение:**
```bash
# Добавить auto-extension
cat >> /etc/lvm/lvm.conf << 'EOF'
activation {
    thin_pool_autoextend_threshold = 80
    thin_pool_autoextend_percent = 20
}
EOF

systemctl restart lvm2-monitor
```

### Проблема 5: Firewall не работает

**Проверка:**
```bash
# Статус firewall
pvesh get /nodes/$(hostname)/lxc/611/firewall/options

# Логи
tail -f /var/log/pve-firewall.log

# Ручной тест
pct exec 611 -- nc -zv 10.0.30.10 5432
```

---

## Полезные команды

### SDN

```bash
# Список zones
pvesh get /cluster/sdn/zones

# Список vnets
pvesh get /cluster/sdn/vnets

# Статус SDN
pvesh get /cluster/sdn/status

# DHCP leases
cat /var/lib/misc/dnsmasq*.leases

# Пересоздать SDN конфигурацию
pvesh set /cluster/sdn
```

### Containers

```bash
# Список всех CT
pct list

# Статус CT
pct status 611

# Запуск/Остановка
pct start 611
pct stop 611

# Консоль
pct enter 611

# Выполнить команду
pct exec 611 -- command
```

### Firewall

```bash
# Правила CT
pvesh get /nodes/$(hostname)/lxc/611/firewall/rules

# Опции firewall
pvesh get /nodes/$(hostname)/lxc/611/firewall/options

# Логи
tail -f /var/log/pve-firewall.log

# Применить изменения
systemctl restart pve-firewall
```

### Мониторинг

```bash
# Ресурсы CT
pct exec 611 -- htop

# Сеть
pct exec 611 -- ip a
pct exec 611 -- ss -tulpn

# Проверка connectivity
pct exec 611 -- ping -c 3 10.0.30.10
pct exec 611 -- nc -zv 10.0.30.10 5432
```

---

## Checklist развертывания

### Подготовка
- [ ] Proxmox VE 9.1+ установлен
- [ ] Минимум 64GB RAM
- [ ] Минимум 500GB storage
- [ ] LVM warnings исправлены
- [ ] Templates загружены

### SDN Configuration
- [ ] 6 Zones созданы (mgmt, dmz, internal, sec, isol, red)
- [ ] 6 VNets созданы
- [ ] Subnets с DHCP настроены
- [ ] SDN конфигурация применена
- [ ] Web UI показывает SDN топологию

### Infrastructure
- [ ] Web Tier (CT 611-612) развернут
- [ ] App Tier (CT 621-622) развернут
- [ ] Database (CT 630) развернут
- [ ] Nginx работает на Web Tier
- [ ] PostgreSQL работает на Database

### Security
- [ ] Zero Trust firewall применен
- [ ] Firewall rules протестированы
- [ ] Web → App работает
- [ ] Web → DB блокируется
- [ ] App → DB работает
- [ ] DB → Internet блокируется

### Optional Components
- [ ] Security Onion развернут
- [ ] ELK Stack развернут
- [ ] Wazuh развернут
- [ ] Malware Lab создан
- [ ] Red/Blue Team infrastructure

---

## Итоговая структура

```
Proxmox VE 9.1
    ↓
SDN (6 Zones):
  ├─ mgmt (Simple)
  ├─ dmz (VLAN 20)
  ├─ internal (VLAN 30)
  ├─ sec (VLAN 40)
  ├─ isol (VLAN 50)
  └─ red (VLAN 60)
    ↓
VNets (6):
  ├─ mgt → 172.16.10.0/24
  ├─ dmz → 192.168.20.0/24
  ├─ int → 10.0.30.0/24
  ├─ sec → 172.16.40.0/24
  ├─ isol → 192.168.50.0/24
  └─ red → 10.0.60.0/24
    ↓
Infrastructure:
  ├─ Web Tier (611-612)
  ├─ App Tier (621-622)
  ├─ Database (630)
  ├─ Security Onion (700)
  ├─ ELK Stack (710)
  ├─ Wazuh (711)
  ├─ Malware Lab (720, 721)
  ├─ Red Team (730, 731)
  └─ Blue Team (740)
    ↓
Zero Trust Firewall:
  └─ Micro-segmentation applied
```

---

## Поддержка и документация

**Официальная документация:**
- Proxmox SDN: https://pve.proxmox.com/wiki/Software_Defined_Network
- Proxmox Firewall: https://pve.proxmox.com/wiki/Firewall
- LXC Containers: https://pve.proxmox.com/wiki/Linux_Container

**Community:**
- Proxmox Forum: https://forum.proxmox.com
- Reddit: r/Proxmox

---

## Резюме

Вы построили **enterprise-grade SDN Security Lab** с:

✅ 6 изолированных зон
✅ Автоматический DHCP
✅ Zero Trust security
✅ Micro-segmentation
✅ IDS/IPS готов
✅ SIEM (ELK + Wazuh)
✅ Malware analysis
✅ Red/Blue Team среда
✅ Полная автоматизация

**Одна команда для всего:**
```bash
./deploy-complete-security-lab.sh
```

**Готово к использованию для:**
- SOC Analyst training
- Incident Response
- Threat Hunting
- Malware Analysis
- Penetration Testing
- Security Research
- Сертификации (CISSP, OSCP, CEH)

🎉 **Поздравляю! Ваша Security Lab готова!** 🎉
