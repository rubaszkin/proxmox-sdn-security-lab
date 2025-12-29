#!/bin/bash
# download-templates.sh
# Download LXC templates for Security Lab deployment

set -e

echo "=========================================="
echo "  Downloading LXC Templates"
echo "=========================================="
echo ""

# Check root privileges
if [ "$EUID" -ne 0 ]; then 
    echo "❌ Please run as root"
    exit 1
fi

# Function to download template
download_template() {
    local pattern=$1
    local description=$2
    
    echo "[$description]"
    local template=$(pveam available 2>/dev/null | grep "$pattern" | head -1 | awk '{print $2}')
    
    if [ -z "$template" ]; then
        echo "  ⚠️  Not found in repository"
        return 1
    fi
    
    echo "  Found: $template"
    
    if pveam list local 2>/dev/null | grep -q "$(basename $template)"; then
        echo "  ✓ Already downloaded"
        return 0
    fi
    
    echo "  Downloading..."
    if pveam download local "$template" 2>/dev/null; then
        echo "  ✓ Downloaded successfully"
        return 0
    else
        echo "  ✗ Download failed"
        return 1
    fi
}

# Update template list
echo "[1/4] Updating template list..."
pveam update
echo "✓ List updated"
echo ""

# Download Ubuntu 24.04
echo "[2/4] Ubuntu 24.04..."
if ! download_template "ubuntu-24.04-standard" "Ubuntu 24.04 (Primary)"; then
    echo "  ⚠️  Ubuntu 24.04 not available"
    echo "  Trying Ubuntu 22.04 as fallback..."
    download_template "ubuntu-22.04-standard" "Ubuntu 22.04 LTS (Fallback)"
fi
echo ""

# Download Ubuntu 22.04 as backup
echo "[3/4] Ubuntu 22.04 LTS (Backup)..."
download_template "ubuntu-22.04-standard" "Ubuntu 22.04 LTS"
echo ""

# Download Debian 12 (optional)
echo "[4/4] Debian 12 (Optional)..."
download_template "debian-12-standard" "Debian 12"
echo ""

# Summary
echo "=========================================="
echo "  ✓ Template Download Complete!"
echo "=========================================="
echo ""
echo "Downloaded templates:"
pveam list local
echo ""
echo "Template location:"
echo "  /var/lib/vz/template/cache/"
echo ""
echo "Usage example:"
echo "  pct create 100 local:vztmpl/ubuntu-24.04-standard_*.tar.zst \\"
echo "    --hostname test-ct \\"
echo "    --memory 512 --cores 1 \\"
echo "    --net0 name=eth0,bridge=vmbr0,ip=dhcp \\"
echo "    --rootfs local-lvm:8"
echo ""
echo "Next step:"
echo "  ./setup-sdn-complete.sh"
echo ""
