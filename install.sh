#!/bin/bash

# RTRWNET Management & Billing System Installer
# Specifically for VPS and NAT VPS (Ubuntu/Debian)
# Last Updated: 2025

set -e

clear

# Error handling function
failure() {
  echo -e "\n${RED}${BOLD}❌ An error occurred during installation!${NC}"
  echo -e "If you need help, contact: ${CYAN}https://t.me/GbtTapiPngnSndiri${NC}"
  exit 1
}
trap failure ERR

# Color Definitions
CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
NC='\033[0m' # No Color

echo -e "${CYAN}${BOLD}"
echo " ██╗  ██╗███████╗███╗   ██╗██████╗ ██████╗ ██╗"
echo " ██║  ██║██╔════╝████╗  ██║██╔══██╗██╔══██╗██║"
echo " ███████║█████╗  ██╔██╗ ██║██║  ██║██████╔╝██║"
echo " ██╔══██║██╔══╝  ██║╚██╗██║██║  ██║██╔══██╗██║"
echo " ██║  ██║███████╗██║ ╚████║██████╔╝██║  ██║██║"
echo " ╚═╝  ╚═╝╚══════╝╚═╝  ╚═══╝╚═════╝ ╚═╝  ╚═╝╚═╝"
echo -e "       ${GREEN}RTRWNET MANAGEMENT & BILLING SYSTEM${NC}"
echo -e "            ${YELLOW}${BOLD}Installer by Hendri${NC}"
echo -e "      ${CYAN}Support: https://t.me/GbtTapiPngnSndiri${NC}"
echo -e "${CYAN}----------------------------------------------------${NC}"
echo -e " System: Ubuntu/Debian Support"
echo -e "${CYAN}----------------------------------------------------${NC}"

# 1. Update & Install Basic Dependencies
echo "[1/6] Updating system and installing basic packages..."
sudo apt-get update -y
sudo apt-get install -y git curl build-essential sqlite3 openssl iproute2

# Detect IP and Network Environment
echo "Detecting network configuration..."
PUBLIC_IP=$(curl -s -m 10 https://ifconfig.me || curl -s -m 10 https://api.ipify.org || echo "YOUR-IP")
LOCAL_IP=$(hostname -I | awk '{print $1}')

if [[ "$PUBLIC_IP" == "$LOCAL_IP" ]] || [[ "$PUBLIC_IP" == "YOUR-IP" ]]; then
    SERVER_TYPE="Standard VPS (Public IP)"
else
    SERVER_TYPE="NAT VPS (Port Forwarding)"
fi

# 2. Install Node.js 20
REINSTALL_NODE="n"
if command -v node &> /dev/null; then
    echo "[2/6] Node.js $(node -v) is already installed."
    read -p "Do you want to reinstall/update Node.js 20? [y/N]: " REINSTALL_NODE < /dev/tty
fi

if [[ $REINSTALL_NODE =~ ^([yY][eE][sS]|[yY])$ ]] || ! command -v node &> /dev/null || [ "$(node -v | cut -d'.' -f1)" != "v20" ]; then
    echo "[2/6] Installing/Updating Node.js 20..."
    sudo rm -f /etc/apt/sources.list.d/nodesource.list || true
    curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
    sudo apt-get install -y nodejs
else
    echo "[2/6] Using existing Node.js version."
fi

# 3. Clone Repository
echo ""
echo "--- DIRECTORY CONFIGURATION ---"
read -p "Enter installation folder name [default: billing-rtrw]: " CUSTOM_DIR < /dev/tty
REPO_DIR=${CUSTOM_DIR:-"billing-rtrw"}
PM2_NAME=$REPO_DIR

REINSTALL_APP="n"

if [ -d "$REPO_DIR" ]; then
    echo ""
    echo "[3/6] Directory $REPO_DIR already exists."
    read -p "Do you want to reinstall the application (Delete old data)? [y/N]: " REINSTALL_APP < /dev/tty
    if [[ $REINSTALL_APP =~ ^([yY][eE][sS]|[yY])$ ]]; then
        echo "Removing old directory..."
        rm -rf "$REPO_DIR"
    fi
fi

if [ ! -d "$REPO_DIR" ]; then
    echo "[3/6] Downloading source code..."
    git clone https://github.com/alfrank88/barnet-billing.git $REPO_DIR
    cd $REPO_DIR
else
    echo "[3/6] Updating source code (git pull)..."
    cd $REPO_DIR
    git pull
fi

# 4. Port Configuration (Important for NAT VPS)
echo ""
echo "--- NETWORK CONFIGURATION ---"
echo "Choose port configuration method:"
echo "1) Default (4000)"
echo "2) Custom (Manual input)"
echo "3) Automatic (Find available port starting from 4000)"
read -p "Your choice [1/2/3, default 1]: " port_choice < /dev/tty

case ${port_choice:-1} in
    2)
        read -p "Enter custom port: " custom_port < /dev/tty
        PORT=${custom_port:-4000}
        ;;
    3)
        echo "Searching for an available port..."
        PORT=4000
        while ss -tuln | grep -q ":$PORT " 2>/dev/null; do
            PORT=$((PORT + 1))
        done
        echo "✓ Port found: $PORT"
        ;;
    *)
        PORT=4000
        ;;
