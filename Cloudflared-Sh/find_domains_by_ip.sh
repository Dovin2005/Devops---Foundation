#!/bin/bash

# =====================================================
# CLOUDFLARE IP TO DOMAIN VERIFICATION
# =====================================================

API_URL="https://api.cloudflare.com/client/v4"

# Configuration
TARGET_IP="172.187.163.232"
CF_API_TOKEN=""

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo "=================================================="
echo "       CLOUDFLARE IP TO DOMAIN VERIFICATION"
echo "=================================================="
echo
echo "Target IP: $TARGET_IP"
echo

# Check dependencies
for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo -e "${RED}ERROR: $cmd is not installed.${NC}"
        exit 1
    fi
done

# Check API token
if [[ -z "$CF_API_TOKEN" || "$CF_API_TOKEN" == "PASTE_YOUR_NEW_CLOUDFLARE_TOKEN_HERE" ]]; then
    echo -e "${RED}ERROR: Configure your Cloudflare API token.${NC}"
    exit 1
fi

# Verify API token
echo "Verifying Cloudflare API token..."

VERIFY=$(curl -sS \
    --connect-timeout 10 \
    --max-time 30 \
    -H "Authorization: Bearer $CF_API_TOKEN" \
    "$API_URL/user/tokens/verify") || {
        echo -e "${RED}Unable to connect to Cloudflare API.${NC}"
        exit 1
    }

if ! jq -e '.success == true and .result.status == "active"' \
    >/dev/null <<< "$VERIFY"; then
    echo -e "${RED}Invalid or inactive Cloudflare API token.${NC}"
    jq -r '.errors[]?.message' <<< "$VERIFY"
    exit 1
fi

echo -e "${GREEN}API token verified successfully.${NC}"
echo

api_get() {
    curl -sS --fail-with-body \
        --connect-timeout 10 \
        --max-time 30 \
        -H "Authorization: Bearer $CF_API_TOKEN" \
        "$1"
}

# CSV report
REPORT="cloudflare_ip_${TARGET_IP//./_}_report.csv"

echo '"DOMAIN","IP ADDRESS","PROXY STATUS","ZONE"' > "$REPORT"

PAGE=1
MATCHES=0
ERRORS=0

echo "Fetching Cloudflare zones..."
echo

while true; do

    RESPONSE=$(api_get \
        "$API_URL/zones?per_page=50&page=$PAGE") || {
        echo -e "${RED}Failed to fetch Cloudflare zones.${NC}"
        ERRORS=$((ERRORS + 1))
        break
    }

    if ! jq -e '.success == true' >/dev/null <<< "$RESPONSE"; then
        jq -r '.errors[]?.message' <<< "$RESPONSE"
        ERRORS=$((ERRORS + 1))
        break
    fi

    TOTAL_PAGES=$(jq -r '.result_info.total_pages // 1' <<< "$RESPONSE")

    while IFS=$'\t' read -r ZONE_ID ZONE_NAME; do

        [[ -z "$ZONE_ID" ]] && continue

        echo "Checking zone: $ZONE_NAME"

        DNS_PAGE=1

        while true; do

            DNS_RESPONSE=$(api_get \
                "$API_URL/zones/$ZONE_ID/dns_records?type=A&per_page=500&page=$DNS_PAGE") || {
                echo -e "${RED}API error: $ZONE_NAME${NC}"
                ERRORS=$((ERRORS + 1))
                break
            }

            if ! jq -e '.success == true' >/dev/null <<< "$DNS_RESPONSE"; then
                echo -e "${RED}API error: $ZONE_NAME${NC}"
                jq -r '.errors[]?.message' <<< "$DNS_RESPONSE"
                ERRORS=$((ERRORS + 1))
                break
            fi

            while IFS=$'\t' read -r DOMAIN IP PROXY; do

                [[ -z "$DOMAIN" ]] && continue

                MATCHES=$((MATCHES + 1))

                printf "%-40s %-18s %-12s\n" \
                    "$DOMAIN" "$IP" "$PROXY"

                jq -nr \
                    --arg d "$DOMAIN" \
                    --arg ip "$IP" \
                    --arg p "$PROXY" \
                    --arg z "$ZONE_NAME" \
                    '[$d,$ip,$p,$z] | @csv' >> "$REPORT"

            done < <(
                jq -r --arg ip "$TARGET_IP" '
                    .result[]
                    | select(.content == $ip)
                    | [.name, .content,
                       (if .proxied then "ENABLED" else "DISABLED" end)]
                    | @tsv
                ' <<< "$DNS_RESPONSE"
            )

            DNS_TOTAL_PAGES=$(jq -r '.result_info.total_pages // 1' <<< "$DNS_RESPONSE")

            [[ "$DNS_PAGE" -ge "$DNS_TOTAL_PAGES" ]] && break

            DNS_PAGE=$((DNS_PAGE + 1))

        done

    done < <(
        jq -r '.result[] | [.id,.name] | @tsv' <<< "$RESPONSE"
    )

    [[ "$PAGE" -ge "$TOTAL_PAGES" ]] && break

    PAGE=$((PAGE + 1))

done

echo
echo "=================================================="
echo "                 FINAL REPORT"
echo "=================================================="
echo "Target IP       : $TARGET_IP"
echo "Matching Records: $MATCHES"
echo "API Errors      : $ERRORS"
echo "CSV Report      : $REPORT"
echo "=================================================="

if [[ "$MATCHES" -gt 0 ]]; then
    echo -e "${GREEN}Matching domains found!${NC}"
else
    echo -e "${YELLOW}No matching domains found.${NC}"
fi

unset CF_API_TOKEN
