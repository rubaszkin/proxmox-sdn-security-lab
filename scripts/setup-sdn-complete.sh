#!/bin/bash
# setup-sdn-pve91-fixed.sh
# Правильная настройка Proxmox VE 9.1 SDN для Security Lab

set -e

echo "=========================================="
echo "  Proxmox VE 9.1 SDN Setup (FIXED)"
echo "  Security Lab Configuration"
echo "=========================================="
echo ""

# Функция для проверки успешности команды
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

# Management Zone (Simple)
# ВАЖНО: simple type НЕ использует --bridge
pvesh create /cluster/sdn/zones \
    --zone mgmt \
    --type simple
check_success "Management zone created"

# DMZ Zone (VLAN-aware)
pvesh create /cluster/sdn/zones \
    --zone dmz \
    --type vlan \
    --bridge vmbr0
check_success "DMZ zone created"

# Internal Zone (VLAN-aware)
pvesh create /cluster/sdn/zones \
    --zone internal \
    --type vlan \
    --bridge vmbr0
check_success "Internal zone created"

# Security Zone (VLAN-aware)
pvesh create /cluster/sdn/zones \
    --zone sec \
    --type vlan \
    --bridge vmbr0
check_success "Security zone created"

# Isolated Zone (VLAN - air-gapped)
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

# Management VNet (no VLAN tag for simple zone)
pvesh create /cluster/sdn/vnets \
    --vnet mgt \
    --zone mgmt \
    --alias "Management Network"
check_success "Management VNet created"

# DMZ VNet
pvesh create /cluster/sdn/vnets \
    --vnet dmz \
    --zone dmz \
    --tag 20 \
    --alias "DMZ - Web Tier"
check_success "DMZ VNet created"

# Internal VNet
pvesh create /cluster/sdn/vnets \
    --vnet int \
    --zone internal \
    --tag 30 \
    --alias "Internal - App Tier"
check_success "Internal VNet created"

# Security VNet
pvesh create /cluster/sdn/vnets \
    --vnet sec \
    --zone sec \
    --tag 40 \
    --alias "Security Tools"
check_success "Security VNet created"

# Isolated VNet (Malware Lab)
pvesh create /cluster/sdn/vnets \
    --vnet isol \
    --zone isol \
    --tag 50 \
    --alias "Isolated - Malware Lab"
check_success "Isolated VNet created"

# Red Team VNet
pvesh create /cluster/sdn/vnets \
    --vnet red \
    --zone red \
    --tag 60 \
    --alias "Red Team Network"
check_success "Red Team VNet created"

# 3. Создание Subnets с DHCP
echo ""
echo "[3/4] Creating Subnets with DHCP..."

# Management Subnet
pvesh create /cluster/sdn/vnets/mgt/subnets \
    --subnet 172.16.10.0/24 \
    --type subnet \
    --gateway 172.16.10.1 \
    --snat 0 \
    --dhcp-range start-address=172.16.10.100,end-address=172.16.10.200 \
    --dhcp-dns-server 8.8.8.8
check_success "Management subnet created"

# DMZ Subnet
pvesh create /cluster/sdn/vnets/dmz/subnets \
    --subnet 192.168.20.0/24 \
    --type subnet \
    --gateway 192.168.20.1 \
    --snat 0 \
    --dhcp-range start-address=192.168.20.100,end-address=192.168.20.200 \
    --dhcp-dns-server 8.8.8.8
check_success "DMZ subnet created"

# Internal Subnet
pvesh create /cluster/sdn/vnets/int/subnets \
    --subnet 10.0.30.0/24 \
    --type subnet \
    --gateway 10.0.30.1 \
    --snat 0 \
    --dhcp-range start-address=10.0.30.100,end-address=10.0.30.200 \
    --dhcp-dns-server 8.8.8.8
check_success "Internal subnet created"

# Security Subnet
pvesh create /cluster/sdn/vnets/sec/subnets \
    --subnet 172.16.40.0/24 \
    --type subnet \
    --gateway 172.16.40.1 \
    --snat 0 \
    --dhcp-range start-address=172.16.40.100,end-address=172.16.40.200 \
    --dhcp-dns-server 8.8.8.8
check_success "Security subnet created"

# Isolated Subnet (NO DHCP for security)
pvesh create /cluster/sdn/vnets/isol/subnets \
    --subnet 192.168.50.0/24 \
    --type subnet \
    --gateway 192.168.50.1 \
    --snat 0
check_success "Isolated subnet created (no DHCP)"

# Red Team Subnet
pvesh create /cluster/sdn/vnets/red/subnets \
    --subnet 10.0.60.0/24 \
    --type subnet \
    --gateway 10.0.60.1 \
    --snat 0 \
    --dhcp-range start-address=10.0.60.100,end-address=10.0.60.200 \
    --dhcp-dns-server 8.8.8.8
check_success "Red Team subnet created"

# 4. Применение конфигурации
echo ""
echo "[4/4] Applying SDN configuration..."
pvesh set /cluster/sdn
check_success "SDN configuration applied"

# Небольшая пауза для применения конфигурации
sleep 2

# Перезапуск сетевых сервисов
echo ""
echo "Restarting networking services..."
systemctl reload-or-restart pve-cluster
systemctl reload-or-restart pvedaemon
systemctl reload-or-restart pveproxy

echo ""
echo "=========================================="
echo "  ✓ SDN Setup Complete!"
echo "=========================================="
echo ""
echo "Created Infrastructure:"
echo ""
echo "Zones (6):"
echo "  ├─ mgmt (Simple) - no VLAN"
echo "  ├─ dmz (VLAN) - bridge vmbr0"
echo "  ├─ internal (VLAN) - bridge vmbr0"
echo "  ├─ sec (VLAN) - bridge vmbr0"
echo "  ├─ isol (VLAN) - bridge vmbr0"
echo "  └─ red (VLAN) - bridge vmbr0"
echo ""
echo "VNets (6):"
echo "  ├─ mgt → 172.16.10.0/24 (DHCP: .100-.200)"
echo "  ├─ dmz → 192.168.20.0/24, VLAN 20 (DHCP: .100-.200)"
echo "  ├─ int → 10.0.30.0/24, VLAN 30 (DHCP: .100-.200)"
echo "  ├─ sec → 172.16.40.0/24, VLAN 40 (DHCP: .100-.200)"
echo "  ├─ isol → 192.168.50.0/24, VLAN 50 (No DHCP)"
echo "  └─ red → 10.0.60.0/24, VLAN 60 (DHCP: .100-.200)"
echo ""
echo "Verify in Web UI:"
echo "  https://$(hostname -I | awk '{print $1}'):8006"
echo "  Datacenter → SDN → Zones / VNets / Subnets"
echo ""
echo "Check SDN status:"
echo "  pvesh get /cluster/sdn/zones"
echo "  pvesh get /cluster/sdn/vnets"
echo "  pvesh get /cluster/sdn/status"
echo ""
echo "Next: Deploy VMs/CTs using these VNets"
echo "  Example: qm create 100 --net0 virtio,bridge=dmz"
echo "  Example: pct create 200 ... --net0 name=eth0,bridge=int,ip=dhcp"
echo ""
