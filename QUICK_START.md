# Quick Start Guide

## One-Command Deployment

```bash
# Clone repository
git clone https://github.com/YOUR_USERNAME/proxmox-sdn-security-lab.git
cd proxmox-sdn-security-lab/scripts

# Make scripts executable
chmod +x *.sh

# Deploy everything (takes ~30 minutes)
./deploy-complete-security-lab.sh
```

## What Gets Deployed

- ✅ 6 SDN Zones (Management, DMZ, Internal, Security, Isolated, Red Team)
- ✅ 6 VNets with automatic DHCP
- ✅ Web Tier: 2 containers (CT 611-612)
- ✅ App Tier: 2 containers (CT 621-622)
- ✅ Database: 1 container (CT 630)
- ✅ Zero Trust firewall

## Requirements

| Component | Minimum | Recommended |
|-----------|---------|-------------|
| RAM | 64GB | 128GB+ |
| CPU | 16 cores | 24+ cores |
| Storage | 500GB SSD | 1TB NVMe |
| Proxmox VE | 9.1+ | 9.1+ |

## Manual Step-by-Step

If you prefer manual deployment:

```bash
# Step 1: Fix LVM warnings
./fix-lvm-warnings.sh

# Step 2: Download templates
./download-templates.sh

# Step 3: Setup SDN
./setup-sdn-complete.sh

# Step 4: Deploy infrastructure
./deploy-web-tier.sh
./deploy-app-tier.sh
./deploy-db-server.sh

# Step 5: Apply security
./apply-zero-trust-firewall.sh

# Step 6: Test
./test-zero-trust.sh
```

## After Deployment

### Access Points

- **Proxmox Web UI**: https://your-proxmox-ip:8006
- **SDN Configuration**: Datacenter → SDN
- **Web Servers**: http://192.168.20.100

### Verify Deployment

```bash
# List containers
pct list

# Check SDN
pvesh get /cluster/sdn/zones
pvesh get /cluster/sdn/vnets

# Test firewall
./test-zero-trust.sh

# Monitor logs
tail -f /var/log/pve-firewall.log
```

## Troubleshooting

See [Troubleshooting Guide](docs/Troubleshooting.md) for common issues.

### Quick Fixes

**Zone name too long:**
```bash
# Error: zone ID 'management' can't be more length than 8 characters
# Fix: Use abbreviations (mgmt, sec, isol, red)
```

**Template not found:**
```bash
pveam update
pveam available | grep ubuntu
pveam download local ubuntu-24.04-standard_*.tar.zst
```

**LVM warnings:**
```bash
./fix-lvm-warnings.sh
```

## Documentation

- **[Complete Tutorial](docs/Complete-SDN-Security-Lab-Tutorial.md)** - Full guide
- **[Troubleshooting](docs/Troubleshooting.md)** - Common issues
- **[SDN Naming](docs/Proxmox-SDN-Naming-Quick-Reference.md)** - Naming rules

## Next Steps

1. Review SDN configuration in Web UI
2. Access web servers: http://192.168.20.100
3. Monitor firewall: `tail -f /var/log/pve-firewall.log`
4. Optional: Deploy Security Onion (`./deploy-security-onion-fixed.sh`)

## Support

- **Issues**: [GitHub Issues](https://github.com/YOUR_USERNAME/proxmox-sdn-security-lab/issues)
- **Discussions**: [GitHub Discussions](https://github.com/YOUR_USERNAME/proxmox-sdn-security-lab/discussions)

---

**⭐ Star the repository if you find it useful!**
