#!/bin/bash
# deploy-web-tier.sh
# Deploy web servers in DMZ zone

set -e

echo "=========================================="
echo "  Deploying Web Tier (DMZ Zone)"
echo "=========================================="
echo ""

# Configuration
TEMPLATE="local:vztmpl/ubuntu-24.04-standard_24.04-2_amd64.tar.zst"
START_ID=611
COUNT=2
VNET="dmz"

# Check if template exists
if ! pveam list local | grep -q "ubuntu-24.04"; then
    echo "⚠️  Ubuntu 24.04 not found, trying 22.04..."
    TEMPLATE="local:vztmpl/ubuntu-22.04-standard_22.04-1_amd64.tar.zst"
    
    if ! pveam list local | grep -q "ubuntu-22.04"; then
        echo "❌ No Ubuntu templates found!"
        echo "Run: ./download-templates.sh"
        exit 1
    fi
fi

echo "Using template: $TEMPLATE"
echo ""

# Deploy containers
for i in $(seq 1 $COUNT); do
    CT_ID=$((START_ID + i - 1))
    HOSTNAME="web-server-0$i"
    
    echo "[$i/$COUNT] Creating $HOSTNAME (CT $CT_ID)..."
    
    # Check if container exists
    if pct status $CT_ID &>/dev/null; then
        echo "  ⚠️  CT $CT_ID already exists, skipping..."
        continue
    fi
    
    # Create container
    pct create $CT_ID $TEMPLATE \
        --hostname $HOSTNAME \
        --memory 1024 \
        --cores 1 \
        --net0 name=eth0,bridge=$VNET,firewall=1,ip=dhcp \
        --rootfs local-lvm:8 \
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
    
    # Install nginx
    echo "  Installing nginx..."
    pct exec $CT_ID -- bash -c "
        apt-get update -qq
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx
        systemctl enable nginx
        
        # Create custom index page
        cat > /var/www/html/index.html << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <title>Web Server 0$i</title>
    <style>
        body { font-family: Arial; margin: 50px; }
        h1 { color: #333; }
        .info { background: #f0f0f0; padding: 20px; border-radius: 5px; }
    </style>
</head>
<body>
    <h1>🌐 Web Server 0$i</h1>
    <div class='info'>
        <p><strong>Zone:</strong> DMZ (VLAN 20)</p>
        <p><strong>Hostname:</strong> $HOSTNAME</p>
        <p><strong>Network:</strong> 192.168.20.0/24</p>
        <p><strong>Status:</strong> ✓ Online</p>
    </div>
</body>
</html>
EOF
        
        systemctl restart nginx
    " 2>/dev/null
    
    # Get IP address
    IP=$(pct exec $CT_ID -- hostname -I 2>/dev/null | awk '{print $1}')
    
    echo "  ✓ $HOSTNAME deployed"
    echo "     IP: $IP"
    echo "     URL: http://$IP"
    echo ""
done

# Summary
echo "=========================================="
echo "  ✓ Web Tier Deployment Complete!"
echo "=========================================="
echo ""
echo "Deployed containers:"
for i in $(seq 1 $COUNT); do
    CT_ID=$((START_ID + i - 1))
    if pct status $CT_ID &>/dev/null; then
        IP=$(pct exec $CT_ID -- hostname -I 2>/dev/null | awk '{print $1}')
        echo "  CT $CT_ID: web-server-0$i ($IP)"
    fi
done
echo ""
echo "Services:"
echo "  ✓ Nginx web server"
echo "  ✓ Auto-start enabled"
echo ""
echo "Next step:"
echo "  ./deploy-app-tier.sh"
echo ""
