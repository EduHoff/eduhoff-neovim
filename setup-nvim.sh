#!/bin/bash
set -euo pipefail

[[ $EUID -ne 0 ]] || { printf '%s: Cannot be root\n' "${0##*/}" >&2; exit 1; }

BUNDLE_ROOT="$HOME/.local/opt"
BIN_DIR="$HOME/.local/bin"
FONT_DIR="$HOME/.local/share/fonts/JetBrainsMono"
NVIM_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
REPO_URL="https://github.com/EduHoff/eduhoff-neovim.git"

mkdir -p "$BUNDLE_ROOT" "$BIN_DIR"
ORIG_PATH="$PATH"
export PATH="$BIN_DIR:$PATH"

ARCH="$(uname -m)"
case "$ARCH" in
    x86_64|aarch64) ;;
    *)
        printf '%s: Unsupported architecture: %s\n' "${0##*/}" "$ARCH" >&2
        exit 1
        ;;
esac

PKG_MGR=""
APT_UPDATED=false

if command -v pacman >/dev/null 2>&1; then
    PKG_MGR="pacman"
elif command -v apt-get >/dev/null 2>&1; then
    PKG_MGR="apt"
elif command -v dnf >/dev/null 2>&1; then
    PKG_MGR="dnf"
elif command -v zypper >/dev/null 2>&1; then
    PKG_MGR="zypper"
fi

install_sys_pkg() {
    local pkg="$1"
    [[ -n "$PKG_MGR" && -n "$pkg" ]] || return 1
    case "$PKG_MGR" in
        pacman) sudo pacman --needed --noconfirm -S "$pkg" ;;
        apt)
            if [[ "$APT_UPDATED" == false ]]; then
                sudo apt-get update
                APT_UPDATED=true
            fi
            sudo apt-get install -y "$pkg"
            ;;
        dnf)    sudo dnf install -y "$pkg" ;;
        zypper) sudo zypper --non-interactive install "$pkg" ;;
    esac
}

need_cmd() {
    local cmd="$1"
    local pkg="${2:-$1}"
    command -v "$cmd" >/dev/null 2>&1 || install_sys_pkg "$pkg"
}

need_cmd curl
need_cmd tar
need_cmd unzip

install_nvim_latest() {
    local nvim_arch asset url tmp_dir
    case "$ARCH" in
        x86_64)  nvim_arch="x86_64" ;;
        aarch64) nvim_arch="arm64" ;;
    esac

    asset="nvim-linux-${nvim_arch}"
    url="https://github.com/neovim/neovim/releases/latest/download/${asset}.tar.gz"

    tmp_dir="$(mktemp -d)"
    trap 'rm -rf -- "$tmp_dir"' RETURN

    curl -fsSL -o "$tmp_dir/${asset}.tar.gz" "$url"
    tar -xzf "$tmp_dir/${asset}.tar.gz" -C "$tmp_dir"

    rm -rf "$BUNDLE_ROOT/nvim"
    mv "$tmp_dir/$asset" "$BUNDLE_ROOT/nvim"
    ln -sf "$BUNDLE_ROOT/nvim/bin/nvim" "$BIN_DIR/nvim"
}

install_nvim_latest

install_yazi_latest() {
    local asset="yazi-${ARCH}-unknown-linux-musl"
    local url="https://github.com/sxyazi/yazi/releases/latest/download/${asset}.zip"
    local tmp_dir

    tmp_dir="$(mktemp -d)"
    trap 'rm -rf -- "$tmp_dir"' RETURN

    curl -fsSL -o "$tmp_dir/yazi.zip" "$url"
    unzip -oq "$tmp_dir/yazi.zip" -d "$tmp_dir"

    rm -rf "$BUNDLE_ROOT/yazi"
    mv "$tmp_dir/$asset" "$BUNDLE_ROOT/yazi"
    ln -sf "$BUNDLE_ROOT/yazi/yazi" "$BIN_DIR/yazi"
    ln -sf "$BUNDLE_ROOT/yazi/ya"   "$BIN_DIR/ya"
}

install_yazi_latest

need_cmd git
need_cmd gcc
need_cmd make
need_cmd tmux
need_cmd rg ripgrep
need_cmd node nodejs
need_cmd npm
need_cmd fc-cache fontconfig

if ! command -v fd >/dev/null 2>&1 && ! command -v fdfind >/dev/null 2>&1; then
    if [[ "$PKG_MGR" == "apt" || "$PKG_MGR" == "dnf" ]]; then
        install_sys_pkg "fd-find" || true
    else
        install_sys_pkg "fd" || true
    fi
fi
if ! command -v fd >/dev/null 2>&1 && command -v fdfind >/dev/null 2>&1; then
    ln -sf "$(command -v fdfind)" "$BIN_DIR/fd"
fi

if ! command -v tree-sitter >/dev/null 2>&1; then
    if command -v npm >/dev/null 2>&1; then
        npm install -g --prefix "$HOME/.local" tree-sitter-cli
    fi
fi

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

if [[ ":$ORIG_PATH:" != *":$BIN_DIR:"* ]] && ! grep -q '\.local/bin' "$BASHRC"; then
    printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$BASHRC"
fi

if ! grep -Eq '^[[:space:]]*alias[[:space:]]+vim=' "$BASHRC"; then
    printf "\nalias vim='nvim'\n" >> "$BASHRC"
fi

mkdir -p "$(dirname "$NVIM_DIR")"
if [[ -d "$NVIM_DIR/.git" ]]; then
    git -C "$NVIM_DIR" pull --ff-only
else
    if [[ -e "$NVIM_DIR" || -L "$NVIM_DIR" ]]; then
        mv "$NVIM_DIR" "${NVIM_DIR}.bak.$(date +%Y%m%d-%H%M%S)"
    fi
    git clone "$REPO_URL" "$NVIM_DIR"
fi

printf '\nSetup complete. Run: source ~/.bashrc && nvim --version\n'
