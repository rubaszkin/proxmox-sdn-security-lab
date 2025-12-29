#!/bin/bash
# deploy-complete-security-lab.sh
# Master deployment script for complete SDN Security Lab

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=========================================="
echo "  Proxmox SDN Security Lab"
echo "  Complete Automated Deployment"
echo "=========================================="
echo ""

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Function to show progress
show_progress() {
    local step=$1
    local total=$2
    local description=$3
    
    echo ""
    echo "=========================================="
    echo -e "${GREEN}[$step/$total]${NC} $description"
    echo "=========================================="
}

# Function to check if script exists
check_script() {
    local script=$1
    if [ ! -f "$SCRIPT_DIR/$script" ]; then
        echo "❌ Error: $script not found"
        echo "   Expected location: $SCRIPT_DIR/$script"
        exit 1
    fi
}

# Pre-flight checks
echo "Pre-flight checks..."

# Check Proxmox version
PVE_VERSION=$(pveversion | grep -oP 'pve-manager/\K[0-9.]+' || echo "unknown")
echo "Proxmox VE: $PVE_VERSION"

if [[ ! "$PVE_VERSION" =~ ^9\. ]] && [[ "$PVE_VERSION" != "unknown" ]]; then
    echo -e "${YELLOW}⚠️  Warning: This script is optimized for Proxmox VE 9.x${NC}"
    echo "   Your version: $PVE_VERSION"
    read -p "Continue anyway? (y/n) " -n 1 -r
    echo
    [[ ! $REPLY =~ ^[Yy]$ ]] && exit 1
fi

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "❌ Please run as root"
    exit 1
fi

# Check required scripts
echo "Checking required scripts..."
required_scripts=(
    "fix-lvm-warnings.sh"
    "download-templates.sh"
    "setup-sdn-complete.sh"
    "deploy-web-tier.sh"
    "deploy-app-tier.sh"
    "deploy-db-server.sh"
    "apply-zero-trust-firewall.sh"
    "test-zero-trust.sh"
)

for script in "${required_scripts[@]}"; do
    check_script "$script"
done

echo "✓ All required scripts found"
echo ""

# Confirm deployment
echo "This will deploy:"
echo "  • SDN configuration (6 zones, 6 vnets)"
echo "  • Web Tier (2 containers)"
echo "  • App Tier (2 containers)"
echo "  • Database (1 container)"
echo "  • Zero Trust firewall"
echo ""
read -p "Continue with deployment? (y/n) " -n 1 -r
echo
[[ ! $REPLY =~ ^[Yy]$ ]] && exit 0

# Start deployment
START_TIME=$(date +%s)

# Step 1: Fix LVM warnings
show_progress 1 7 "Fixing LVM Thin Pool Warnings"
"$SCRIPT_DIR/fix-lvm-warnings.sh"

# Step 2: Download templates
show_progress 2 7 "Downloading LXC Templates"
"$SCRIPT_DIR/download-templates.sh"

# Step 3: Setup SDN
show_progress 3 7 "Configuring Proxmox SDN"
"$SCRIPT_DIR/setup-sdn-complete.sh"

# Step 4: Deploy Web Tier
show_progress 4 7 "Deploying Web Tier (DMZ)"
"$SCRIPT_DIR/deploy-web-tier.sh"

# Step 5: Deploy App Tier
show_progress 5 7 "Deploying App Tier (Internal)"
"$SCRIPT_DIR/deploy-app-tier.sh"

# Step 6: Deploy Database
show_progress 6 7 "Deploying Database Server"
"$SCRIPT_DIR/deploy-db-server.sh"

# Step 7: Apply Zero Trust firewall
show_progress 7 7 "Applying Zero Trust Firewall"
"$SCRIPT_DIR/apply-zero-trust-firewall.sh"

# Test deployment
echo ""
echo "=========================================="
echo "  Testing Deployment"
echo "=========================================="
"$SCRIPT_DIR/test-zero-trust.sh"

# Calculate deployment time
END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))
MINUTES=$((DURATION / 60))
SECONDS=$((DURATION % 60))

# Final summary
echo ""
echo "=========================================="
echo "  🎉 Deployment Complete!"
echo "=========================================="
echo ""
echo "Deployment time: ${MINUTES}m ${SECONDS}s"
echo ""
echo "Infrastructure Summary:"
echo ""
echo "SDN Configuration:"
echo "  ✓ 6 Zones: mgmt, dmz, internal, sec, isol, red"
echo "  ✓ 6 VNets with automatic DHCP"
echo "  ✓ Zero Trust firewall applied"
echo ""
echo "Deployed Containers:"
echo "  ✓ Web Tier:    CT 611-612 (dmz - 192.168.20.0/24)"
echo "  ✓ App Tier:    CT 621-622 (int - 10.0.30.0/24)"
echo "  ✓ Database:    CT 630 (int - 10.0.30.10)"
echo ""
echo "Access Points:"
echo "  • Proxmox Web UI: https://$(hostname -I | awk '{print $1}'):8006"
echo "  • SDN Configuration: Datacenter → SDN"
echo "  • Firewall logs: tail -f /var/log/pve-firewall.log"
echo ""
echo "Container Management:"
echo "  • List all: pct list"
echo "  • Start: pct start <ID>"
echo "  • Stop: pct stop <ID>"
echo "  • Console: pct enter <ID>"
echo ""
echo "Next Steps:"
echo "  1. Review SDN configuration in Web UI"
echo "  2. Test web servers: http://192.168.20.100"
echo "  3. Monitor firewall: tail -f /var/log/pve-firewall.log"
echo "  4. Optional: Deploy Security Onion (./deploy-security-onion-fixed.sh)"
echo ""
echo "Documentation:"
echo "  See docs/ folder for detailed guides"
echo ""
echo "🎉 Your SDN Security Lab is ready!"
echo ""
