#!/bin/bash
# fix-lvm-warnings.sh
# Configure LVM thin pool auto-extension to prevent data loss

set -e

echo "=========================================="
echo "  LVM Thin Pool Auto-Extension Setup"
echo "=========================================="
echo ""

# Check root privileges
if [ "$EUID" -ne 0 ]; then 
    echo "❌ Please run as root"
    exit 1
fi

# Backup configuration
BACKUP_FILE="/etc/lvm/lvm.conf.backup.$(date +%Y%m%d_%H%M%S)"
echo "[1/3] Creating backup..."
cp /etc/lvm/lvm.conf "$BACKUP_FILE"
echo "✓ Backup created: $BACKUP_FILE"

# Remove old settings
echo ""
echo "[2/3] Applying new settings..."
sed -i '/thin_pool_autoextend_threshold/d' /etc/lvm/lvm.conf
sed -i '/thin_pool_autoextend_percent/d' /etc/lvm/lvm.conf

# Add new settings
if grep -q "^activation {" /etc/lvm/lvm.conf; then
    # activation section exists
    sed -i '/^activation {/a\    thin_pool_autoextend_threshold = 80\n    thin_pool_autoextend_percent = 20' /etc/lvm/lvm.conf
else
    # Create new activation section
    cat >> /etc/lvm/lvm.conf << 'EOF'

# Auto-extension for thin pools
activation {
    thin_pool_autoextend_threshold = 80
    thin_pool_autoextend_percent = 20
}
EOF
fi

echo "✓ Settings applied"

# Restart service
echo ""
echo "[3/3] Restarting LVM monitor..."
systemctl restart lvm2-monitor
systemctl enable lvm2-monitor >/dev/null 2>&1

if systemctl is-active --quiet lvm2-monitor; then
    echo "✓ LVM monitor service restarted"
else
    echo "⚠️  Warning: LVM monitor service not running"
fi

# Summary
echo ""
echo "=========================================="
echo "  ✓ Configuration Complete!"
echo "=========================================="
echo ""
echo "Settings Applied:"
echo "  thin_pool_autoextend_threshold = 80"
echo "  thin_pool_autoextend_percent = 20"
echo ""
echo "What this means:"
echo "  When thin pool usage reaches 80%, it will"
echo "  automatically extend by 20% of current size."
echo ""
echo "Example:"
echo "  100GB pool at 80% (80GB used)"
echo "  → Auto-extends to 120GB (+20GB)"
echo ""
echo "Test (warnings should be gone):"
echo "  lvcreate -L 1G -n test pve && lvremove -f pve/test"
echo ""
echo "Monitor:"
echo "  lvs -o lv_name,data_percent,metadata_percent"
echo ""