esac
echo "The application will run on port: $PORT"
echo "----------------------------"

# 5. Setup settings.json with complete validation
echo "[4/6] Configuring settings.json..."
if [ ! -f "settings.json" ]; then
    # Create new settings.json file with all required fields
    RANDOM_SECRET=$(openssl rand -hex 24)
    RANDOM_API_KEY=$(openssl rand -hex 16)
    cat <<EOF > settings.json
{
  "genieacs_url": "http://localhost:7557",
  "genieacs_username": "admin",
  "genieacs_password": "admin",
  "genieacs_timeout": 30000,
  "genieacs_monitoring_enabled": true,
  "genieacs_monitoring_interval": 6,
  "genieacs_rxpower_threshold": -27,
  "company_header": "BILLING SYSTEM",
  "footer_info": "Unlimited Quota Internet, Affordable Prices, Fast Service",
  "timezone": "Asia/Jakarta",
  "server_port": $PORT,
  "server_host": "0.0.0.0",
  "session_secret": "$RANDOM_SECRET",
  "admin_username": "admin",
  "admin_password": "admin123",
  "admin_api_key": "$RANDOM_API_KEY",
  "company_phone": "628977345640",
  "company_email": "admin@company.com",
  "company_address": "Your Office Address",
  "company_manager": "Administrator",
  "operational_hours": "Every Day: 08:00 - 22:00",
  "whatsapp_enabled": false,
  "whatsapp_auth_folder": "auth_info_baileys",
  "whatsapp_lid_map_file": "data/wa-lid-map.json",
  "whatsapp_admin_numbers": [],
  "whatsapp_broadcast_delay": 60,
  "telegram_enabled": false,
  "telegram_bot_token": "",
  "telegram_admin_id": "",
  "login_otp_enabled": false,
  "mikrotik_host": "192.168.8.1",
  "mikrotik_user": "admin",
  "mikrotik_password": "admin",
  "mikrotik_port": 8728,
  "multi_router_mode": "disabled",
  "default_router_id": "",
  "isolir_day": 20,
  "usage_tracking_enabled": true,
  "office_lat": "1.563623",
  "office_lng": "124.877533",
  "attendance_geofencing": true,
  "attendance_radius": 100,
  "public_base_url": "",
  "default_gateway": "tripay",
  "tripay_enabled": false,
  "tripay_mode": "sandbox",
  "tripay_api_key": "",
  "tripay_private_key": "",
  "tripay_merchant_code": "",
  "midtrans_enabled": false,
  "midtrans_mode": "sandbox",
  "midtrans_server_key": "",
  "xendit_enabled": false,
  "xendit_api_key": "",
  "duitku_enabled": false,
  "duitku_mode": "sandbox",
  "duitku_merchant_code": "",
  "duitku_api_key": "",
  "digiflazz_username": "",
  "digiflazz_api_key": "",
  "digiflazz_webhook_secret": "",
  "digiflazz_webhook_id": "",
  "digiflazz_markup": 0,
  "qris_static_enabled": false,
  "qris_static_payload": "",
  "qris_static_qr_url": "",
  "qris_file": "",
  "auto_backup_enabled": false,
  "collector_auto_approve": false,
  "use_builtin_acs": false,
  "logo_file": "",
  "radius_enabled": false,
  "radius_secret": "secret123",
  "radius_auth_port": "1812",
  "radius_acct_port": "1813",
  "radius_isolir_action": "pool",
  "radius_isolir_pool": "isolir",
  "radius_limit_simultaneous": "1",
  "radius_default_rate_limit": "5M/10M",
  "radius_isolir_rate_limit": "512k/512k",
  "radius_isolir_ip_pool_enabled": true,
  "radius_isolir_ip_pool_start": "10.10.99.2",
  "radius_isolir_ip_pool_end": "10.10.99.254",
  "radius_ip_pool_enabled": true,
  "radius_ip_pool_start": "10.10.10.2",
  "radius_ip_pool_end": "10.10.10.254",
  "radius_framed_pool": "pool-pppoe"
}
EOF
    echo "✓ settings.json file successfully created."
