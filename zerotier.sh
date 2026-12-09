#!/usr/bin/env bash
#
# ╔══════════════════════════════════════════════════════════════╗
# ║     ZEROTIER + ZTNet Auto Installer & Manager (Docker)       ║
# ║              Multi-distro | Powered by restugbk              ║
# ╚══════════════════════════════════════════════════════════════╝
#
# Pasang ZeroTier controller + panel ZTNet + PostgreSQL di Docker,
# otomatis + menu interaktif. Gak perlu lolcat, gak perlu hapalin sintaks.
#
# Jalankan:  sudo bash zerotier.sh
# One-liner:
#   bash <(curl -fsSL https://raw.githubusercontent.com/restugbk/zerotier-on-docker/main/zerotier.sh)
#
# github: https://github.com/restugbk/zerotier-on-docker

# ───────────────────────────────────────────────────────────────
if [ -t 1 ]; then
    C_RESET='\033[0m'; C_BOLD='\033[1m'
    C_RED='\033[0;31m'; C_GREEN='\033[0;32m'; C_YELLOW='\033[0;33m'
    C_BLUE='\033[0;34m'; C_CYAN='\033[0;36m'; C_GRAY='\033[0;90m'
    C_MAGENTA='\033[0;35m'; C_BCYAN='\033[1;36m'; C_BBLUE='\033[1;34m'
    C_BGREEN='\033[1;32m'; C_BYELLOW='\033[1;33m'; C_BMAGENTA='\033[1;35m'
else
    C_RESET=''; C_BOLD=''; C_RED=''; C_GREEN=''; C_YELLOW=''
    C_BLUE=''; C_CYAN=''; C_GRAY=''; C_MAGENTA=''; C_BCYAN=''
    C_BBLUE=''; C_BGREEN=''; C_BYELLOW=''; C_BMAGENTA=''
fi

info()  { echo -e "${C_CYAN}  ›${C_RESET} $1"; }
ok()    { echo -e "${C_GREEN}  ✓${C_RESET} $1"; }
warn()  { echo -e "${C_YELLOW}  ⚠${C_RESET} $1"; }
err()   { echo -e "${C_RED}  ✗${C_RESET} $1"; }
title() { echo -e "\n${C_BOLD}${C_BBLUE}▌ $1${C_RESET}\n"; }

OS_NAME=""; PKG=""; REPO_BASE=""; INIT=""
COMPOSE=""                      # "docker compose" atau "docker-compose"
ZEROTIER_DIR="/opt/zerotier"
COMPOSE_FILE="${ZEROTIER_DIR}/docker-compose.yml"
ZT_VERSION="1.14.0"
PG_VERSION="15.2-alpine"

require_root() {
    if [ "$(id -u)" -ne 0 ]; then
        err "Script harus dijalankan sebagai root / sudo."
        echo -e "     Pakai: ${C_BOLD}sudo bash $0${C_RESET}"
        exit 1
    fi
}

detect_os() {
    if [ -r /etc/os-release ]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        OS_NAME="${PRETTY_NAME:-$NAME}"
        local id="${ID,,}" like="${ID_LIKE,,}"
        case "$id" in
            ubuntu) REPO_BASE="ubuntu" ;;
            debian|raspbian) REPO_BASE="debian" ;;
            fedora) REPO_BASE="fedora" ;;
            centos) REPO_BASE="centos" ;;
            rhel) REPO_BASE="rhel" ;;
            rocky|almalinux|ol|oracle) REPO_BASE="centos" ;;
            *)
                if   echo "$like" | grep -qw ubuntu; then REPO_BASE="ubuntu"
                elif echo "$like" | grep -qw debian; then REPO_BASE="debian"
                elif echo "$like" | grep -qw fedora; then REPO_BASE="fedora"
                elif echo "$like" | grep -qwE 'rhel|centos'; then REPO_BASE="centos"; fi ;;
        esac
    else
        OS_NAME="$(uname -s)"
    fi
    if   command -v apt-get >/dev/null 2>&1; then PKG="apt"
    elif command -v dnf     >/dev/null 2>&1; then PKG="dnf"
    elif command -v yum     >/dev/null 2>&1; then PKG="yum"
    elif command -v zypper  >/dev/null 2>&1; then PKG="zypper"
    elif command -v pacman  >/dev/null 2>&1; then PKG="pacman"
    elif command -v apk     >/dev/null 2>&1; then PKG="apk"
    else PKG="unknown"; fi
    if   command -v systemctl >/dev/null 2>&1; then INIT="systemd"
    elif command -v rc-update >/dev/null 2>&1; then INIT="openrc"
    else INIT="unknown"; fi
}

