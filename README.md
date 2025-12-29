# Proxmox VE 9.1 SDN Security Lab

[![Proxmox](https://img.shields.io/badge/Proxmox-VE%209.1-orange)](https://www.proxmox.com/)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Contributions](https://img.shields.io/badge/contributions-welcome-brightgreen.svg)](CONTRIBUTING.md)

Enterprise-grade cybersecurity laboratory built on Proxmox VE 9.1 using native Software-Defined Networking (SDN). Complete automation for deploying a production-ready security research and training environment.

## 🎯 Features

- ✅ **6 Isolated SDN Zones** - Management, DMZ, Internal, Security, Isolated, Red Team
- ✅ **Zero Trust Architecture** - Micro-segmentation with default-deny firewall
- ✅ **Automated DHCP/DNS** - Native Proxmox SDN integration
- ✅ **IDS/IPS Ready** - Security Onion integration
- ✅ **SIEM Stack** - ELK Stack + Wazuh XDR
- ✅ **Malware Analysis** - Isolated sandbox environment
- ✅ **Red Team / Blue Team** - Complete attack/defense infrastructure
- ✅ **One-Command Deployment** - Full automation scripts

## 📊 Architecture

```
                    [Internet]
                        ↓
                  [pfSense WAN]
                        ↓
        ┌───────────────┼───────────────┐
        ↓               ↓               ↓
  [Security Onion] [Monitoring]  [Management]
    (IDS/IPS)      (ELK/Wazuh)      (Admin)
        ↓               ↓               ↓
        └───────────────┼───────────────┘
                        ↓
              [Proxmox Native SDN]
                        ↓
        ┌───────────────┼───────────────┐
        ↓               ↓               ↓
    [DMZ Zone]    [Internal Zone] [Isolated Zone]
     VLAN 20         VLAN 30         VLAN 50
        ↓               ↓               ↓
   [Web Tier]      [App Tier]     [Malware Lab]
```

## 🚀 Quick Start

### Prerequisites

| Component | Minimum | Recommended |
|-----------|---------|-------------|
| **RAM** | 64GB | 128GB+ |
| **CPU** | 16 cores | 24+ cores |
| **Storage** | 500GB SSD | 1TB NVMe |
| **Proxmox VE** | 9.1+ | 9.1+ |

### Installation

```bash
# 1. Clone repository
git clone https://github.com/yourusername/proxmox-sdn-security-lab.git
cd proxmox-sdn-security-lab

# 2. Make scripts executable
chmod +x scripts/*.sh

# 3. Run complete deployment
cd scripts
./deploy-complete-security-lab.sh
```

### Manual Step-by-Step

```bash
# Step 1: Fix LVM warnings
./scripts/fix-lvm-warnings.sh

# Step 2: Download LXC templates
./scripts/download-templates.sh

# Step 3: Setup Proxmox SDN
./scripts/setup-sdn-complete.sh

# Step 4: Deploy infrastructure
./scripts/deploy-web-tier.sh
./scripts/deploy-app-tier.sh
./scripts/deploy-db-server.sh

# Step 5: Apply Zero Trust firewall
./scripts/apply-zero-trust-firewall.sh

# Step 6: Test deployment
./scripts/test-zero-trust.sh
```

## 📚 Documentation

- **[Complete Tutorial](docs/Complete-SDN-Security-Lab-Tutorial.md)** - Full step-by-step guide
- **[Troubleshooting Guide](docs/Troubleshooting.md)** - Common issues and solutions
- **[SDN Naming Reference](docs/Proxmox-SDN-Naming-Quick-Reference.md)** - Zone/VNet naming rules
- **[LVM Configuration](docs/Fix-LVM-Thin-Pool-Warnings.md)** - Storage optimization
- **[Template Management](docs/Download-LXC-Templates-Guide.md)** - Container templates

## 🌐 Network Configuration

### SDN Zones

| Zone | Type | VLAN | Subnet | Purpose |
|------|------|------|--------|---------|
| mgmt | Simple | - | 172.16.10.0/24 | Management |
| dmz | VLAN | 20 | 192.168.20.0/24 | Web Tier |
| internal | VLAN | 30 | 10.0.30.0/24 | App Tier |
| sec | VLAN | 40 | 172.16.40.0/24 | Security Tools |
| isol | VLAN | 50 | 192.168.50.0/24 | Malware Lab |
| red | VLAN | 60 | 10.0.60.0/24 | Red Team |

### Deployed Services

| Service | CT/VM ID | VNet | Purpose |
|---------|----------|------|---------|
| Web Servers | CT 611-612 | dmz | Nginx web servers |
| App Servers | CT 621-622 | int | Application tier |
| Database | CT 630 | int | PostgreSQL |
| Security Onion | VM 700 | sec | IDS/IPS |
| ELK Stack | CT 710 | sec | SIEM |
| Wazuh | CT 711 | sec | XDR Platform |
| Cuckoo Sandbox | CT 720 | isol | Malware analysis |
| Kali Linux | VM 730 | red | Penetration testing |
| C2 Server | CT 731 | red | Command & Control |
| SOC Workstation | CT 740 | sec | Blue Team |

## 🔒 Security Features

### Zero Trust Architecture

```bash
# Web Tier Rules
IN:  Allow 80,443 from ANY
OUT: Allow 8080 to App Tier only
DEFAULT: DROP

# App Tier Rules
IN:  Allow 8080 from Web Tier only
OUT: Allow 5432 to Database only
DEFAULT: DROP

# Database Rules
IN:  Allow 5432 from App Tier only
OUT: BLOCKED (no outbound)
DEFAULT: DROP
```

### Firewall Testing

```bash
# Test connectivity
./scripts/test-zero-trust.sh

# Expected results:
✓ Web → App (allowed)
✓ Web → DB (blocked)
✓ App → DB (allowed)
✓ DB → Internet (blocked)
```

## 🛠️ Available Scripts

### Core Deployment

- `fix-lvm-warnings.sh` - Configure LVM thin pool auto-extension
- `download-templates.sh` - Download Ubuntu/Debian LXC templates
- `setup-sdn-complete.sh` - Configure Proxmox SDN (zones, vnets, subnets)
- `deploy-complete-security-lab.sh` - **Master script** - deploys everything

### Infrastructure

- `deploy-web-tier.sh` - Web servers (nginx)
- `deploy-app-tier.sh` - Application servers
- `deploy-db-server.sh` - PostgreSQL database
- `deploy-security-onion-fixed.sh` - IDS/IPS VM
- `deploy-elk-stack.sh` - SIEM stack
- `deploy-wazuh.sh` - XDR platform
- `deploy-malware-lab.sh` - Isolated sandbox
- `deploy-red-team.sh` - Attack infrastructure
- `deploy-blue-team.sh` - Defense infrastructure

### Security

- `apply-zero-trust-firewall.sh` - Configure micro-segmentation
- `test-zero-trust.sh` - Validate firewall rules
- `setup-traffic-mirroring.sh` - Configure IDS monitoring

## 🐛 Troubleshooting

### Common Issues

**Zone name too long:**
```bash
# Error: zone ID 'management' can't be more length than 8 characters
# Solution: Use abbreviations (mgmt, sec, isol, red)
```

**Simple zone bridge error:**
```bash
# Error: unexpected property 'bridge'
# Solution: Simple zones don't use --bridge parameter
pvesh create /cluster/sdn/zones --zone mgmt --type simple
```

**Template not found:**
```bash
# Error: no such template
# Solution: Check actual available names
pveam update
pveam available | grep ubuntu
```

**LVM warnings:**
```bash
# Error: WARNING: thin pools running out of space
# Solution: Run fix-lvm-warnings.sh
./scripts/fix-lvm-warnings.sh
```

See **[Troubleshooting Guide](docs/Troubleshooting.md)** for more solutions.

## 📖 Use Cases

- **SOC Analyst Training** - Hands-on security operations
- **Incident Response** - Practice detection and response
- **Threat Hunting** - Advanced threat detection
- **Malware Analysis** - Safe isolated environment
- **Penetration Testing** - Red team exercises
- **Security Research** - Vulnerability research
- **Certifications** - CISSP, OSCP, CEH, GIAC preparation
- **Education** - University cybersecurity programs

## 🤝 Contributing

Contributions are welcome! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

### Ways to Contribute

- 🐛 Report bugs
- 💡 Suggest features
- 📝 Improve documentation
- 🔧 Submit pull requests
- ⭐ Star the repository

## 📄 License

This project is licensed under the MIT License - see [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- [Proxmox VE](https://www.proxmox.com/) - Virtualization platform
- [Security Onion](https://securityonionsolutions.com/) - IDS/IPS platform
- [ELK Stack](https://www.elastic.co/) - SIEM solution
- [Wazuh](https://wazuh.com/) - XDR platform
- [Cuckoo Sandbox](https://cuckoosandbox.org/) - Malware analysis

## 📞 Support

- **Documentation**: [docs/](docs/)
- **Issues**: [GitHub Issues](https://github.com/yourusername/proxmox-sdn-security-lab/issues)
- **Discussions**: [GitHub Discussions](https://github.com/yourusername/proxmox-sdn-security-lab/discussions)

## 🗺️ Roadmap

- [ ] Automated Security Onion ISO download
- [ ] Terraform integration
- [ ] Ansible playbooks
- [ ] Docker container deployment
- [ ] Kubernetes integration
- [ ] Multi-node cluster support
- [ ] Cloud integration (AWS, Azure, GCP)
- [ ] Automated backup/restore
- [ ] Monitoring dashboard
- [ ] CI/CD integration

## ⚠️ Disclaimer

This lab is designed for **educational and research purposes only**. Use responsibly and only on systems you own or have explicit permission to test. The authors are not responsible for any misuse or damage caused by this software.

## 📊 Project Status

- ✅ Core SDN infrastructure
- ✅ Zero Trust firewall
- ✅ Automated deployment
- ✅ IDS/IPS integration
- ✅ SIEM stack
- ✅ Malware analysis
- ✅ Red/Blue team infrastructure
- 🚧 Advanced automation (in progress)
- 🚧 Multi-node clustering (planned)

---

**Star ⭐ this repository if you find it useful!**

Made with ❤️ for the cybersecurity community