else
    # Update only the port in the existing file, keeping other configurations
    node -e "
const fs = require('fs');
const settings = JSON.parse(fs.readFileSync('settings.json', 'utf8'));
settings.server_port = parseInt('$PORT') || 4000;
settings.server_host = '0.0.0.0';
fs.writeFileSync('settings.json', JSON.stringify(settings, null, 2));
console.log('✓ settings.json successfully updated.');
"
fi

# 6. Install NPM Packages
echo "[5/6] Installing application dependencies (this may take a while)..."
# Automate Swap creation if RAM < 1GB to prevent ENOMEM errors
TOTAL_RAM=$(free -m | awk '/^Mem:/{print $2}')
if [ "$TOTAL_RAM" -lt 1024 ]; then
    echo "⚠️ Low RAM detected ($TOTAL_RAM MB). Setting up a 1GB swap file for smooth installation..."
    if [ ! -f /swapfile ]; then
        sudo fallocate -l 1G /swapfile || sudo dd if=/dev/zero of=/swapfile bs=1M count=1024
        sudo chmod 600 /swapfile
        sudo mkswap /swapfile
        sudo swapon /swapfile
        echo "✓ Swap file successfully activated."
    fi
fi

if npm install --omit=dev --no-audit --no-fund 2>&1; then
    echo "✓ Dependencies successfully installed."
    # Fix permissions after npm install (important if using sudo)
    if [ -f "package.json" ]; then
        current_user=$(whoami)
        if [ "$current_user" = "root" ] && [ ! -z "$SUDO_USER" ]; then
            echo "Fixing file ownership for user $SUDO_USER..."
            chown -R $SUDO_USER:$SUDO_USER .
        fi
    fi
else
    echo "❌ Failed to install dependencies. Check your internet connection and disk space."
    exit 1
fi

# 7. Setup PM2 (Process Manager)
echo ""
echo "--- PROCESS CONFIGURATION ---"
read -p "Use PM2 to run the application automatically (Background)? [Y/n]: " use_pm2 < /dev/tty

if [[ ! $use_pm2 =~ ^([nN][oO]|[nN])$ ]]; then
    echo "[6/6] Configuring PM2..."
    if ! command -v pm2 &> /dev/null; then
        echo "Installing PM2 globally..."
        sudo npm install -g pm2
    fi
    
    # Stop old process if it exists and start the new one
    pm2 stop $PM2_NAME 2>/dev/null || true
    pm2 delete $PM2_NAME 2>/dev/null || true
    pm2 start app-customer.js --name $PM2_NAME
    pm2 save
    
    # Setup PM2 startup boot script
    if command -v systemctl &> /dev/null; then
        echo "Setting PM2 to autostart on boot..."
        pm2 startup systemd -u $(whoami) --hp $(eval echo ~$(whoami)) 2>/dev/null || true
        pm2 save
    fi
    
    echo "✓ Application is now running in the background via PM2."
    
    # Test application
    sleep 2
    if curl -s http://localhost:$PORT/health > /dev/null 2>&1; then
        echo "✅ Application successfully started!"
    else
        echo "⚠️ Application is starting up, please wait a moment..."
        sleep 3
    fi
else
    echo "[6/6] PM2 skipped. Installation complete."
    echo "You can run the application manually with the command: npm start"
fi

# 8. Setup Database (if it doesn't exist yet)
echo ""
echo "Checking database..."
if [ ! -d "database" ]; then
    mkdir -p database
    echo "✓ Database folder successfully created."
fi

# 9. Setup Telegram Auto Backup (Integration)
echo ""
echo "--- TELEGRAM AUTO BACKUP CONFIGURATION (OPTIONAL) ---"
read -p "Install Auto Backup Bot to Telegram? [y/N]: " install_backup < /dev/tty

