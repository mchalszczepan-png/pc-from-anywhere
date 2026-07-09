#!/usr/bin/env bash
#
# setup.sh — one-shot setup for the pc-from-anywhere stack
#
# Installs and configures: Tailscale, OpenSSH, tmux, TPM,
# tmux-resurrect, and tmux-continuum.
#
# Run this on the PC you want to access remotely.
# Then install a phone SSH app (Blink, Termius, JuiceSSH, Termux)
# and connect over your Tailscale IP.
#
# Usage:
#   chmod +x setup.sh
#   ./setup.sh
#

set -euo pipefail

# ── Colors ──────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info()    { echo -e "${BLUE}▶${NC} $1"; }
success() { echo -e "${GREEN}✓${NC} $1"; }
warn()    { echo -e "${YELLOW}⚠${NC} $1"; }
fail()    { echo -e "${RED}✗${NC} $1"; exit 1; }

# ── Pre-flight checks ──────────────────────────────────────────────
[[ $EUID -eq 0 ]] && fail "Don't run this as root. Run it as your normal user — the script will sudo when it needs to."

# Detect distro
if [[ -f /etc/os-release ]]; then
    . /etc/os-release
    DISTRO="$ID"
elif command -v lsb_release &>/dev/null; then
    DISTRO="$(lsb_release -is | tr '[:upper:]' '[:lower:]')"
else
    DISTRO="unknown"
fi

SUDO=""
if command -v sudo &>/dev/null; then
    SUDO="sudo"
fi

echo ""
echo -e "${BLUE}╔════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║   PC From Anywhere — Setup Script             ║${NC}"
echo -e "${BLUE}║   Tailscale + SSH + tmux + persistence         ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════╝${NC}"
echo ""
info "Detected distro: ${DISTRO}"
info "This script will:"
echo "   1. Install Tailscale"
echo "   2. Install and enable OpenSSH"
echo "   3. Install tmux"
echo "   4. Install TPM (tmux plugin manager)"
echo "   5. Configure tmux with resurrect + continuum"
echo "   6. Show you your Tailscale IP"
echo ""
read -rp "Continue? [y/N] " confirm
[[ "$confirm" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 0; }
echo ""

# ── Step 1: Tailscale ──────────────────────────────────────────────
echo -e "${BLUE}── Step 1: Tailscale ──${NC}"

if command -v tailscale &>/dev/null; then
    success "Tailscale is already installed"
else
    info "Installing Tailscale..."
    if command -v curl &>/dev/null; then
        curl -fsSL https://tailscale.com/install.sh | $SUDO sh || fail "Tailscale install failed"
    else
        fail "curl is required to install Tailscale. Install it first: $SUDO apt install curl (or your distro equivalent)"
    fi
    success "Tailscale installed"
fi

if $SUDO tailscale status &>/dev/null 2>&1; then
    success "Tailscale is already authenticated"
else
    info "Starting Tailscale and authenticating..."
    echo ""
    $SUDO tailscale up
    echo ""
fi
success "Tailscale is ready"
echo ""

# ── Step 2: OpenSSH ────────────────────────────────────────────────
echo -e "${BLUE}── Step 2: OpenSSH Server ──${NC}"

if systemctl is-active --quiet sshd 2>/dev/null || systemctl is-active --quiet ssh 2>/dev/null; then
    success "SSH server is already running"
else
    info "Installing and enabling OpenSSH server..."

    case "$DISTRO" in
        ubuntu|debian|pop|linuxmint)
            $SUDO apt-get update -qq && $SUDO apt-get install -y openssh-server
            ;;
        fedora)
            $SUDO dnf install -y openssh-server
            ;;
        arch|manjaro|endeavouros|cachyos)
            $SUDO pacman -S --noconfirm openssh
            ;;
        *)
            warn "Unsupported distro: $DISTRO"
            warn "Install openssh-server manually, enable and start the service, then re-run this script."
            fail "Cannot proceed without SSH server"
            ;;
    esac

    # Enable and start (try both sshd and ssh service names)
    $SUDO systemctl enable --now sshd 2>/dev/null || $SUDO systemctl enable --now ssh 2>/dev/null || fail "Could not start SSH service"
    success "OpenSSH server installed and running"
fi
echo ""

# ── Step 3: tmux ───────────────────────────────────────────────────
echo -e "${BLUE}── Step 3: tmux ──${NC}"

if command -v tmux &>/dev/null; then
    success "tmux is already installed ($(tmux -V))"
else
    info "Installing tmux..."

    case "$DISTRO" in
        ubuntu|debian|pop|linuxmint)
            $SUDO apt-get install -y tmux
            ;;
        fedora)
            $SUDO dnf install -y tmux
            ;;
        arch|manjaro|endeavouros|cachyos)
            $SUDO pacman -S --noconfirm tmux
            ;;
        *)
            warn "Unsupported distro: $DISTRO. Install tmux manually and re-run."
            fail "Cannot proceed without tmux"
            ;;
    esac
    success "tmux installed ($(tmux -V))"
