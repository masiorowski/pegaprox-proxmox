#!/usr/bin/env bash

# ====== KOLORY ======
YW='\033[33m'
GN='\033[1;92m'
RD='\033[01;31m'
BL='\033[36m'
CL='\033[m'

function msg_info() { echo -e "${BL}ℹ️ $1${CL}"; }
function msg_ok() { echo -e "${GN}✅ $1${CL}"; }
function msg_error() { echo -e "${RD}❌ $1${CL}"; }

clear
echo -e "${GN}
╔════════════════════════════════════╗
║        PegaProx Installer         ║
║      Proxmox LXC Edition 🚀       ║
╚════════════════════════════════════╝
${CL}"

# ====== SPRAWDZENIE ROOT ======
if [[ $EUID -ne 0 ]]; then
  msg_error "Uruchom jako root!"
  exit 1
fi

# ====== USTAWIENIA (INTERAKTYWNE) ======
read -p "Podaj ID kontenera [domyślnie: 120]: " CTID
CTID=${CTID:-120}

read -p "RAM w MB [domyślnie: 2048]: " RAM
RAM=${RAM:-2048}

read -p "CPU cores [domyślnie: 2]: " CPU
CPU=${CPU:-2}

read -p "Dysk w GB [domyślnie: 10]: " DISK
DISK=${DISK:-10}

echo ""
msg_info "Konfiguracja:"
echo "CTID: $CTID | RAM: $RAM MB | CPU: $CPU | Dysk: ${DISK}GB"
echo ""

read -p "Kontynuować? (y/n): " CONFIRM
[[ "$CONFIRM" != "y" ]] && exit 0

# ====== TEMPLATE ======
TEMPLATE="ubuntu-22.04-standard_22.04-1_amd64.tar.zst"
STORAGE="local-lvm"

msg_info "Aktualizacja template'ów..."
pveam update >/dev/null

if ! pveam list local | grep -q $TEMPLATE; then
  msg_info "Pobieranie Ubuntu..."
  pveam download local $TEMPLATE >/dev/null
fi
msg_ok "Template gotowy"

# ====== TWORZENIE CT ======
msg_info "Tworzenie kontenera..."

pct create $CTID local:vztmpl/$TEMPLATE \
  -hostname pegaprox \
  -cores $CPU \
  -memory $RAM \
  -swap 512 \
  -rootfs $STORAGE:${DISK} \
  -net0 name=eth0,bridge=vmbr0,ip=dhcp \
  -features nesting=1 \
  -unprivileged 1 >/dev/null

msg_ok "Kontener utworzony"

# ====== START ======
msg_info "Uruchamianie kontenera..."
pct start $CTID
sleep 5
msg_ok "Kontener działa"

# ====== INSTALACJA ======
msg_info "Instalacja zależności..."
pct exec $CTID -- bash -c "apt update && apt install -y curl sudo" >/dev/null

msg_info "Instalacja PegaProx..."
pct exec $CTID -- bash -c "curl -sSL https://raw.githubusercontent.com/PegaProx/project-pegaprox/refs/heads/main/deploy.sh | bash"

msg_ok "PegaProx zainstalowany 🎉"

# ====== INFO ======
IP=$(pct exec $CTID -- hostname -I | awk '{print $1}')

echo ""
echo -e "${GN}Dostęp do PegaProx:${CL}"
echo -e "👉 http://$IP"
echo ""
