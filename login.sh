#!/bin/bash

# ========================================
# PTERODACTYL LOADING PAGE INSTALLER
# Versi: Pure Loading (Tanpa Proteksi)
# Langsung loading -> redirect ke login
# ========================================

# Warna
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# Config
PTERODACTYL_DIR="/var/www/pterodactyl"
BACKUP_DIR="/root/pterodactyl_backup_$(date +%Y%m%d_%H%M%S)"

# ========================================
# FUNGSI DETEKSI URL PANEL OTOMATIS
# ========================================
detect_panel_url() {
    echo -e "${BLUE}🔍 Mendeteksi URL Panel...${NC}"
    
    # 1. Cek dari .env
    if [[ -f "$PTERODACTYL_DIR/.env" ]]; then
        APP_URL=$(grep "^APP_URL=" "$PTERODACTYL_DIR/.env" | cut -d '=' -f2 | tr -d '"' | tr -d "'")
        if [[ ! -z "$APP_URL" ]]; then
            echo -e "${GREEN}✅ URL dari .env: $APP_URL${NC}"
            PANEL_URL="$APP_URL"
            return 0
        fi
    fi
    
    # 2. Cek dari konfigurasi nginx
    if [[ -f "/etc/nginx/sites-available/pterodactyl" ]]; then
        NGINX_URL=$(grep "server_name" /etc/nginx/sites-available/pterodactyl | head -1 | awk '{print $2}' | tr -d ';')
        if [[ ! -z "$NGINX_URL" && "$NGINX_URL" != "_" ]]; then
            echo -e "${GREEN}✅ URL dari Nginx: $NGINX_URL${NC}"
            PANEL_URL="https://$NGINX_URL"
            return 0
        fi
    fi
    
    # 3. Cek dari apache
    if [[ -f "/etc/apache2/sites-available/pterodactyl.conf" ]]; then
        APACHE_URL=$(grep "ServerName" /etc/apache2/sites-available/pterodactyl.conf | head -1 | awk '{print $2}')
        if [[ ! -z "$APACHE_URL" ]]; then
            echo -e "${GREEN}✅ URL dari Apache: $APACHE_URL${NC}"
            PANEL_URL="https://$APACHE_URL"
            return 0
        fi
    fi
    
    # 4. Cek dari IP VPS
    echo -e "${YELLOW}⚠️  Tidak menemukan konfigurasi URL, menggunakan IP VPS...${NC}"
    VPS_IP=$(curl -s ifconfig.me || curl -s ipinfo.io/ip || hostname -I | awk '{print $1}')
    
    if [[ ! -z "$VPS_IP" ]]; then
        echo -e "${GREEN}✅ IP VPS terdeteksi: $VPS_IP${NC}"
        PANEL_URL="https://$VPS_IP"
        return 0
    fi
    
    # 5. Manual input
    echo -e "${RED}❌ Gagal mendeteksi URL otomatis!${NC}"
    echo -n -e "${CYAN}Masukkan URL panel (contoh: https://panel.domain.com): ${NC}"
    read -r MANUAL_URL
    
    if [[ ! -z "$MANUAL_URL" ]]; then
        PANEL_URL="$MANUAL_URL"
        echo -e "${GREEN}✅ URL manual: $PANEL_URL${NC}"
        return 0
    fi
    
    echo -e "${RED}❌ URL tidak boleh kosong!${NC}"
    return 1
}

# ========================================
# FUNGSI CEK ROOT
# ========================================
check_root() {
    if [[ $EUID -ne 0 ]]; then
        echo -e "${RED}❌ Harus dijalankan sebagai root!${NC}"
        echo -e "${YELLOW}Gunakan: sudo bash $0${NC}"
        exit 1
    fi
}

# ========================================
# FUNGSI CEK PTERODACTYL
# ========================================
check_pterodactyl() {
    if [[ ! -d "$PTERODACTYL_DIR" ]]; then
        echo -e "${RED}❌ Pterodactyl tidak ditemukan di $PTERODACTYL_DIR${NC}"
        exit 1
    fi
    
    if [[ ! -f "$PTERODACTYL_DIR/public/index.php" ]]; then
        echo -e "${RED}❌ File index.php tidak ditemukan! Bukan direktori Pterodactyl?${NC}"
        exit 1
    fi
}