pause() { echo ""; read -rp "$(echo -e "${C_GRAY}  Tekan ENTER buat balik ke menu...${C_RESET}")" _; }
confirm() { read -rp "$(echo -e "${C_YELLOW}  ? ${1:-Lanjut?} (y/n): ${C_RESET}")" a; [[ "$a" =~ ^[yY]([eE][sS])?$ ]]; }
host_ip() { hostname -I 2>/dev/null | awk '{print $1}'; }
docker_ok() { command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; }

# Deteksi perintah compose yang tersedia
detect_compose() {
    if docker compose version >/dev/null 2>&1; then COMPOSE="docker compose"; return 0
    elif command -v docker-compose >/dev/null 2>&1; then COMPOSE="docker-compose"; return 0
    else COMPOSE=""; return 1; fi
}

gen_secret() {
    if command -v openssl >/dev/null 2>&1; then openssl rand -hex 32
    else tr -dc 'A-Za-z0-9' </dev/urandom 2>/dev/null | head -c 48; fi
}

enable_start_docker() {
    if [ "$INIT" = "systemd" ]; then
        systemctl enable docker >/dev/null 2>&1; systemctl start docker 2>/dev/null
    elif [ "$INIT" = "openrc" ]; then
        rc-update add docker default >/dev/null 2>&1; rc-service docker start >/dev/null 2>&1
    fi
}

install_docker() {
    info "Docker belum ada, install dulu (pkg: ${PKG})..."
    case "$PKG" in
        apt)
            [ -z "$REPO_BASE" ] && REPO_BASE="debian"
            apt-get update -y >/dev/null 2>&1
            apt-get install -y ca-certificates curl gnupg >/dev/null 2>&1
            install -m 0755 -d /etc/apt/keyrings
            curl -fsSL "https://download.docker.com/linux/${REPO_BASE}/gpg" -o /etc/apt/keyrings/docker.asc || return 1
            chmod a+r /etc/apt/keyrings/docker.asc
            local arch codename; arch="$(dpkg --print-architecture)"
            codename="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")"
            echo "deb [arch=${arch} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/${REPO_BASE} ${codename} stable" \
                > /etc/apt/sources.list.d/docker.list
            apt-get update -y >/dev/null 2>&1
            apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin || return 1 ;;
        dnf|yum)
            [ -z "$REPO_BASE" ] && REPO_BASE="centos"
            curl -fsSL "https://download.docker.com/linux/${REPO_BASE}/docker-ce.repo" -o /etc/yum.repos.d/docker-ce.repo || return 1
            $PKG -y install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin || return 1 ;;
        zypper) zypper --non-interactive install docker docker-compose || return 1 ;;
        pacman) pacman -Sy --noconfirm docker docker-compose || return 1 ;;
        apk)    apk add --no-cache docker docker-cli-compose || return 1 ;;
        *)
            warn "Distro gak dikenal, pakai get.docker.com..."
            curl -fsSL https://get.docker.com | sh || return 1 ;;
    esac
    enable_start_docker
}

# Pastiin docker + compose siap
ensure_stack_deps() {
    if ! docker_ok; then
        install_docker || { err "Gagal install Docker."; return 1; }
    fi
    if ! docker_ok; then err "Docker masih gak jalan."; return 1; fi
    if ! detect_compose; then
        info "Compose plugin belum ada, coba install..."
        case "$PKG" in
            apt)     apt-get install -y docker-compose-plugin >/dev/null 2>&1 ;;
            dnf|yum) $PKG -y install docker-compose-plugin >/dev/null 2>&1 ;;
            zypper)  zypper --non-interactive install docker-compose >/dev/null 2>&1 ;;
            pacman)  pacman -Sy --noconfirm docker-compose >/dev/null 2>&1 ;;
            apk)     apk add --no-cache docker-cli-compose >/dev/null 2>&1 ;;
        esac
        detect_compose
    fi
    if [ -z "$COMPOSE" ]; then
        err "Docker Compose gak ketemu & gak bisa diinstall otomatis."
        return 1
    fi
    ok "Docker + compose siap (${COMPOSE})."
}

