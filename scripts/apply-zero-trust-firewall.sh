#!/bin/bash
# apply-zero-trust-firewall.sh
# Apply Zero Trust firewall rules with micro-segmentation

set -e

echo "=========================================="
echo "  Applying Zero Trust Firewall Rules"
echo "=========================================="
echo ""

NODE=$(hostname)

# Function to add firewall rule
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
        --dport "$dport" \
        --proto $proto \
        --enable 1 \
        --comment "$comment" 2>/dev/null || true
}

# Web Tier (611-612)
echo "[1/3] Configuring Web Tier (DMZ)..."
for vmid in 611 612; do
    if ! pct status $vmid &>/dev/null; then
        echo "  ⚠️  CT $vmid not found, skipping..."
        continue
    fi
    
    # Enable firewall
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options --enable 1
    
    # Clear existing rules
    pvesh delete /nodes/$NODE/lxc/$vmid/firewall/rules 2>/dev/null || true
    
    # IN: Allow HTTP/HTTPS from anywhere
    add_fw_rule $vmid ACCEPT in "0.0.0.0/0" "" "80,443" tcp "Allow HTTP/HTTPS"
    
    # OUT: Allow only to App Tier on port 8080
    add_fw_rule $vmid ACCEPT out "" "10.0.30.0/24" "8080" tcp "To App Tier"
    
    # OUT: Allow DNS
    add_fw_rule $vmid ACCEPT out "" "8.8.8.8" "53" udp "DNS"
    
    # OUT: Allow HTTP/HTTPS for updates
    add_fw_rule $vmid ACCEPT out "" "0.0.0.0/0" "80,443" tcp "Updates"
    
    # Default DROP
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options \
        --policy_in DROP \
        --policy_out DROP \
        --log_level_in info \
        --log_level_out info
    
    echo "  ✓ CT $vmid configured"
done

echo ""

# App Tier (621-622)
echo "[2/3] Configuring App Tier (Internal)..."
for vmid in 621 622; do
    if ! pct status $vmid &>/dev/null; then
        echo "  ⚠️  CT $vmid not found, skipping..."
        continue
    fi
    
    # Enable firewall
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options --enable 1
    
    # Clear existing rules
    pvesh delete /nodes/$NODE/lxc/$vmid/firewall/rules 2>/dev/null || true
    
    # IN: Allow from Web Tier on port 8080
    add_fw_rule $vmid ACCEPT in "192.168.20.0/24" "" "8080" tcp "From Web Tier"
    
    # OUT: Allow to Database on port 5432
    add_fw_rule $vmid ACCEPT out "" "10.0.30.10" "5432" tcp "To Database"
    
    # OUT: Allow DNS
    add_fw_rule $vmid ACCEPT out "" "8.8.8.8" "53" udp "DNS"
    
    # OUT: Allow HTTP/HTTPS for updates
    add_fw_rule $vmid ACCEPT out "" "0.0.0.0/0" "80,443" tcp "Updates"
    
    # Default DROP
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options \
        --policy_in DROP \
        --policy_out DROP \
        --log_level_in info \
        --log_level_out info
    
    echo "  ✓ CT $vmid configured"
done

echo ""

# Database (630)
echo "[3/3] Configuring Database..."
vmid=630

if ! pct status $vmid &>/dev/null; then
    echo "  ⚠️  CT $vmid not found, skipping..."
else
    # Enable firewall
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options --enable 1
    
    # Clear existing rules
    pvesh delete /nodes/$NODE/lxc/$vmid/firewall/rules 2>/dev/null || true
    
    # IN: Allow PostgreSQL from App Tier only
    add_fw_rule $vmid ACCEPT in "10.0.30.0/24" "" "5432" tcp "From App Tier"
    
    # OUT: BLOCKED (except for updates - comment out in production)
    add_fw_rule $vmid ACCEPT out "" "8.8.8.8" "53" udp "DNS"
    add_fw_rule $vmid ACCEPT out "" "0.0.0.0/0" "80,443" tcp "Updates (disable in prod)"
    
    # Default DROP
    pvesh set /nodes/$NODE/lxc/$vmid/firewall/options \
        --policy_in DROP \
        --policy_out DROP \
        --log_level_in info \
        --log_level_out info
    
    echo "  ✓ CT $vmid configured"
fi

# Restart firewall
echo ""
echo "Applying firewall changes..."
systemctl restart pve-firewall

# Summary
echo ""
echo "=========================================="
echo "  ✓ Zero Trust Firewall Applied!"
echo "=========================================="
echo ""
echo "Firewall Rules Summary:"
echo ""
echo "Web Tier (611-612):"
echo "  IN:  80,443 from ANY"
echo "  OUT: 8080 to 10.0.30.0/24 (App Tier)"
echo "  OUT: 80,443 to ANY (Updates)"
echo "  DEFAULT: DROP"
echo ""
echo "App Tier (621-622):"
echo "  IN:  8080 from 192.168.20.0/24 (Web Tier)"
echo "  OUT: 5432 to 10.0.30.10 (Database)"
echo "  OUT: 80,443 to ANY (Updates)"
echo "  DEFAULT: DROP"
echo ""
echo "Database (630):"
echo "  IN:  5432 from 10.0.30.0/24 (App Tier)"
echo "  OUT: 80,443 to ANY (Updates - disable in prod)"
echo "  DEFAULT: DROP"
echo ""
echo "Firewall logs:"
echo "  tail -f /var/log/pve-firewall.log"
echo ""
echo "Next step:"
echo "  ./test-zero-trust.sh"
echo ""