# ========================================
# FUNGSI BACKUP
# ========================================
backup_files() {
    echo -e "${BLUE}📦 Membuat backup...${NC}"
    mkdir -p "$BACKUP_DIR"
    
    # Backup semua file penting
    cp -r "$PTERODACTYL_DIR/public/index.php" "$BACKUP_DIR/" 2>/dev/null
    cp -r "$PTERODACTYL_DIR/public/.htaccess" "$BACKUP_DIR/" 2>/dev/null
    cp -r "$PTERODACTYL_DIR/resources/views" "$BACKUP_DIR/" 2>/dev/null
    cp -r "$PTERODACTYL_DIR/.env" "$BACKUP_DIR/" 2>/dev/null
    
    echo -e "${GREEN}✅ Backup tersimpan di: $BACKUP_DIR${NC}"
}

# ========================================
# FUNGSI RESTORE
# ========================================
restore_files() {
    echo -e "${BLUE}♻️  Mengembalikan file asli...${NC}"
    
    # Cari backup terakhir
    local latest_backup=$(ls -td /root/pterodactyl_backup_* 2>/dev/null | head -1)
    
    if [[ -z "$latest_backup" ]]; then
        echo -e "${RED}❌ Tidak ada backup ditemukan!${NC}"
        echo -e "${YELLOW}💡 Coba cek di: ls -la /root/pterodactyl_backup_*${NC}"
        return 1
    fi
    
    echo -e "${YELLOW}📂 Menggunakan backup: $latest_backup${NC}"
    
    # Restore files
    [[ -f "$latest_backup/index.php" ]] && cp "$latest_backup/index.php" "$PTERODACTYL_DIR/public/index.php"
    [[ -f "$latest_backup/.htaccess" ]] && cp "$latest_backup/.htaccess" "$PTERODACTYL_DIR/public/.htaccess"
    [[ -d "$latest_backup/views" ]] && rm -rf "$PTERODACTYL_DIR/resources/views" && cp -r "$latest_backup/views" "$PTERODACTYL_DIR/resources/"
    
    # Hapus file loading
    rm -f "$PTERODACTYL_DIR/public/loading.html"
    rm -f "$PTERODACTYL_DIR/public/loading.css"
    rm -f "$PTERODACTYL_DIR/public/loading.js"
    rm -f "$PTERODACTYL_DIR/public/loading.php"
    
    # Clear cache
    if [[ -d "$PTERODACTYL_DIR/bootstrap/cache" ]]; then
        rm -rf "$PTERODACTYL_DIR/bootstrap/cache/*"
    fi
    
    echo -e "${GREEN}✅ File asli berhasil dikembalikan!${NC}"
}

