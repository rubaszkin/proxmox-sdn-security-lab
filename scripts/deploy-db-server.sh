#!/bin/bash
# deploy-db-server.sh
# Deploy PostgreSQL database server in Internal zone

set -e

echo "=========================================="
echo "  Deploying Database Server"
echo "=========================================="
echo ""

# Configuration
CT_ID=630
HOSTNAME="db-server-01"
TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"
VNET="int"
STATIC_IP="10.0.30.10"
GATEWAY="10.0.30.1"

# Check if template exists
if ! pveam list local | grep -q "ubuntu-24.04"; then
    echo "⚠️  Ubuntu 24.04 not found, trying 22.04..."
    TEMPLATE="local:vztmpl/ubuntu-22.04-standard_22.04-1_amd64.tar.zst"
fi

echo "Using template: $TEMPLATE"
echo ""

# Check if container exists
if pct status $CT_ID &>/dev/null; then
    echo "⚠️  CT $CT_ID already exists!"
    read -p "Destroy and recreate? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        pct stop $CT_ID 2>/dev/null || true
        pct destroy $CT_ID
    else
        echo "Exiting..."
        exit 0
    fi
fi

# Create container
echo "[1/4] Creating container..."
pct create $CT_ID $TEMPLATE \
    --hostname $HOSTNAME \
    --memory 4096 \
    --cores 2 \
    --net0 name=eth0,bridge=$VNET,firewall=1,ip=${STATIC_IP}/24,gw=$GATEWAY \
    --rootfs local-lvm:32 \
    --features nesting=1 \
    --unprivileged 1 \
    --onboot 1

echo "✓ Container created with static IP: $STATIC_IP"

# Start container
echo ""
echo "[2/4] Starting container..."
pct start $CT_ID
sleep 15

# Install PostgreSQL
echo ""
echo "[3/4] Installing PostgreSQL..."
pct exec $CT_ID -- bash -c '
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq postgresql postgresql-contrib
    
    # Configure PostgreSQL
    PG_VERSION=$(ls /etc/postgresql/)
    PG_CONF="/etc/postgresql/$PG_VERSION/main/postgresql.conf"
    PG_HBA="/etc/postgresql/$PG_VERSION/main/pg_hba.conf"
    
    # Allow connections from internal network
    sed -i "s/#listen_addresses = '\''localhost'\''/listen_addresses = '\''*'\''/" "$PG_CONF"
    
    # Add network access rule
    echo "host all all 10.0.30.0/24 md5" >> "$PG_HBA"
    
    # Restart PostgreSQL
    systemctl restart postgresql
    systemctl enable postgresql
    
    echo "✓ PostgreSQL installed and configured"
' 2>/dev/null

echo "✓ PostgreSQL ready"

# Create test database
echo ""
echo "[4/4] Creating test database..."
pct exec $CT_ID -- sudo -u postgres psql -c "CREATE DATABASE securitylab;" 2>/dev/null || true
pct exec $CT_ID -- sudo -u postgres psql -c "CREATE USER labuser WITH PASSWORD 'changeme';" 2>/dev/null || true
pct exec $CT_ID -- sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE securitylab TO labuser;" 2>/dev/null || true

echo "✓ Test database created"

# Summary
echo ""
echo "=========================================="
echo "  ✓ Database Server Deployed!"
echo "=========================================="
echo ""
echo "Server details:"
echo "  Container ID: $CT_ID"
echo "  Hostname: $HOSTNAME"
echo "  IP Address: $STATIC_IP"
echo "  Network: Internal (VLAN 30)"
echo ""
echo "PostgreSQL:"
echo "  ✓ Installed and running"
echo "  ✓ Listening on all interfaces"
echo "  ✓ Network access: 10.0.30.0/24"
echo ""
echo "Test database:"
echo "  Database: securitylab"
echo "  User: labuser"
echo "  Password: changeme"
echo ""
echo "Connection string:"
echo "  postgresql://labuser:changeme@${STATIC_IP}:5432/securitylab"
echo ""
echo "⚠️  IMPORTANT: Change default password in production!"
echo ""
echo "Test connection from app tier:"
echo "  pct exec 621 -- psql -h $STATIC_IP -U labuser -d securitylab"
echo ""
echo "Next step:"
echo "  ./apply-zero-trust-firewall.sh"
echo ""