if [[ $install_backup =~ ^([yY][eE][sS]|[yY])$ ]]; then
    echo "Configuring Backup Bot..."
    
    # Fetch data from settings.json using Node.js
    BOT_TOKEN=$(node -e "try { const s = JSON.parse(require('fs').readFileSync('settings.json', 'utf8')); console.log(s.telegram_bot_token || ''); } catch(e) { console.log(''); }")
    ADMIN_ID=$(node -e "try { const s = JSON.parse(require('fs').readFileSync('settings.json', 'utf8')); console.log(s.telegram_admin_id || ''); } catch(e) { console.log(''); }")

    if [ -z "$BOT_TOKEN" ] || [ -z "$ADMIN_ID" ]; then
        echo "⚠️ Data Telegram not found in settings.json."
        read -p "Enter Telegram Bot Token: " NEW_TOKEN < /dev/tty
        read -p "Enter Telegram Admin Chat ID: " NEW_ID < /dev/tty
        
        # Update settings.json
        if [ ! -z "$NEW_TOKEN" ] && [ ! -z "$NEW_ID" ]; then
            node -e "const fs = require('fs'); const s = JSON.parse(fs.readFileSync('settings.json', 'utf8')); s.telegram_bot_token = '$NEW_TOKEN'; s.telegram_admin_id = '$NEW_ID'; s.telegram_enabled = true; fs.writeFileSync('settings.json', JSON.stringify(s, null, 2));"
            BOT_TOKEN=$NEW_TOKEN
            ADMIN_ID=$NEW_ID
            echo "✓ Telegram configuration successfully saved."
        else
            echo "❌ Invalid Bot Token and Admin ID, skipped."
        fi
    fi

    # Run Backup Installer from Hendri's repository
    if [ ! -z "$BOT_TOKEN" ] && [ ! -z "$ADMIN_ID" ]; then
        export TG_TOKEN="$BOT_TOKEN"
        export TG_CHAT_ID="$ADMIN_ID"
        export BACKUP_DIRS="$(pwd)/database $(pwd)/backups"

        echo "Downloading backup script from repository..."
        
        if curl -fsSL https://raw.githubusercontent.com/heruhendri/Installer-Backup-Vps-Bot-Telegram/master/install-backupvps-telegram.sh | bash; then
            echo "✓ Telegram Auto Backup has been successfully configured."
        else
            echo "⚠️ Failed to download backup script. You can configure it manually later."
        fi
    fi
else
    echo "Telegram Backup skipped. You can configure it later in the admin panel."
fi

echo ""
echo "===================================================="
echo "             INSTALLATION COMPLETE                  "
echo "===================================================="
echo ""
echo "📁 Installation Directory : $REPO_DIR"
echo "🖥️  Server Type            : $SERVER_TYPE"
echo "🌐 Public IP              : $PUBLIC_IP"
echo "🖧 Local IP               : $LOCAL_IP"
echo "⚙️  Port                   : $PORT"
echo ""
echo "-------- ACCESS INFORMATION --------"
echo "🔗 Admin Portal           : http://$PUBLIC_IP:$PORT/admin/login"
echo "📊 Customer Portal        : http://$PUBLIC_IP:$PORT/customer"
echo "🛠️  Tech Portal            : http://$PUBLIC_IP:$PORT/tech/login"
echo "📱 Agent Portal           : http://$PUBLIC_IP:$PORT/agent/login"
echo ""
echo "👤 Default Username       : admin"
echo "🔑 Default Password       : admin123"
echo ""
echo "---- USEFUL COMMANDS ----"
echo "Check application status  : pm2 status"
echo "Restart application       : pm2 restart $PM2_NAME"
echo "View real-time logs       : pm2 logs $PM2_NAME"
echo "Stop application          : pm2 stop $PM2_NAME"
echo "Start application         : pm2 start $PM2_NAME"
echo "Remove from PM2           : pm2 delete $PM2_NAME"
echo ""
echo "---- FURTHER CONFIGURATION ----"
echo "Edit settings             : nano settings.json"
echo "Documentation             : https://github.com/heruhendri/billing-rtrw"
echo "Support                   : https://t.me/GbtTapiPngnSndiri"
echo ""
echo -e "${CYAN}----------------------------------------------------${NC}"
echo -e "       ${GREEN}${BOLD}✅ Installation completed successfully!${NC}"
echo -e "       ${CYAN}Enjoy your RTRWNET System - By Hendri${NC}"
echo -e "${CYAN}====================================================${NC}"
