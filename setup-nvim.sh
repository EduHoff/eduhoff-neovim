#!/bin/bash
set -euo pipefail

[[ $EUID -ne 0 ]] || { printf '%s: Cannot be root\n' "${0##*/}" >&2; exit 1; }

ORIG_PATH="$PATH"
export PATH="$HOME/.local/bin:$PATH"

APT_UPDATED=false

pac()   { sudo pacman --needed --noconfirm -S "$@"; }
apt_i() {
    if [[ "$APT_UPDATED" == false ]]; then
        sudo apt-get update
        APT_UPDATED=true
    fi
    sudo apt-get install -y "$@"
}
dnf_i() { sudo dnf install -y "$@"; }
zyp_i() { sudo zypper --non-interactive install "$@"; }

if command -v pacman >/dev/null 2>&1; then
    PKG_MGR="pacman"
elif command -v apt-get >/dev/null 2>&1; then
    PKG_MGR="apt"
elif command -v dnf >/dev/null 2>&1; then
    PKG_MGR="dnf"
elif command -v zypper >/dev/null 2>&1; then
    PKG_MGR="zypper"
else
    printf '%s: No supported package manager found (pacman, apt, dnf, zypper)\n' "${0##*/}" >&2
    exit 1
fi

install_pkg() {
    local pkg=""
    if [[ $# -eq 1 ]]; then
        pkg="$1"
    else
        case "$PKG_MGR" in
            pacman) pkg="$1" ;;
            apt)    pkg="$2" ;;
            dnf)    pkg="$3" ;;
            zypper) pkg="$4" ;;
        esac
    fi

    [[ -n "$pkg" ]] || return 1

    case "$PKG_MGR" in
        pacman) pac "$pkg" ;;
        apt)    apt_i "$pkg" ;;
        dnf)    dnf_i "$pkg" ;;
        zypper) zyp_i "$pkg" ;;
    esac
}

ensure_cmd() {
    local cmd="$1"
    shift
    if command -v "$cmd" >/dev/null 2>&1; then
        return 0
    fi
    if [[ $# -eq 0 ]]; then
        install_pkg "$cmd"
    else
        install_pkg "$@"
    fi
}

install_yazi_github() {
    local arch
    case "$(uname -m)" in
        x86_64|aarch64) arch="$(uname -m)" ;;
        *)
            printf '%s: Unsupported architecture (%s) for Yazi binary\n' "${0##*/}" "$(uname -m)" >&2
            return 1
            ;;
    esac

    local asset="yazi-${arch}-unknown-linux-musl"
    local url="https://github.com/sxyazi/yazi/releases/latest/download/${asset}.zip"

    (
        tmp_dir="$(mktemp -d)"
        trap 'rm -rf -- "$tmp_dir"' EXIT
        curl -fsSL -o "$tmp_dir/yazi.zip" "$url"
        unzip -oq "$tmp_dir/yazi.zip" -d "$tmp_dir"
        install -Dm755 "$tmp_dir/$asset/yazi" "$HOME/.local/bin/yazi"
        install -Dm755 "$tmp_dir/$asset/ya"   "$HOME/.local/bin/ya"
    )
}

ensure_cmd git
ensure_cmd curl
ensure_cmd unzip
ensure_cmd fc-cache fontconfig
ensure_cmd gcc
ensure_cmd make
ensure_cmd nvim     neovim
ensure_cmd rg       ripgrep
ensure_cmd node     nodejs
ensure_cmd npm
ensure_cmd tmux

if ! command -v fd >/dev/null 2>&1 && ! command -v fdfind >/dev/null 2>&1; then
    install_pkg fd fd-find fd-find fd
fi
if ! command -v fd >/dev/null 2>&1 && command -v fdfind >/dev/null 2>&1; then
    mkdir -p "$HOME/.local/bin"
    ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
fi

if ! command -v tree-sitter >/dev/null 2>&1; then
    if ! install_pkg tree-sitter-cli "" tree-sitter-cli tree-sitter; then
        mkdir -p "$HOME/.local"
        npm install -g --prefix "$HOME/.local" tree-sitter-cli
    fi
fi

if ! command -v yazi >/dev/null 2>&1; then
    if ! install_pkg yazi "" "" yazi; then
        install_yazi_github
    fi
fi

FONT_DIR="$HOME/.local/share/fonts/JetBrainsMono"
installed_fonts="$(fc-list : family 2>/dev/null || true)"

if ! grep -qi "JetBrainsMono Nerd Font" <<< "$installed_fonts"; then
    (
        tmp_dir="$(mktemp -d)"
        trap 'rm -rf -- "$tmp_dir"' EXIT
        mkdir -p "$FONT_DIR"
        if curl -fsSL -o "$tmp_dir/JetBrainsMono.zip" \
            "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"; then
            unzip -oq "$tmp_dir/JetBrainsMono.zip" 'JetBrainsMonoNerdFont-*.ttf' -d "$FONT_DIR"
            fc-cache -f "$HOME/.local/share/fonts"
        else
            printf 'Warning: Failed to download JetBrainsMono Nerd Font.\n' >&2
        fi
    )
fi

BASHRC="$HOME/.bashrc"
touch "$BASHRC"

if [[ ":$ORIG_PATH:" != *":$HOME/.local/bin:"* ]] && ! grep -q '\.local/bin' "$BASHRC"; then
    printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$BASHRC"
fi

if ! grep -Eq '^[[:space:]]*alias[[:space:]]+vim=' "$BASHRC"; then
    printf "\nalias vim='nvim'\n" >> "$BASHRC"
fi

NVIM_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
REPO_URL="https://github.com/EduHoff/eduhoff-neovim.git"

mkdir -p "$(dirname "$NVIM_DIR")"

if [[ -d "$NVIM_DIR/.git" ]]; then
    git -C "$NVIM_DIR" pull --ff-only
else
    if [[ -e "$NVIM_DIR" || -L "$NVIM_DIR" ]]; then
        mv "$NVIM_DIR" "${NVIM_DIR}.bak.$(date +%Y%m%d-%H%M%S)"
    fi
    git clone "$REPO_URL" "$NVIM_DIR"
fi

printf '\nSetup complete. Open a new terminal (or run: source ~/.bashrc) and run: nvim (or vim)\n'