write_compose() {
    local domain="$1" secret="$2"
    mkdir -p "$ZEROTIER_DIR"
    cat > "$COMPOSE_FILE" <<EOF
services:
  postgres:
    image: postgres:${PG_VERSION}
    container_name: postgres
    restart: unless-stopped
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: postgres
      POSTGRES_DB: ztnet
    volumes:
      - postgres-data:/var/lib/postgresql/data
    networks:
      - app-network

  zerotier:
    image: zyclonite/zerotier:${ZT_VERSION}
    hostname: zerotier
    container_name: zerotier
    restart: unless-stopped
    volumes:
      - zerotier:/var/lib/zerotier-one
    cap_add:
      - NET_ADMIN
      - SYS_ADMIN
    devices:
      - /dev/net/tun:/dev/net/tun
    networks:
      - app-network
    ports:
      - "9993:9993/udp"
    environment:
      - ZT_OVERRIDE_LOCAL_CONF=true
      - ZT_ALLOW_MANAGEMENT_FROM=172.31.255.0/29

  ztnet:
    image: sinamics/ztnet:latest
    container_name: ztnet
    working_dir: /app
    volumes:
      - zerotier:/var/lib/zerotier-one
    restart: unless-stopped
    ports:
      - 3000:3000
    environment:
      POSTGRES_HOST: postgres
      POSTGRES_PORT: 5432
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: postgres
      POSTGRES_DB: ztnet
      NEXTAUTH_URL: "http://${domain}:3000"
      NEXTAUTH_SECRET: "${secret}"
      NEXTAUTH_URL_INTERNAL: "http://ztnet:3000"
    networks:
      - app-network
    links:
      - postgres
    depends_on:
      - postgres
      - zerotier

volumes:
  zerotier:
  postgres-data:

networks:
  app-network:
    driver: bridge
    ipam:
      driver: default
      config:
        - subnet: 172.31.255.0/29
EOF
}

do_install() {
    title "INSTALL ZEROTIER + ZTNET"
    ensure_stack_deps || { pause; return; }

    local ip def_domain domain secret
    ip="$(host_ip)"; def_domain="${ip:-localhost}"
    echo ""
    echo -e "  ${C_GRAY}Domain/IP ini dipakai buat URL login panel (NEXTAUTH_URL).${C_RESET}"
    read -rp "$(echo -e "  ${C_CYAN}Domain / IP (enter = ${def_domain}): ${C_RESET}")" domain
    [ -z "$domain" ] && domain="$def_domain"

    secret="$(gen_secret)"
    info "Generate NEXTAUTH_SECRET acak..."
    info "Tulis compose ke ${COMPOSE_FILE}..."
    write_compose "$domain" "$secret"

    info "Pull image & jalanin stack (bisa agak lama)..."
    if ! $COMPOSE -f "$COMPOSE_FILE" up -d; then
        err "Gagal menjalankan stack. Cek 'docker compose -f ${COMPOSE_FILE} logs'."
        pause; return
    fi

    echo ""
    ok "ZTNet JALAN!"
    echo ""
    echo -e "   ${C_BOLD}Akses panel:${C_RESET} ${C_BGREEN}http://${domain}:3000${C_RESET}"
    echo -e "   ${C_GRAY}Buka di browser, daftar akun pertama = admin.${C_RESET}"
    echo -e "   ${C_GRAY}ZeroTier UDP port: 9993. Stack dir: ${ZEROTIER_DIR}${C_RESET}"
    pause
}

need_stack() {
    if [ ! -f "$COMPOSE_FILE" ]; then
        err "Stack belum diinstall (file ${COMPOSE_FILE} gak ada). Pilih menu [1] dulu."
        return 1
    fi
    detect_compose || { err "Docker compose gak ketemu."; return 1; }
    return 0
}

do_status() {
    title "STATUS CONTAINER"
    need_stack || { pause; return; }
    $COMPOSE -f "$COMPOSE_FILE" ps
    pause
}

