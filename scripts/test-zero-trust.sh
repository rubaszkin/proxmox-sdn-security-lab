#!/bin/bash
# test-zero-trust.sh
# Test Zero Trust firewall rules

echo "=========================================="
echo "  Testing Zero Trust Firewall Rules"
echo "=========================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

test_count=0
pass_count=0
fail_count=0

# Function to test connection
test_connection() {
    local test_name=$1
    local from_ct=$2
    local to_host=$3
    local to_port=$4
    local expected=$5  # "pass" or "fail"
    
    test_count=$((test_count + 1))
    
    echo -n "Test $test_count: $test_name ... "
    
    # Check if container exists
    if ! pct status $from_ct &>/dev/null; then
        echo -e "${YELLOW}SKIP${NC} (CT $from_ct not found)"
        return
    fi
    
    # Test connection
    if pct exec $from_ct -- timeout 3 nc -zv $to_host $to_port &>/dev/null; then
        result="success"
    else
        result="blocked"
    fi
    
    # Check if result matches expected
    if [ "$expected" = "pass" ] && [ "$result" = "success" ]; then
        echo -e "${GREEN}✓ PASS${NC} (connection allowed)"
        pass_count=$((pass_count + 1))
    elif [ "$expected" = "fail" ] && [ "$result" = "blocked" ]; then
        echo -e "${GREEN}✓ PASS${NC} (connection blocked)"
        pass_count=$((pass_count + 1))
    else
        echo -e "${RED}✗ FAIL${NC} (expected: $expected, got: $result)"
        fail_count=$((fail_count + 1))
    fi
}

# Test 1: Web → App (should work)
echo "[Web Tier → App Tier]"
test_connection "Web(611) → App(621):8080" 611 "10.0.30.100" 8080 "pass"
test_connection "Web(612) → App(622):8080" 612 "10.0.30.100" 8080 "pass"
echo ""

# Test 2: Web → DB (should be blocked)
echo "[Web Tier → Database] (should be BLOCKED)"
test_connection "Web(611) → DB(630):5432" 611 "10.0.30.10" 5432 "fail"
test_connection "Web(612) → DB(630):5432" 612 "10.0.30.10" 5432 "fail"
echo ""

# Test 3: App → DB (should work)
echo "[App Tier → Database]"
test_connection "App(621) → DB(630):5432" 621 "10.0.30.10" 5432 "pass"
test_connection "App(622) → DB(630):5432" 622 "10.0.30.10" 5432 "pass"
echo ""

# Test 4: DB → Internet (should be blocked in production)
echo "[Database → Internet] (should be BLOCKED in production)"
test_connection "DB(630) → Internet:443" 630 "8.8.8.8" 443 "fail"
echo ""

# Test 5: Web → Internet (should work for updates)
echo "[Web Tier → Internet] (updates)"
test_connection "Web(611) → Internet:443" 611 "8.8.8.8" 443 "pass"
echo ""

# Test 6: Cross-tier unauthorized access
echo "[Unauthorized Cross-Tier Access] (should be BLOCKED)"
test_connection "App(621) → Web(611):80" 621 "192.168.20.100" 80 "fail"
test_connection "DB(630) → App(621):8080" 630 "10.0.30.100" 8080 "fail"
echo ""

# Summary
echo "=========================================="
echo "  Test Results Summary"
echo "=========================================="
echo ""
echo "Total tests: $test_count"
echo -e "Passed: ${GREEN}$pass_count${NC}"
echo -e "Failed: ${RED}$fail_count${NC}"
echo ""

if [ $fail_count -eq 0 ]; then
    echo -e "${GREEN}✓ All tests passed! Zero Trust firewall working correctly.${NC}"
    echo ""
    echo "Firewall logs:"
    echo "  tail -f /var/log/pve-firewall.log"
    exit 0
else
    echo -e "${RED}✗ Some tests failed. Please check firewall configuration.${NC}"
    echo ""
    echo "Troubleshooting:"
    echo "  1. Check firewall status:"
    echo "     pvesh get /nodes/$(hostname)/lxc/611/firewall/options"
    echo ""
    echo "  2. Check firewall rules:"
    echo "     pvesh get /nodes/$(hostname)/lxc/611/firewall/rules"
    echo ""
    echo "  3. Check firewall logs:"
    echo "     tail -f /var/log/pve-firewall.log"
    echo ""
    echo "  4. Re-apply firewall:"
    echo "     ./apply-zero-trust-firewall.sh"
    exit 1
fi