# ========================================
# FUNGSI INSTALL LOADING PAGE
# ========================================
install_loading() {
    clear
    echo -e "${CYAN}"
    echo "╔════════════════════════════════════════╗"
    echo "║   📥 MEMASANG LOADING PAGE            ║"
    echo "║        (Tanpa Proteksi Password)      ║"
    echo "╚════════════════════════════════════════╝"
    echo -e "${NC}"
    
    # Detect URL panel otomatis
    if ! detect_panel_url; then
        echo -e "${RED}❌ Gagal mendeteksi URL, install dibatalkan${NC}"
        return 1
    fi
    
    # Backup dulu
    backup_files
    
    echo -e "${BLUE}📝 Membuat file loading...${NC}"
    
    # ============================================
    # 1. BUAT INDEX.PHP (LOADING + REDIRECT)
    # ============================================
    cat > "$PTERODACTYL_DIR/public/index.php" << 'EOF'
<?php
session_start();

// Konfigurasi otomatis dari environment
$panel_url = 'PANEL_URL_PLACEHOLDER';

// Cek apakah sudah pernah loading (session)
if (isset($_SESSION['loading_done']) && $_SESSION['loading_done'] === true) {
    // Langsung redirect ke login panel
    header('Location: ' . $panel_url . '/auth/login');
    exit;
}

// Tampilkan loading page
?>
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>🔄 Verifying Connection...</title>
    
    <style>
        /* ============================================
           CSS - LANGSUNG DI DALAM HTML
           ============================================ */
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }
        
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif;
            background: linear-gradient(145deg, #0a0e1a 0%, #1a1f35 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            margin: 0;
            padding: 20px;
        }
        
        .container {
            max-width: 550px;
            width: 100%;
            text-align: center;
            padding: 50px 35px;
            background: rgba(255, 255, 255, 0.03);
            backdrop-filter: blur(20px);
            border-radius: 28px;
            border: 1px solid rgba(255, 255, 255, 0.06);
            box-shadow: 0 30px 80px rgba(0, 0, 0, 0.6);
            animation: fadeIn 0.6s ease-out;
        }
        
        @keyframes fadeIn {
            from { opacity: 0; transform: scale(0.95); }
            to { opacity: 1; transform: scale(1); }
        }
        
        .logo {
            margin-bottom: 35px;
        }
        
        .logo h1 {
            color: #fff;
            font-weight: 600;
            font-size: 22px;
            letter-spacing: 1px;
            background: linear-gradient(135deg, #4f8cf7, #a855f7);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
        }
        
        .logo .subtitle {
            color: rgba(255, 255, 255, 0.2);
            font-size: 13px;
            font-weight: 300;
            margin-top: 5px;
            -webkit-text-fill-color: rgba(255, 255, 255, 0.2);
        }
        
        .loading-wrapper {
            margin: 30px 0;
        }
        
        .loader {
            display: flex;
            justify-content: center;
            margin-bottom: 25px;
        }
        
        .loader-spinner {
            width: 60px;
            height: 60px;
            border: 4px solid rgba(255, 255, 255, 0.05);
            border-top: 4px solid #4f8cf7;
            border-right: 4px solid #6c5ce7;
            border-radius: 50%;
            animation: spin 1s cubic-bezier(0.68, -0.55, 0.265, 1.55) infinite;
            box-shadow: 0 0 30px rgba(79, 140, 247, 0.15);
        }
        
        .loader-spinner.stuck {
            border-top: 4px solid #f59e0b;
            border-right: 4px solid #ef4444;
            animation: spin 1.5s cubic-bezier(0.68, -0.55, 0.265, 1.55) infinite;
            box-shadow: 0 0 30px rgba(245, 158, 11, 0.3);
        }
        
        .loader-spinner.done {
            border-top: 4px solid #10b981;
            border-right: 4px solid #34d399;
            animation: spin 1s cubic-bezier(0.68, -0.55, 0.265, 1.55) infinite;
            box-shadow: 0 0 30px rgba(16, 185, 129, 0.3);
        }
        
        @keyframes spin {
            0% { transform: rotate(0deg); }
            100% { transform: rotate(360deg); }
        }
        
        .loading-text {
            color: rgba(255, 255, 255, 0.7);
            font-size: 15px;
            font-weight: 400;
            letter-spacing: 0.3px;
        }
        
        #statusText {
            display: block;
            margin-bottom: 18px;
            font-size: 16px;
            color: #fff;
            font-weight: 500;
            min-height: 30px;
            transition: all 0.3s ease;
        }
        
        #statusText.stuck {
            color: #f59e0b;
            animation: pulse 1s ease-in-out infinite;
        }
        
        #statusText.done {
            color: #10b981;
        }
        
        @keyframes pulse {
            0%, 100% { opacity: 1; }
            50% { opacity: 0.5; }
        }
        
        .progress-bar {
            width: 100%;
            height: 6px;
            background: rgba(255, 255, 255, 0.05);
            border-radius: 10px;
            overflow: hidden;
            position: relative;
        }
        
        .progress-fill {
            height: 100%;
            width: 0%;
            background: linear-gradient(90deg, #4f8cf7, #6c5ce7, #a855f7);
            border-radius: 10px;
            transition: width 0.5s ease;
            box-shadow: 0 0 20px rgba(79, 140, 247, 0.3);
        }
        
        .progress-fill.stuck {
            background: linear-gradient(90deg, #f59e0b, #ef4444, #f59e0b);
            box-shadow: 0 0 30px rgba(245, 158, 11, 0.4);
            animation: shimmer 1s ease-in-out infinite;
        }
        
        .progress-fill.done {
            background: linear-gradient(90deg, #10b981, #34d399, #10b981);
            box-shadow: 0 0 30px rgba(16, 185, 129, 0.4);
        }
        
        @keyframes shimmer {
            0% { opacity: 1; }
            50% { opacity: 0.7; }
            100% { opacity: 1; }
        }
        
        .percentage {
            display: block;
            margin-top: 12px;
            font-size: 13px;
            color: rgba(255, 255, 255, 0.4);
            font-weight: 300;
            font-variant-numeric: tabular-nums;
        }
        
        .percentage.stuck {
            color: #f59e0b;
        }
        
        .percentage.done {
            color: #10b981;
        }
        
        .stuck-indicator {
            margin-top: 15px;
            display: none;
            color: rgba(255, 255, 255, 0.15);
            font-size: 12px;
            font-weight: 300;
            letter-spacing: 0.5px;
        }
        
        .stuck-indicator.active {
            display: block;
            animation: pulse 1.5s ease-in-out infinite;
        }
        
        .stuck-indicator .dot {
            display: inline-block;
            animation: dotBounce 1.2s ease-in-out infinite;
        }
        
        .stuck-indicator .dot:nth-child(2) {
            animation-delay: 0.2s;
        }
        
        .stuck-indicator .dot:nth-child(3) {
            animation-delay: 0.4s;
        }
        
        @keyframes dotBounce {
            0%, 80%, 100% { transform: scale(0.8); opacity: 0.3; }
            40% { transform: scale(1.2); opacity: 1; }
        }
        
        .security-badge {
            margin-top: 30px;
            padding: 14px 20px;
            background: rgba(255, 255, 255, 0.03);
            border-radius: 14px;
            border: 1px solid rgba(255, 255, 255, 0.04);
            display: flex;
            justify-content: center;
            gap: 12px;
            color: rgba(255, 255, 255, 0.3);
            font-size: 12px;
            font-weight: 400;
            flex-wrap: wrap;
        }
        
        .security-badge span {
            color: rgba(255, 255, 255, 0.3);
        }
        
        .security-badge .icon {
            font-size: 14px;
        }
        
        .footer {
            margin-top: 30px;
            color: rgba(255, 255, 255, 0.15);
            font-size: 11px;
            font-weight: 300;
            letter-spacing: 0.3px;
        }
        
        @media (max-width: 480px) {
            .container {
                padding: 30px 20px;
            }
            .loader-spinner {
                width: 45px;
                height: 45px;
            }
            .logo h1 {
                font-size: 18px;
            }
            #statusText {
                font-size: 14px;
            }
        }
    </style>
</head>
<body>
    <div class="container">
        
        <div class="logo">
            <h1>🚀 Panel Hosting</h1>
            <div class="subtitle">Secure Connection</div>
        </div>
        
        <div class="loading-wrapper">
            <div class="loader">
                <div class="loader-spinner" id="spinner"></div>
            </div>
            <div class="loading-text">
                <span id="statusText">🔍 Memeriksa koneksi...</span>
                <div class="progress-bar">
                    <div class="progress-fill" id="progressFill"></div>
                </div>
                <span class="percentage" id="percentageText">0%</span>
            </div>
        </div>
        
        <div class="stuck-indicator" id="stuckIndicator">
            <span>⏳ Verifikasi keamanan tambahan</span>
            <span class="dot">.</span>
            <span class="dot">.</span>
            <span class="dot">.</span>
        </div>
        
        <div class="security-badge">
            <span class="icon">🔒</span>
            <span>Koneksi Aman</span>
            <span>•</span>
            <span id="locationText">Mengamankan akses...</span>
        </div>
        
        <div class="footer">
            <span>Melindungi panel dari akses tidak sah</span>
        </div>
    </div>
    
    <script>
        (function() {
            const statusText = document.getElementById('statusText');
            const progressFill = document.getElementById('progressFill');
            const percentageText = document.getElementById('percentageText');
            const locationText = document.getElementById('locationText');
            const spinner = document.getElementById('spinner');
            const stuckIndicator = document.getElementById('stuckIndicator');
            
            const statusMessages = [
                '🔍 Memeriksa koneksi...',
                '🔄 Mengenkripsi saluran...',
                '🛡️ Memverifikasi keamanan...'
            ];
            
            const stuckMessages = [
                '⏳ Verifikasi keamanan tambahan...',
                '🔐 Memeriksa sertifikat SSL...',
                '🛡️ Scanning untuk ancaman...',
                '✅ Keamanan terverifikasi!'
            ];
            
            let progress = 0;
            let isStuck = false;
            let stuckCounter = 0;
            let intervalTime = 40;
            
            fetch('https://ipapi.co/json/')
                .then(res => res.json())
                .then(data => {
                    if (data.city && data.country_code) {
                        locationText.textContent = data.city + ', ' + data.country_code;
                    }
                })
                .catch(() => {
                    locationText.textContent = 'Koneksi Terenkripsi';
                });
            
            function updateLoading() {
                if (progress >= 50 && !isStuck) {
                    isStuck = true;
                    stuckCounter = 0;
                    
                    statusText.textContent = stuckMessages[0];
                    statusText.className = 'stuck';
                    spinner.className = 'loader-spinner stuck';
                    progressFill.className = 'progress-fill stuck';
                    percentageText.className = 'percentage stuck';
                    stuckIndicator.classList.add('active');
                    
                    runStuckPhase();
                    return;
                }
                
                if (progress < 50) {
                    progress += Math.random() * 8 + 3;
                    if (progress > 50) progress = 50;
                    
                    progressFill.style.width = progress + '%';
                    percentageText.textContent = Math.round(progress) + '%';
                    
                    const msgIndex = Math.min(Math.floor(progress / 17), statusMessages.length - 1);
                    statusText.textContent = statusMessages[msgIndex];
                    
                    setTimeout(updateLoading, intervalTime + Math.random() * 20);
                }
            }
            
            function runStuckPhase() {
                const stuckInterval = setInterval(() => {
                    stuckCounter++;
                    const msgIndex = Math.min(stuckCounter, stuckMessages.length - 1);
                    statusText.textContent = stuckMessages[msgIndex];
                    
                    if (stuckCounter <= stuckMessages.length) {
                        const newProgress = 50 + (stuckCounter * 8);
                        if (newProgress <= 90) {
                            progressFill.style.width = newProgress + '%';
                            percentageText.textContent = Math.round(newProgress) + '%';
                        }
                    }
                    
                    if (stuckCounter >= stuckMessages.length + 2) {
                        clearInterval(stuckInterval);
                        
                        statusText.textContent = '✅ Koneksi aman terverifikasi!';
                        statusText.className = 'done';
                        spinner.className = 'loader-spinner done';
                        progressFill.className = 'progress-fill done';
                        percentageText.className = 'percentage done';
                        stuckIndicator.classList.remove('active');
                        
                        progressFill.style.width = '100%';
                        percentageText.textContent = '100%';
                        
                        // Set session dan redirect
                        setTimeout(function() {
                            fetch(window.location.href, {
                                method: 'POST',
                                headers: {
                                    'Content-Type': 'application/x-www-form-urlencoded',
                                },
                                body: 'loading_done=true'
                            });
                            window.location.href = '<?php echo $panel_url; ?>/auth/login';
                        }, 1000);
                    }
                }, 1200);
            }
            
            setTimeout(updateLoading, 500);
        })();
    </script>
</body>
</html>
EOF

    # Ganti placeholder dengan URL
    sed -i "s|PANEL_URL_PLACEHOLDER|$PANEL_URL|g" "$PTERODACTYL_DIR/public/index.php"
    
    # ============================================
    # 2. BUAT .HTACCESS UNTUK ROUTING
    # ============================================
    cat > "$PTERODACTYL_DIR/public/.htaccess" << 'EOF'
<IfModule mod_rewrite.c>
    RewriteEngine On
    
    # Redirect semua request ke index.php (loading page)
    RewriteCond %{REQUEST_FILENAME} !-f
    RewriteCond %{REQUEST_FILENAME} !-d
    RewriteRule ^(.*)$ index.php [L]
    
    # Kecualikan file static
    <FilesMatch "\.(css|js|jpg|jpeg|png|gif|ico|svg|woff|woff2|ttf|eot)$">
        Order allow,deny
        Allow from all
    </FilesMatch>
</IfModule>

# Security Headers
<IfModule mod_headers.c>
    Header set X-Frame-Options "DENY"
    Header set X-Content-Type-Options "nosniff"
    Header set Referrer-Policy "strict-origin-when-cross-origin"
</IfModule>
EOF

    # ============================================
    # 3. SET PERMISSION
    # ============================================
    chown -R www-data:www-data "$PTERODACTYL_DIR/public/"
    chmod 755 "$PTERODACTYL_DIR/public/"
    chmod 644 "$PTERODACTYL_DIR/public/index.php"
    chmod 644 "$PTERODACTYL_DIR/public/.htaccess"
    
    # Clear cache
    if [[ -d "$PTERODACTYL_DIR/bootstrap/cache" ]]; then
        rm -rf "$PTERODACTYL_DIR/bootstrap/cache/*"
        echo -e "${GREEN}✅ Cache cleared${NC}"
    fi
    
    # ============================================
    # 4. RESTART WEB SERVER
    # ============================================
    echo -e "${BLUE}🔄 Restart web server...${NC}"
    systemctl restart nginx 2>/dev/null || systemctl restart apache2 2>/dev/null || service nginx restart 2>/dev/null || service apache2 restart 2>/dev/null
    
    echo -e "${GREEN}"
    echo "╔════════════════════════════════════════╗"
    echo "║   ✅ LOADING PAGE BERHASIL DIPASANG  ║"
    echo "╚════════════════════════════════════════╝"
    echo -e "${NC}"
    echo -e "${YELLOW}📋 Informasi:${NC}"
    echo -e "  • Panel URL: ${GREEN}$PANEL_URL${NC}"
    echo -e "  • Backup: ${BLUE}$BACKUP_DIR${NC}"
    echo -e ""
    echo -e "${CYAN}💡 Cara akses panel:${NC}"
    echo -e "  1. Buka ${GREEN}$PANEL_URL${NC}"
    echo -e "  2. Tunggu loading selesai (5-8 detik)"
    echo -e "  3. Otomatis redirect ke login panel"
    echo -e ""
    echo -e "${GREEN}🔓 Tanpa proteksi - semua orang bisa akses loading page${NC}"
    echo -e "${YELLOW}🔐 Tapi tetap harus login ke panel Pterodactyl${NC}"
}

# ========================================
# FUNGSI UNINSTALL LOADING
# ========================================
uninstall_loading() {
    clear
    echo -e "${RED}"
    echo "╔════════════════════════════════════════╗"
    echo "║   🗑️  UNINSTALL LOADING PAGE          ║"
    echo "╚════════════════════════════════════════╝"
    echo -e "${NC}"
    
    echo -e "${YELLOW}⚠️  Ini akan menghapus loading page dan mengembalikan file asli${NC}"
    echo -e "${RED}💀 Backup akan tetap disimpan di /root/pterodactyl_backup_*${NC}"
    echo -n -e "${RED}Yakin? (y/n): ${NC}"
    read confirm
    
    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
        echo -e "${GREEN}✅ Dibatalikan${NC}"
        return
    fi
    
    restore_files
    
    echo -e "${BLUE}🔄 Restart web server...${NC}"
    systemctl restart nginx 2>/dev/null || systemctl restart apache2 2>/dev/null || service nginx restart 2>/dev/null || service apache2 restart 2>/dev/null
    
    echo -e "${GREEN}"
    echo "╔════════════════════════════════════════╗"
    echo "║   ✅ UNINSTALL BERHASIL               ║"
    echo "╚════════════════════════════════════════╝"
    echo -e "${NC}"
    echo -e "${GREEN}✅ File asli berhasil dikembalikan!${NC}"
    echo -e "${YELLOW}📂 Panel kembali normal${NC}"
}

# ========================================
# MENU UTAMA
# ========================================
main_menu() {
    clear
    echo -e "${CYAN}"
    echo "╔════════════════════════════════════════╗"
    echo "║   🛡️ PTERODACTYL LOADING PAGE MANAGER ║"
    echo "║        Tanpa Proteksi Password        ║"
    echo "╚════════════════════════════════════════╝"
    echo -e "${NC}"
    echo -e "${YELLOW}📌 Pilih menu:${NC}"
    echo -e ""
    echo -e "  ${GREEN}1)${NC} Pasang Loading Page"
    echo -e "  ${RED}2)${NC} Uninstall (Kembalikan ke Semula)"
    echo -e "  ${BLUE}3)${NC} Lihat Informasi Panel"
    echo -e "  ${MAGENTA}4)${NC} Keluar"
    echo -e ""
    echo -n -e "${CYAN}Pilih [1-4]: ${NC}"
    read menu_choice
    
    case $menu_choice in
        1)
            install_loading
            ;;
        2)
            uninstall_loading
            ;;
        3)
            clear
            echo -e "${CYAN}📋 INFORMASI PANEL${NC}"
            echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
            detect_panel_url
            echo -e ""
            echo -e "${BLUE}📂 Direktori: $PTERODACTYL_DIR${NC}"
            echo -e ""
            read -p "Tekan Enter untuk kembali..."
            main_menu
            ;;
        4)
            echo -e "${GREEN}👋 Sampai jumpa!${NC}"
            exit 0
            ;;
        *)
            echo -e "${RED}❌ Pilihan tidak valid!${NC}"
            sleep 1
            main_menu
            ;;
    esac
}

# ========================================
# START
# ========================================
check_root
check_pterodactyl
main_menu

echo -e ""
echo -n -e "${CYAN}Kembali ke menu? (y/n): ${NC}"
read back
if [[ "$back" == "y" || "$back" == "Y" ]]; then
    main_menu
else
    echo -e "${GREEN}👋 Selesai!${NC}"
    exit 0
fi