do_start()   { title "START STACK";   need_stack && { $COMPOSE -f "$COMPOSE_FILE" up -d && ok "Stack jalan."; }; pause; }
do_stop()    { title "STOP STACK";    need_stack && { $COMPOSE -f "$COMPOSE_FILE" stop && ok "Stack berhenti."; }; pause; }
do_restart() { title "RESTART STACK"; need_stack && { $COMPOSE -f "$COMPOSE_FILE" restart && ok "Stack di-restart."; }; pause; }

do_logs() {
    title "LOGS"
    need_stack || { pause; return; }
    echo -e "   ${C_BGREEN}[1]${C_RESET} ztnet   ${C_BGREEN}[2]${C_RESET} zerotier   ${C_BGREEN}[3]${C_RESET} postgres   ${C_BGREEN}[4]${C_RESET} semua"
    read -rp "$(echo -e "  ${C_CYAN}Pilih: ${C_RESET}")" s
    local svc=""
    case "$s" in 1) svc="ztnet" ;; 2) svc="zerotier" ;; 3) svc="postgres" ;; 4) svc="" ;; *) warn "Batal."; pause; return ;; esac
    echo ""
    $COMPOSE -f "$COMPOSE_FILE" logs --tail 60 $svc 2>&1
    pause
}

do_info() {
    title "INFO AKSES"
    if [ ! -f "$COMPOSE_FILE" ]; then err "Belum diinstall."; pause; return; fi
    local ip domain; ip="$(host_ip)"
    domain="$(grep -oP 'NEXTAUTH_URL:\s*"http://\K[^:]+' "$COMPOSE_FILE" 2>/dev/null | head -n1)"
    [ -z "$domain" ] && domain="${ip:-<IP-VPS>}"
    echo -e "   ${C_BOLD}Panel ZTNet${C_RESET} : ${C_BGREEN}http://${domain}:3000${C_RESET}"
    echo -e "   ${C_BOLD}ZeroTier${C_RESET}    : ${C_BOLD}UDP ${ip:-<IP-VPS>}:9993${C_RESET}"
    echo -e "   ${C_BOLD}Stack dir${C_RESET}   : ${ZEROTIER_DIR}"
    echo -e "   ${C_GRAY}Akun pertama yang daftar di panel otomatis jadi admin.${C_RESET}"
    pause
}

do_uninstall() {
    title "UNINSTALL ZTNET"
    if [ ! -f "$COMPOSE_FILE" ]; then err "Stack belum ada."; pause; return; fi
    detect_compose || { err "Compose gak ketemu."; pause; return; }
    confirm "Hapus container ZTNet/ZeroTier/Postgres?" || { info "Dibatalkan."; pause; return; }
    local vol_flag=""
    if confirm "Hapus DATA juga (volume postgres & zerotier identity)? GAK bisa di-undo"; then
        vol_flag="-v"
    fi
    $COMPOSE -f "$COMPOSE_FILE" down $vol_flag
    ok "Stack dihapus."
    if [ -n "$vol_flag" ]; then
        if confirm "Hapus folder ${ZEROTIER_DIR} juga?"; then rm -rf "$ZEROTIER_DIR" && ok "Folder dihapus."; fi
    fi
    pause
}

do_check() {
    title "CEK DEPENDENSI"
    echo -e "   OS : ${C_BOLD}${OS_NAME}${C_RESET} (${PKG})"
    if docker_ok; then ok "Docker daemon jalan"; else err "Docker gak jalan / belum install"; fi
    if detect_compose; then ok "Compose: ${COMPOSE}"; else err "Docker compose gak ada"; fi
    [ -f "$COMPOSE_FILE" ] && ok "Stack file ada (${COMPOSE_FILE})" || warn "Stack belum diinstall"
    pause
}

