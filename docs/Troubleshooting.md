# Troubleshooting Guide

Complete guide for resolving common issues in Proxmox SDN Security Lab.

## 📋 Table of Contents

1. [SDN Issues](#sdn-issues)
2. [Template Issues](#template-issues)
3. [LVM Issues](#lvm-issues)
4. [Container Issues](#container-issues)
5. [Network Issues](#network-issues)
6. [Firewall Issues](#firewall-issues)
7. [Performance Issues](#performance-issues)
8. [ISO Issues](#iso-issues)

---

## SDN Issues

### Issue: Zone name too long

**Error:**
```
400 Parameter verification failed.
zone ID 'management' can't be more length than 8 characters
```

**Solution:**
```bash
# Use abbreviations (max 8 characters)
management → mgmt
security → sec
isolated → isol
redteam → red

# Correct command
pvesh create /cluster/sdn/zones --zone mgmt --type simple
```

### Issue: Unexpected property 'bridge'

**Error:**
```
unexpected property 'bridge'
```

**Cause:** Simple zones don't use `--bridge` parameter

**Solution:**
```bash
# ✅ CORRECT (Simple zone)
pvesh create /cluster/sdn/zones --zone mgmt --type simple

# ✅ CORRECT (VLAN zone)
pvesh create /cluster/sdn/zones --zone dmz --type vlan --bridge vmbr0
```

### Issue: SDN not applying

**Symptoms:**
- VNets not showing in Web UI
- DHCP not working
- Containers can't get IP

**Solution:**
```bash
# 1. Apply SDN configuration
pvesh set /cluster/sdn

# 2. Restart services
systemctl restart pve-cluster
systemctl restart pvedaemon
systemctl restart pveproxy

# 3. Check status
pvesh get /cluster/sdn/status

# 4. Check logs
journalctl -u pvedaemon -n 50
```

### Issue: VNet already exists

**Error:**
```
vnet 'dmz' already exists
```

**Solution:**
```bash
# Delete existing VNet
pvesh delete /cluster/sdn/vnets/dmz

# Recreate
pvesh create /cluster/sdn/vnets --vnet dmz --zone dmz --tag 20

# Apply
pvesh set /cluster/sdn
```

---

## Template Issues

### Issue: Template not found

**Error:**
```
400 Parameter verification failed.
template: no such template
```

**Solution:**
```bash
# 1. Update template list
pveam update

# 2. Check available templates
pveam available | grep ubuntu

# 3. Use EXACT name from list
pveam download local ubuntu-24.04-standard_24.04-2_amd64.tar.zst

# 4. Verify downloaded
pveam list local
```

### Issue: Template download fails

**Symptoms:**
- Timeout errors
- Connection refused
- Incomplete downloads

**Solution:**
```bash
# 1. Check internet connectivity
ping -c 3 8.8.8.8
ping -c 3 download.proxmox.com

# 2. Check DNS
nslookup download.proxmox.com

# 3. Try alternative mirror
pveam update

# 4. Manual download
cd /var/lib/vz/template/cache/
wget http://download.proxmox.com/images/system/ubuntu-24.04-standard_24.04-2_amd64.tar.zst

# 5. Verify integrity
ls -lh ubuntu-24.04-standard_24.04-2_amd64.tar.zst
```

### Issue: No space for templates

**Error:**
```
No space left on device
```

**Solution:**
```bash
# Check space
df -h /var/lib/vz

# Remove old templates
pveam list local
pveam remove local:vztmpl/old-template.tar.zst

# Or manually
rm /var/lib/vz/template/cache/old-template.tar.zst
```

---

## LVM Issues

### Issue: Thin pool warnings

**Warning:**
```
WARNING: You have not turned on protection against thin pools running out of space.
```

**Solution:**
```bash
# Run fix script
./scripts/fix-lvm-warnings.sh

# Or manually
cat >> /etc/lvm/lvm.conf << 'EOF'
activation {
    thin_pool_autoextend_threshold = 80
    thin_pool_autoextend_percent = 20
}
EOF

systemctl restart lvm2-monitor
```

### Issue: Thin pool full

**Error:**
```
thin pool is full
```

**Solution:**
```bash
# 1. Check usage
lvs -o lv_name,data_percent,metadata_percent

# 2. Extend thin pool
lvextend -L+50G pve/data

# 3. Or extend VG first if needed
vgdisplay pve
# If VG_Free = 0, add new disk:
pvcreate /dev/sdX
vgextend pve /dev/sdX
lvextend -L+50G pve/data
```

---

## Container Issues

### Issue: Container won't start

**Error:**
```
CT startup failed
```

**Diagnosis:**
```bash
# 1. Check container status
pct status 611

# 2. Check logs
pct config 611
journalctl -u pve-container@611 -n 50

# 3. Try starting with console
pct start 611
pct enter 611  # If started
```

**Common causes:**

**a) Network issues:**
```bash
# Check VNet exists
pvesh get /cluster/sdn/vnets

# Verify bridge
pct config 611 | grep net0

# Fix network
pct set 611 --net0 name=eth0,bridge=dmz,ip=dhcp
```

**b) Storage issues:**
```bash
# Check disk space
lvs | grep vm-611

# Extend if needed
pct resize 611 rootfs +10G
```

**c) Template corruption:**
```bash
# Destroy and recreate
pct destroy 611
# Re-run deployment script
./scripts/deploy-web-tier.sh
```

### Issue: Can't connect to container

**Solution:**
```bash
# 1. Check container is running
pct status 611

# 2. Check IP address
pct exec 611 -- ip a

# 3. Check DHCP
cat /var/lib/misc/dnsmasq*.leases | grep 611

# 4. Static IP if DHCP fails
pct set 611 --net0 name=eth0,bridge=dmz,ip=192.168.20.11/24,gw=192.168.20.1

# 5. Enter console
pct enter 611
```

---

## Network Issues

### Issue: No DHCP IP assigned

**Symptoms:**
- Container has no IP
- `ip a` shows no address on eth0

**Solution:**
```bash
# 1. Check DHCP is enabled on VNet
pvesh get /cluster/sdn/vnets/dmz/subnets

# 2. Check dnsmasq is running
systemctl status dnsmasq@dmz

# 3. Restart container
pct restart 611

# 4. Request DHCP manually inside container
pct exec 611 -- dhclient eth0

# 5. If still fails, use static IP
pct set 611 --net0 name=eth0,bridge=dmz,ip=192.168.20.11/24,gw=192.168.20.1
pct restart 611
```

### Issue: Containers can't communicate

**Symptoms:**
- Ping fails between containers
- Different VNets can't talk

**Solution:**
```bash
# 1. Check firewall rules
pvesh get /nodes/$(hostname)/lxc/611/firewall/rules

# 2. Temporarily disable firewall for testing
pvesh set /nodes/$(hostname)/lxc/611/firewall/options --enable 0
pvesh set /nodes/$(hostname)/lxc/621/firewall/options --enable 0

# 3. Test connectivity
pct exec 611 -- ping -c 3 10.0.30.100

# 4. Check routing
pct exec 611 -- ip route

# 5. Re-enable firewall with correct rules
./scripts/apply-zero-trust-firewall.sh
```

### Issue: No internet access

**Symptoms:**
- Can't apt update
- Can't ping 8.8.8.8

**Solution:**
```bash
# 1. Check gateway
pct exec 611 -- ip route | grep default

# 2. Check NAT on Proxmox host
iptables -t nat -L POSTROUTING -n -v

# 3. Enable IP forwarding
echo 1 > /proc/sys/net/ipv4/ip_forward

# Make permanent
echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
sysctl -p

# 4. Add NAT rule if missing
iptables -t nat -A POSTROUTING -s 192.168.20.0/24 -o vmbr0 -j MASQUERADE
```

---

## Firewall Issues

### Issue: Firewall rules not working

**Symptoms:**
- Can connect when should be blocked
- Can't connect when should be allowed

**Diagnosis:**
```bash
# 1. Check firewall is enabled
pvesh get /nodes/$(hostname)/lxc/611/firewall/options

# 2. Check rules
pvesh get /nodes/$(hostname)/lxc/611/firewall/rules

# 3. Check logs
tail -f /var/log/pve-firewall.log

# 4. Test specific connection
pct exec 611 -- nc -zv 10.0.30.10 5432
```

**Solution:**
```bash
# 1. Enable firewall
pvesh set /nodes/$(hostname)/lxc/611/firewall/options --enable 1

# 2. Set default policies
pvesh set /nodes/$(hostname)/lxc/611/firewall/options \
    --policy_in DROP \
    --policy_out DROP

# 3. Re-apply rules
./scripts/apply-zero-trust-firewall.sh

# 4. Restart firewall
systemctl restart pve-firewall

# 5. Test again
./scripts/test-zero-trust.sh
```

### Issue: Firewall logs not showing

**Solution:**
```bash
# Enable logging
pvesh set /nodes/$(hostname)/lxc/611/firewall/options \
    --log_level_in info \
    --log_level_out info

# Check logs
tail -f /var/log/pve-firewall.log

# Increase verbosity if needed
pvesh set /nodes/$(hostname)/lxc/611/firewall/options \
    --log_level_in debug
```

---

## Performance Issues

### Issue: High CPU usage

**Diagnosis:**
```bash
# Check host
top
htop

# Check specific container
pct exec 611 -- top

# Check all containers
for ct in 611 612 621 622 630; do
    echo "=== CT $ct ==="
    pct exec $ct -- ps aux --sort=-%cpu | head -10
done
```

**Solution:**
```bash
# Increase CPU cores
pct set 611 --cores 2

# Set CPU limit
pct set 611 --cpulimit 1.5  # 1.5 cores max

# Check for runaway processes
pct exec 611 -- systemctl status
```

### Issue: High memory usage

**Diagnosis:**
```bash
# Check memory
free -h

# Container memory
pct config 611 | grep memory

# Actual usage
pct exec 611 -- free -h
```

**Solution:**
```bash
# Increase memory
pct set 611 --memory 2048

# Check for memory leaks
pct exec 611 -- ps aux --sort=-%mem | head -10
```

### Issue: Slow storage

**Diagnosis:**
```bash
# Test disk I/O
dd if=/dev/zero of=/tmp/test bs=1M count=1000 oflag=direct

# Check LVM usage
lvs -o lv_name,data_percent
```

**Solution:**
```bash
# Extend storage
pct resize 611 rootfs +20G

# Move to faster storage if available
pct move-volume 611 rootfs new-storage
```

---

## ISO Issues

### Issue: ISO not found

**Error:**
```
file '/var/lib/vz/template/iso/xxx.iso' does not exist
```

**Solution:**
```bash
# 1. List available ISOs
ls -lh /var/lib/vz/template/iso/

# 2. Upload via Web UI
# Datacenter → pve → local → ISO Images → Upload

# 3. Or download manually
cd /var/lib/vz/template/iso/

# Security Onion (manual download required)
# Visit: https://github.com/Security-Onion-Solutions/securityonion/releases
# Download ISO and upload

# Kali Linux
wget https://cdimage.kali.org/kali-2024.4/kali-linux-2024.4-installer-amd64.iso
```

### Issue: Invalid ISO

**Symptoms:**
- VM won't boot from ISO
- Installation fails

**Solution:**
```bash
# 1. Verify ISO integrity
cd /var/lib/vz/template/iso/
sha256sum your-iso.iso
# Compare with official checksum

# 2. Re-download if corrupted
rm your-iso.iso
# Download again

# 3. Try different ISO version
# Check official website for alternative versions
```

---

## Quick Diagnostic Commands

```bash
# Check everything
./scripts/check-system-status.sh

# Or manually:

# 1. Proxmox version
pveversion

# 2. SDN status
pvesh get /cluster/sdn/status
pvesh get /cluster/sdn/zones
pvesh get /cluster/sdn/vnets

# 3. Container status
pct list

# 4. Network connectivity
for ct in 611 612 621 622 630; do
    echo "=== CT $ct ==="
    pct exec $ct -- ip a | grep "inet "
done

# 5. Firewall status
tail -20 /var/log/pve-firewall.log

# 6. Storage
df -h
lvs -o lv_name,data_percent

# 7. Resources
free -h
uptime
```

---

## Getting Help

If issues persist:

1. **Check logs:**
   ```bash
   journalctl -xe
   tail -f /var/log/pve-firewall.log
   tail -f /var/log/syslog
   ```

2. **Gather information:**
   - Proxmox version
   - Error messages
   - Configuration files
   - Relevant logs

3. **Search existing issues:**
   - [GitHub Issues](https://github.com/yourusername/proxmox-sdn-security-lab/issues)

4. **Create new issue:**
   - Use bug template
   - Include all diagnostics
   - Sanitize sensitive data

---

## Emergency Recovery

### Reset SDN completely

```bash
# WARNING: This will destroy all SDN configuration

# 1. Stop containers
for ct in {611..640}; do pct stop $ct 2>/dev/null; done

# 2. Delete VNets
for vnet in mgt dmz int sec isol red; do
    pvesh delete /cluster/sdn/vnets/$vnet 2>/dev/null
done

# 3. Delete zones
for zone in mgmt dmz internal sec isol red; do
    pvesh delete /cluster/sdn/zones/$zone 2>/dev/null
done

# 4. Apply
pvesh set /cluster/sdn

# 5. Re-run setup
./scripts/setup-sdn-complete.sh
```

### Factory reset (nuclear option)

```bash
# WARNING: This will destroy EVERYTHING

# Backup first!
vzdump --all --storage local --compress gzip

# Delete all containers
for ct in $(pct list | awk 'NR>1 {print $1}'); do
    pct destroy $ct
done

# Delete all VMs
for vm in $(qm list | awk 'NR>1 {print $1}'); do
    qm destroy $vm
done

# Reset SDN
# (use reset SDN steps above)

# Re-deploy
./scripts/deploy-complete-security-lab.sh
```

---

**Still stuck? Open an issue with full diagnostics!**
