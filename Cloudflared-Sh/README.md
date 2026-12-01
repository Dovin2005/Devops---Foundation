# Cloudflare IP-to-Domain Lookup

A Bash script to identify Cloudflare DNS A records matching a specific IP address across all accessible Cloudflare zones.

## 1. Install Required Packages

Update Ubuntu packages and install `curl` and `jq`.

```bash
sudo apt update
sudo apt install -y curl jq
```

Verify installation:

```bash
curl --version
jq --version
```

## 2. Generate Cloudflare API Token

1. Log in to the [Cloudflare Dashboard](https://dash.cloudflare.com/).
2. Navigate to **My Profile → API Tokens**.
3. Click **Create Token**.
4. Select **Create Custom Token**.
5. Enter a token name, for example `Cloudflare-DNS-Read`.
6. Configure the following permissions:

| Permission | Access |
|---|---|
| Zone | Read |
| DNS | Read |

7. Under **Zone Resources**, select the zones you want to check.
8. Click **Continue to summary**.
9. Click **Create Token**.
10. Copy the generated API token.

**Important:** Keep your API token secure. Never upload your real API token to GitHub.

## 3. Add the Script

Clone your GitHub repository:

```bash
git clone YOUR_GITHUB_REPOSITORY_URL
cd YOUR_REPOSITORY_NAME
```

Copy your `find_domains_by_ip.sh` script into this directory.

Example project structure:

```text
cloudflare-ip-lookup/
├── find_domains_by_ip.sh
└── README.md
```

## 4. Configure the API Token

Open your script:

```bash
nano find_domains_by_ip.sh
```

Paste your newly generated Cloudflare API token into the token configuration section of the script.

Save and exit.

**Security:** Do not commit or push a script containing a real API token to a public GitHub repository. Prefer reading the token from an environment variable.

## 5. Give Execute Permission

Run the following command:

```bash
chmod +x find_domains_by_ip.sh
```

Verify permissions:

```bash
ls -l find_domains_by_ip.sh
```

## 6. Execute the Script

Run:

```bash
./find_domains_by_ip.sh
```

The script will:

1. Verify the Cloudflare API token.
2. Retrieve accessible Cloudflare zones.
3. Fetch DNS A records from the zones.
4. Compare DNS record IP addresses with the configured target IP.
5. Display matching domains.
6. Generate a CSV report containing the matching records.

## 7. Check the Generated Report

Example report:

```text
cloudflare_ip_172_187_163_232_report.csv
```

View the report:

```bash
cat cloudflare_ip_172_187_163_232_report.csv
```

For easier viewing:

```bash
column -s, -t cloudflare_ip_172_187_163_232_report.csv | less -S
```

**Note:** The script checks only Cloudflare zones accessible to your API token and reports matching DNS A records.
