#!/bin/sh
set -e

case "$(uname -m)" in
    (arm64|aarch64) ARCH=arm ;;
    (amd64|x86_64)  ARCH=x86  ;;
    (*) echo "Arch not supported"; exit 2
esac
if [ "Linux" != "$(uname -s)" ]; then
    echo "Platform $(uname -s) not supported"
    exit 2
fi

if ! command -v curl >/dev/null 2>&1; then
    echo "Please install cURL"
    echo "- sudo apt-get install curl"
    exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
    echo "Please install jq"
    echo "- sudo apt-get install jq"
    exit 1
fi

if [ -z "$LSM_INSTALL_PATH" ]; then
    if [ -n "$PREFIX" ] && [ -d "$PREFIX/bin" ]; then
        LSM_INSTALL_PATH="$PREFIX/bin"
    elif [ "$(id -u)" -eq 0 ]; then
        LSM_INSTALL_PATH="/usr/local/bin"
    else
        LSM_INSTALL_PATH="$HOME/.local/bin"
        case ":$PATH:" in
            (*":$LSM_INSTALL_PATH:"*) ;;
            (*) echo "Warning: Make sure $LSM_INSTALL_PATH is in PATH" ;;
        esac
    fi
fi

mkdir -p "$LSM_INSTALL_PATH"
LOCATION="${LSM_INSTALL_PATH%/}/llama-server"
LATEST="$(curl -fsSL "https://api.github.com/repos/Ericwasepic127/lsm/releases/latest" | jq -r .tag_name)"
URL="https://github.com/Ericwasepic127/lsm/releases/download/$LATEST/llama-server-$ARCH"

if [ -s "$HOME/.lsm-ver" ]; then
    INSTALLED="$(cat "$HOME/.lsm-ver")"
else
    INSTALLED=""
fi

if [ "$INSTALLED" = "$LATEST" ] && [ "${LSM_FUP:-0}" -ne 1 ] && [ -x "$LOCATION" ]; then
    echo "Error: LSM installation existed"
    echo "Hint: Use LSM_FUP=1 variable to forcefully update"
    exit 3
fi
if [ -e "$LOCATION" ]; then
    echo "Upgrading LSM $INSTALLED to $LATEST"
    rm -f "$LOCATION"
fi

curl -fsSL "$URL" -o "$LOCATION"
chmod 755 "$LOCATION"
echo "$LATEST" > "$HOME/.lsm-ver"
echo "Install done."
"$LOCATION" --version || echo "ERROR: Binary is not working"