print_header() {
    clear 2>/dev/null
    echo ""
    echo -e "${C_BCYAN}   ███████╗███████╗██████╗  ██████╗ ${C_RESET}"
    echo -e "${C_BCYAN}   ╚══███╔╝██╔════╝██╔══██╗██╔═══██╗${C_RESET}"
    echo -e "${C_BBLUE}     ███╔╝ █████╗  ██████╔╝██║   ██║${C_RESET}"
    echo -e "${C_BBLUE}    ███╔╝  ██╔══╝  ██╔══██╗██║   ██║${C_RESET}"
    echo -e "${C_BBLUE}   ███████╗███████╗██║  ██║╚██████╔╝${C_RESET}"
    echo -e "${C_BBLUE}   ╚══════╝╚══════╝╚═╝  ╚═╝ ╚═════╝ ${C_RESET}"
    echo -e "${C_BMAGENTA}   ████████╗██╗███████╗██████╗ ${C_RESET}"
    echo -e "${C_BMAGENTA}   ╚══██╔══╝██║██╔════╝██╔══██╗${C_RESET}"
    echo -e "${C_BMAGENTA}      ██║   ██║█████╗  ██████╔╝${C_RESET}"
    echo -e "${C_MAGENTA}      ██║   ██║██╔══╝  ██╔══██╗${C_RESET}"
    echo -e "${C_MAGENTA}      ██║   ██║███████╗██║  ██║${C_RESET}"
    echo -e "${C_MAGENTA}      ╚═╝   ╚═╝╚══════╝╚═╝  ╚═╝${C_RESET}"
    echo ""
    echo -e "   ${C_BOLD}${C_BGREEN}ZEROTIER AUTO INSTALLER${C_RESET} ${C_GRAY}|${C_RESET} ${C_BYELLOW}POWERED BY${C_RESET} ${C_BOLD}${C_BMAGENTA}RESTUGBK${C_RESET}"
    echo -e "   ${C_YELLOW}Github :${C_RESET} ${C_BBLUE}https://github.com/restugbk${C_RESET}"
    echo -e "   ${C_CYAN}════════════════════════════════════════════${C_RESET}"
    echo ""
    local dstat
    if docker_ok; then dstat="${C_BGREEN}● Docker Terinstall${C_RESET}"; else dstat="${C_RED}○ Docker Belum Terinstall${C_RESET}"; fi
    local sstat
    [ -f "$COMPOSE_FILE" ] && sstat="${C_BGREEN}● Sudah Terinstall${C_RESET}" || sstat="${C_RED}○ Belum Terinstall${C_RESET}"
    echo -e "   ${C_YELLOW}OS    ${C_RESET} ${C_GRAY}:${C_RESET} ${C_BOLD}${OS_NAME}${C_RESET}"
    echo -e "   ${C_YELLOW}Docker${C_RESET} ${C_GRAY}:${C_RESET} ${dstat}"
    echo -e "   ${C_YELLOW}Stack ${C_RESET} ${C_GRAY}:${C_RESET} ${sstat}"
    echo ""
}

print_menu() {
    echo -e "   ${C_CYAN}── SETUP ────────────────────────────────────${C_RESET}"
    echo -e "   ${C_BGREEN}[1]${C_RESET} Install ZeroTier + ZTNet"
    echo -e "   ${C_RED}[2]${C_RESET} Uninstall"
    echo -e "   ${C_CYAN}── MANAGE ───────────────────────────────────${C_RESET}"
    echo -e "   ${C_BCYAN}[3]${C_RESET} Status container"
    echo -e "   ${C_BCYAN}[4]${C_RESET} Start stack"
    echo -e "   ${C_BCYAN}[5]${C_RESET} Stop stack"
    echo -e "   ${C_BCYAN}[6]${C_RESET} Restart stack"
    echo -e "   ${C_BCYAN}[7]${C_RESET} Lihat logs"
    echo -e "   ${C_BCYAN}[8]${C_RESET} Info akses (URL panel)"
    echo -e "   ${C_CYAN}── LAIN ─────────────────────────────────────${C_RESET}"
    echo -e "   ${C_BMAGENTA}[9]${C_RESET} Cek dependensi & Docker"
    echo -e "   ${C_CYAN}─────────────────────────────────────────────${C_RESET}"
    echo -e "   ${C_BYELLOW}[0]${C_RESET} Keluar"
    echo ""
}

main() {
    require_root
    detect_os
    while true; do
        print_header
        print_menu
        read -rp "$(echo -e "  ${C_CYAN}Pilih menu [0-9]: ${C_RESET}")" choice
        case "$choice" in
            1) do_install ;;
            2) do_uninstall ;;
            3) do_status ;;
            4) do_start ;;
            5) do_stop ;;
            6) do_restart ;;
            7) do_logs ;;
            8) do_info ;;
            9) do_check ;;
            0) echo -e "\n  ${C_GREEN}Sampai jumpa, bro!${C_RESET}\n"; exit 0 ;;
            *) err "Pilihan gak valid: '$choice'"; sleep 1 ;;
        esac
    done
}

main "$@"
