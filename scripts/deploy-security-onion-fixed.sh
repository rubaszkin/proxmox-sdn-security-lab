#!/bin/bash
# deploy-security-onion-fixed.sh
# Updated with proper ISO handling

set -e

VM_ID=700
VM_NAME="security-onion"
MEMORY=16384
CORES=4
DISK=200

echo "=========================================="
echo "  Security Onion Deployment"
echo "=========================================="
echo ""

# Function to download ISO
download_iso() {
    local iso_name=$1
    local iso_url=$2
    local iso_path="/var/lib/vz/template/iso/$iso_name"
    
    if [ -f "$iso_path" ]; then
        echo "✓ ISO already exists: $iso_name"
        return 0
    fi
    
    echo "Downloading: $iso_name"
    echo "  URL: $iso_url"
    echo "  This may take several minutes..."
    
    if wget -q --show-progress -O "$iso_path" "$iso_url"; then
        echo "✓ Downloaded: $iso_name"
        return 0
    else
        echo "✗ Download failed"
        rm -f "$iso_path"
        return 1
    fi
}

# Check available Security Onion versions
echo "[1/4] Checking Security Onion releases..."
echo ""
echo "⚠️  IMPORTANT: Security Onion ISO must be downloaded manually"
echo ""
echo "Latest releases available at:"
echo "  https://github.com/Security-Onion-Solutions/securityonion/releases"
echo ""
echo "Please download the ISO manually:"
echo "  1. Visit: https://github.com/Security-Onion-Solutions/securityonion/releases"
echo "  2. Download: securityonion-2.4.X-YYYYMMDD.iso"
echo "  3. Upload to Proxmox: Datacenter → pve → local → ISO Images → Upload"
echo ""

read -p "Have you uploaded the ISO? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Please upload ISO first, then run this script again"
    exit 1
fi

# List available ISOs
echo ""
echo "[2/4] Available ISO images:"
ls -lh /var/lib/vz/template/iso/*.iso 2>/dev/null || echo "  No ISO files found"
echo ""

# Select ISO
read -p "Enter Security Onion ISO filename (e.g., securityonion-2.4.100-20241201.iso): " ISO_NAME

if [ ! -f "/var/lib/vz/template/iso/$ISO_NAME" ]; then
    echo "✗ Error: ISO not found: $ISO_NAME"
    echo "Available ISOs:"
    ls -1 /var/lib/vz/template/iso/*.iso 2>/dev/null | xargs -n1 basename
    exit 1
fi

echo "✓ Using ISO: $ISO_NAME"
echo ""

# Create VM
echo "[3/4] Creating Security Onion VM..."

qm create $VM_ID \
    --name $VM_NAME \
    --memory $MEMORY \
    --cores $CORES \
    --scsihw virtio-scsi-single \
    --scsi0 local-lvm:$DISK \
    --ide2 local:iso/$ISO_NAME,media=cdrom \
    --net0 virtio,bridge=sec,firewall=0 \
    --net1 virtio,bridge=dmz,firewall=0 \
    --net2 virtio,bridge=int,firewall=0 \
    --ostype l26 \
    --boot order=ide2 \
    --agent enabled=1

echo "✓ VM $VM_ID created"
echo ""

# Instructions
echo "[4/4] Next steps:"
echo ""
echo "=========================================="
echo "  ✓ Security Onion VM Created"
echo "=========================================="
echo ""
echo "VM Details:"
echo "  ID: $VM_ID"
echo "  Name: $VM_NAME"
echo "  RAM: ${MEMORY}MB"
echo "  Cores: $CORES"
echo "  Disk: ${DISK}GB"
echo ""
echo "Network Configuration:"
echo "  net0 (Management): sec VNet (172.16.40.0/24)"
echo "  net1 (Monitor): dmz VNet (192.168.20.0/24)"
echo "  net2 (Monitor): int VNet (10.0.30.0/24)"
echo ""
echo "Installation Steps:"
echo "  1. Start VM: qm start $VM_ID"
echo "  2. Open console: Datacenter → VM $VM_ID → Console"
echo "  3. Install Security Onion (follow prompts)"
echo "  4. During installation:"
echo "     - Management interface: net0"
echo "     - Monitor interfaces: net1, net2"
echo "     - Enable promiscuous mode on monitor interfaces"
echo ""
echo "After installation:"
echo "  1. Change boot order: qm set $VM_ID --boot order=scsi0"
echo "  2. Remove ISO: qm set $VM_ID --ide2 none"
echo "  3. Web UI: https://<sec-vnet-ip>"
echo ""
