#!/bin/bash

# ==========================================================
# CLOUDFLARE ORIGIN DNS A RECORD VERIFICATION
# Checks actual Cloudflare DNS record content,
# including records with proxy enabled.
# ==========================================================

TARGET_IP="172.187.163.232"
DOMAIN_FILE="/opt/domain.txt"

# Set CF_API_TOKEN as an environment variable before running.

API_URL="https://api.cloudflare.com/client/v4"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

PASS=0
REVIEW=0
FAILED=0
ERRORS=0
TOTAL=0

if [[ -z "$CF_API_TOKEN" ]]; then
    echo "ERROR: Cloudflare API token is not configured."
    echo 'Run: export CF_API_TOKEN=""'
    exit 1
fi

if [[ ! -f "$DOMAIN_FILE" ]]; then
    echo "ERROR: Domain file not found: $DOMAIN_FILE"
    exit 1
fi

for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "ERROR: $cmd is missing. Install it first."
        exit 1
    fi
done

api_get() {
    curl -sS --fail-with-body \
        --connect-timeout 10 \
        --max-time 30 \
        -H "Authorization: Bearer $CF_API_TOKEN" \
        -H "Content-Type: application/json" \
        "$1"
}

echo "Fetching Cloudflare zones..."

# Get all accessible zones
ZONES=()
PAGE=1

while true; do

    RESPONSE=$(api_get \
        "$API_URL/zones?per_page=50&page=$PAGE") || {
        echo "ERROR: Failed to fetch Cloudflare zones."
        exit 1
    }

    if ! jq -e '.success == true' >/dev/null <<< "$RESPONSE"; then
        echo "ERROR: Cloudflare API rejected the request."
        jq -r '.errors[]?.message' <<< "$RESPONSE"
        exit 1
    fi

    while IFS= read -r line; do
        ZONES+=("$line")
    done < <(jq -r '.result[] | [.id,.name] | @tsv' <<< "$RESPONSE")

    TOTAL_PAGES=$(jq -r '.result_info.total_pages // 1' <<< "$RESPONSE")

    [[ "$PAGE" -ge "$TOTAL_PAGES" ]] && break

    PAGE=$((PAGE + 1))

done

echo "Accessible zones: ${#ZONES[@]}"
echo

printf "%-45s %-25s %-12s %-12s\n" \
    "DOMAIN" "CLOUDFLARE A RECORD" "PROXY" "STATUS"

echo "------------------------------------------------------------------------------------------------"

while IFS= read -r domain || [[ -n "$domain" ]]; do

    domain=$(echo "$domain" | tr -d '\r' | xargs)

    [[ -z "$domain" || "$domain" == \#* ]] && continue

    TOTAL=$((TOTAL + 1))

    # Find the longest matching Cloudflare zone
    MATCHED_ZONE_ID=""
    MATCHED_ZONE_NAME=""
    BEST_LENGTH=0

    for zone in "${ZONES[@]}"; do

        IFS=$'\t' read -r zone_id zone_name <<< "$zone"

        if [[ "$domain" == "$zone_name" ||
              "$domain" == *."$zone_name" ]]; then

            if [[ ${#zone_name} -gt $BEST_LENGTH ]]; then
                BEST_LENGTH=${#zone_name}
                MATCHED_ZONE_ID="$zone_id"
                MATCHED_ZONE_NAME="$zone_name"
            fi
        fi
    done

    if [[ -z "$MATCHED_ZONE_ID" ]]; then
        printf "%-45s %-25s %-12s " "$domain" "-" "-"
        echo -e "${RED}ZONE NOT FOUND${NC}"
        ERRORS=$((ERRORS + 1))
        continue
    fi

    # Query actual Cloudflare A records
    RESPONSE=$(api_get \
        "$API_URL/zones/$MATCHED_ZONE_ID/dns_records?type=A&name=$domain&per_page=100") || {
        printf "%-45s %-25s %-12s " "$domain" "-" "-"
        echo -e "${RED}API ERROR${NC}"
        ERRORS=$((ERRORS + 1))
        continue
    }

    if ! jq -e '.success == true' >/dev/null <<< "$RESPONSE"; then
        printf "%-45s %-25s %-12s " "$domain" "-" "-"
        echo -e "${RED}API ERROR${NC}"
        ERRORS=$((ERRORS + 1))
        continue
    fi

    RECORD_COUNT=$(jq '.result | length' <<< "$RESPONSE")

    if [[ "$RECORD_COUNT" -eq 0 ]]; then

        printf "%-45s %-25s %-12s " "$domain" "NO A RECORD" "-"
        echo -e "${YELLOW}NO A RECORD${NC}"
        REVIEW=$((REVIEW + 1))
        continue

    fi

    A_IPS=$(jq -r '[.result[].content] | unique | join(",")' <<< "$RESPONSE")

    PROXY=$(jq -r '
        if all(.result[]; .proxied == true) then "ENABLED"
        elif all(.result[]; .proxied == false) then "DISABLED"
        else "MIXED"
        end
    ' <<< "$RESPONSE")

    # Compare actual Cloudflare A record content with target
    if jq -e --arg target "$TARGET_IP" \
        '.result | any(.[]; .content == $target)' \
        >/dev/null <<< "$RESPONSE"; then

        STATUS="PASS"
        PASS=$((PASS + 1))
        COLOR="$GREEN"

    else

        STATUS="MISMATCH"
        REVIEW=$((REVIEW + 1))
        COLOR="$YELLOW"

    fi

    printf "%-45s %-25s %-12s " \
        "$domain" "$A_IPS" "$PROXY"

    echo -e "${COLOR}${STATUS}${NC}"

done < "$DOMAIN_FILE"

echo
echo "=============================================================="
echo "                 DNS VERIFICATION SUMMARY"
echo "=============================================================="
echo "Target Origin IP : $TARGET_IP"
echo "Total Domains    : $TOTAL"
echo -e "PASS             : ${GREEN}$PASS${NC}"
echo -e "MISMATCH         : ${YELLOW}$REVIEW${NC}"
echo -e "ERROR            : ${RED}$ERRORS${NC}"
echo "=============================================================="
