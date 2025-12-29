#!/bin/bash
# deploy-app-tier.sh
# Deploy application servers in Internal zone

set -e

echo "=========================================="
echo "  Deploying App Tier (Internal Zone)"
echo "=========================================="
echo ""

# Configuration
TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"
START_ID=621
COUNT=2
VNET="int"

# Check if template exists
if ! pveam list local | grep -q "ubuntu-24.04"; then
    echo "⚠️  Ubuntu 24.04 not found, trying 22.04..."
    TEMPLATE="local:vztmpl/ubuntu-22.04-standard_22.04-1_amd64.tar.zst"
fi

echo "Using template: $TEMPLATE"
echo ""

# Deploy containers
for i in $(seq 1 $COUNT); do
    CT_ID=$((START_ID + i - 1))
    HOSTNAME="app-server-0$i"
    
    echo "[$i/$COUNT] Creating $HOSTNAME (CT $CT_ID)..."
    
    # Check if container exists
    if pct status $CT_ID &>/dev/null; then
        echo "  ⚠️  CT $CT_ID already exists, skipping..."
        continue
    fi
    
    # Create container
    pct create $CT_ID $TEMPLATE \
        --hostname $HOSTNAME \
        --memory 2048 \
        --cores 2 \
        --net0 name=eth0,bridge=$VNET,firewall=1,ip=dhcp \
        --rootfs local-lvm:16 \
        --features nesting=1 \
        --unprivileged 1 \
        --onboot 1
    
    echo "  ✓ Container created"
    
    # Start container
    echo "  Starting container..."
    pct start $CT_ID
    
    # Wait for container to be ready
    echo "  Waiting for network..."
    sleep 15
    
    # Install application runtime
    echo "  Installing Python and Node.js..."
    pct exec $CT_ID -- bash -c "
        apt-get update -qq
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
            python3 python3-pip python3-venv \
            nodejs npm \
            git curl wget
        
        # Install common Python packages
        pip3 install --break-system-packages -q flask fastapi uvicorn requests
        
        echo '✓ Application runtime installed'
    " 2>/dev/null
    
    # Get IP address
    IP=$(pct exec $CT_ID -- hostname -I 2>/dev/null | awk '{print $1}')
    
    echo "  ✓ $HOSTNAME deployed"
    echo "     IP: $IP"
    echo ""
done

# Summary
echo "=========================================="
echo "  ✓ App Tier Deployment Complete!"
echo "=========================================="
echo ""
echo "Deployed containers:"
for i in $(seq 1 $COUNT); do
    CT_ID=$((START_ID + i - 1))
    if pct status $CT_ID &>/dev/null; then
        IP=$(pct exec $CT_ID -- hostname -I 2>/dev/null | awk '{print $1}')
        echo "  CT $CT_ID: app-server-0$i ($IP)"
    fi
done
echo ""
echo "Installed software:"
echo "  ✓ Python 3 + pip + venv"
echo "  ✓ Node.js + npm"
echo "  ✓ Flask, FastAPI, uvicorn"
echo "  ✓ Git, curl, wget"
echo ""
echo "Next step:"
echo "  ./deploy-db-server.sh"
echo ""
