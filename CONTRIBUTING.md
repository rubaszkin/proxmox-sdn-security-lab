# Contributing to Proxmox SDN Security Lab

Thank you for your interest in contributing! This document provides guidelines for contributing to the project.

## 🤝 How to Contribute

### Reporting Bugs

Before creating bug reports, please check existing issues. When creating a bug report, include:

- **Clear title and description**
- **Proxmox VE version** (`pveversion`)
- **Steps to reproduce**
- **Expected vs actual behavior**
- **Relevant logs** (sanitize sensitive info)
- **Screenshots** (if applicable)

**Template:**
```
**Environment:**
- Proxmox VE: 9.1.x
- RAM: 128GB
- Storage: 1TB NVMe

**Steps to Reproduce:**
1. Run ./scripts/setup-sdn-complete.sh
2. Error occurs at step X

**Expected Behavior:**
SDN zones should be created

**Actual Behavior:**
Error: zone ID too long

**Logs:**
[paste relevant logs]
```

### Suggesting Features

Feature suggestions are welcome! Please include:

- **Use case** - Why is this needed?
- **Proposed solution** - How would it work?
- **Alternatives considered** - Other approaches?
- **Impact** - Who benefits?

### Pull Requests

1. **Fork the repository**
2. **Create a feature branch** (`git checkout -b feature/amazing-feature`)
3. **Make your changes**
4. **Test thoroughly**
5. **Commit with clear messages** (`git commit -m 'Add amazing feature'`)
6. **Push to branch** (`git push origin feature/amazing-feature`)
7. **Open Pull Request**

#### PR Guidelines

- ✅ One feature/fix per PR
- ✅ Clear description of changes
- ✅ Update documentation if needed
- ✅ Test on clean Proxmox installation
- ✅ Follow existing code style
- ✅ Add comments for complex logic

### Code Style

**Bash Scripts:**
```bash
#!/bin/bash
# script-name.sh
# Brief description

set -e  # Exit on error

# Clear variable names
DESCRIPTIVE_NAME="value"

# Functions with comments
function_name() {
    local param=$1
    # What this does
    command
}

# Error handling
if [ condition ]; then
    echo "✓ Success message"
else
    echo "✗ Error message"
    exit 1
fi
```

**Documentation:**
- Clear headings
- Code blocks with language tags
- Examples for each feature
- Troubleshooting sections

## 🧪 Testing

Before submitting, test on:

- ✅ Fresh Proxmox VE 9.1 installation
- ✅ Minimum hardware specs (64GB RAM)
- ✅ All scripts run without errors
- ✅ Documentation is accurate

### Test Checklist

- [ ] LVM warnings fixed
- [ ] Templates download successfully
- [ ] SDN zones created (check Web UI)
- [ ] VNets configured with DHCP
- [ ] Containers deploy successfully
- [ ] Firewall rules applied
- [ ] Zero Trust tests pass
- [ ] No errors in logs

## 📝 Documentation

### When to Update Docs

- New features added
- Scripts modified
- Bug fixes
- Configuration changes
- New troubleshooting solutions

### Documentation Structure

```
docs/
├── Complete-SDN-Security-Lab-Tutorial.md  # Main guide
├── Troubleshooting.md                     # Common issues
├── Proxmox-SDN-Naming-Quick-Reference.md  # SDN naming rules
├── Fix-LVM-Thin-Pool-Warnings.md          # LVM config
└── Download-LXC-Templates-Guide.md        # Templates
```

## 🐛 Known Issues

Check [Issues](https://github.com/yourusername/proxmox-sdn-security-lab/issues) for:

- Current bugs
- Work in progress
- Planned features
- Help wanted

## 💬 Communication

- **Issues**: Bug reports, feature requests
- **Discussions**: Questions, ideas, general chat
- **Pull Requests**: Code contributions

### Response Time

- Bug reports: 1-3 days
- Feature requests: 1 week
- Pull requests: 3-7 days

## 🏆 Recognition

Contributors will be:

- Listed in README.md
- Credited in release notes
- Mentioned in changelog

## 📋 Project Structure

```
proxmox-sdn-security-lab/
├── README.md                    # Main documentation
├── LICENSE                      # MIT License
├── CONTRIBUTING.md              # This file
├── .gitignore                   # Git ignore rules
├── docs/                        # Documentation
│   ├── Complete-SDN-Security-Lab-Tutorial.md
│   ├── Troubleshooting.md
│   └── ...
└── scripts/                     # Deployment scripts
    ├── fix-lvm-warnings.sh
    ├── download-templates.sh
    ├── setup-sdn-complete.sh
    ├── deploy-*.sh
    └── deploy-complete-security-lab.sh
```

## 🎯 Priority Areas

Help needed with:

1. **Testing** - Test on different hardware configurations
2. **Documentation** - Improve guides, add examples
3. **Automation** - Terraform, Ansible integration
4. **Features** - Multi-node clustering, cloud integration
5. **Bug Fixes** - Fix reported issues

## ✅ Acceptance Criteria

For PR to be merged:

- [ ] Code works on clean Proxmox 9.1
- [ ] Documentation updated
- [ ] No breaking changes (or documented)
- [ ] Tests pass
- [ ] Code style followed
- [ ] Commits are clean

## 🚫 What We Don't Accept

- ❌ Malicious code
- ❌ Unlicensed code
- ❌ Breaking changes without discussion
- ❌ Undocumented features
- ❌ Untested code

## 🙏 Thank You!

Every contribution helps make this project better for the cybersecurity community.

Questions? Open an issue or discussion!

---

**Code of Conduct**: Be respectful, collaborative, and constructive.