fi
echo ""

# ── Step 4: TPM (tmux plugin manager) ──────────────────────────────
echo -e "${BLUE}── Step 4: TPM (tmux plugin manager) ──${NC}"

TPM_DIR="$HOME/.tmux/plugins/tpm"

if [[ -d "$TPM_DIR/.git" ]]; then
    success "TPM is already installed"
else
    info "Cloning TPM..."
    git clone https://github.com/tmux-plugins/tpm "$TPM_DIR" || fail "Could not clone TPM"
    success "TPM installed"
fi
echo ""

# ── Step 5: tmux config ────────────────────────────────────────────
echo -e "${BLUE}── Step 5: tmux configuration ──${NC}"

TMUX_CONF="$HOME/.tmux.conf"
TMUX_CONF_BAK="$HOME/.tmux.conf.bak"

# The config block we want
read -r -d '' TMUX_CONFIG << 'EOF'
# ── pc-from-anywhere tmux config ──────────────────────────────────

# Plugin manager (TPM)
set -g @plugin 'tmux-plugins/tpm'
set -g @plugin 'tmux-plugins/tmux-resurrect'
set -g @plugin 'tmux-plugins/tmux-continuum'

# Session persistence
set -g @continuum-restore 'on'
set -g @continuum-save-interval '15'

# Custom prefix (optional — change or remove if you prefer Ctrl+b)
set -g prefix C-Space
unbind C-b
bind C-Space send-prefix

# Save / restore shortcuts
bind C-s run-shell ~/.tmux/plugins/tmux-resurrect/scripts/save.sh
bind C-r run-shell ~/.tmux/plugins/tmux-resurrect/scripts/restore.sh

# Quality of life
set -g mouse on
set -g default-terminal "tmux-256color"
set -ga terminal-overrides ",xterm-256color:Tc"

# Initialize TPM (keep this line at the very bottom)
run '~/.tmux/plugins/tpm/tpm'
EOF

if [[ -f "$TMUX_CONF" ]]; then
    # Check if our config block is already there
    if grep -q "pc-from-anywhere tmux config" "$TMUX_CONF"; then
        success "tmux.conf already has the pc-from-anywhere config"
    else
        warn "Existing ~/.tmux.conf found — backing up to ~/.tmux.conf.bak"
        cp "$TMUX_CONF" "$TMUX_CONF_BAK"
        echo "" >> "$TMUX_CONF"
        echo "$TMUX_CONFIG" >> "$TMUX_CONF"
        success "Config appended to ~/.tmux.conf (backup saved)"
    fi
else
    echo "$TMUX_CONFIG" > "$TMUX_CONF"
    success "Created ~/.tmux.conf"
fi
echo ""

# ── Step 6: Show Tailscale IP ──────────────────────────────────────
echo -e "${BLUE}── Step 6: Your Tailscale IP ──${NC}"

TS_IP=""
if command -v tailscale &>/dev/null; then
    TS_IP=$($SUDO tailscale ip -4 2>/dev/null | head -1 || true)
fi

if [[ -n "$TS_IP" ]]; then
    success "Your PC's Tailscale IP: ${TS_IP}"
else
    warn "Could not auto-detect Tailscale IP."
    warn "Run 'tailscale ip' manually to find it."
fi
echo ""

# ── Done ───────────────────────────────────────────────────────────
echo -e "${GREEN}╔════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║   Setup complete!                              ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${YELLOW}What's left (manual steps):${NC}"
echo ""
echo "  1. ${BOLD}Install a phone SSH app${NC} — one of:"
echo "     • Blink Shell (iOS/macOS)"
echo "     • Termius (iOS/Android)"
echo "     • JuiceSSH (Android)"
echo "     • Termux (Android)"
echo ""
echo "  2. ${BOLD}Install Tailscale on your phone/tablet${NC}"
echo "     Sign in with the same account you used on your PC."
echo ""
if [[ -n "$TS_IP" ]]; then
    echo "  3. ${BOLD}Connect from your phone:${NC}"
    echo "     ssh ${USER}@${TS_IP}"
else
    echo "  3. ${BOLD}Connect from your phone:${NC}"
    echo "     ssh ${USER}@<your-tailscale-ip>"
    echo "     (run 'tailscale ip' on this PC to find it)"
fi
echo ""
echo "  4. ${BOLD}Install the tmux plugins${NC}"
echo "     Open tmux on this PC, then press: prefix + I"
echo "     (prefix is Ctrl+Space by default)"
echo ""
echo "  5. ${BOLD}Start a session${NC}"
echo "     tmux new -s work"
echo ""
echo "     From your phone, attach to it:"
echo "     tmux attach -t work"
echo ""
echo -e "${BLUE}That's it. Your sessions now survive disconnects and reboots.${NC}"
echo ""
