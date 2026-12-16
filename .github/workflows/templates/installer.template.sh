#!/bin/sh
set -e

BIN_NAME="{{bin}}"
VERSION="{{version}}"
REPO="{{repository}}"
INSTALL_PATH="{{path}}"

echo "Installing $BIN_NAME v$VERSION..."

# Expand tilde if present
case "$INSTALL_PATH" in
    "~") _PATH="$HOME" ;;
    "~/"*) _PATH="$HOME/${INSTALL_PATH#??}" ;;
    *) _PATH="$INSTALL_PATH" ;;
esac
mkdir -p "$_PATH"

OS=$(uname -s | tr '[:upper:]' '[:lower:]')
ARCH=$(uname -m)

TARGET=""
if [ "$OS" = "linux" ]; then
    # Normalize uname names to the architecture names used by Rust targets.
    case "$ARCH" in
        arm64) ARCH="aarch64" ;;
        i386|i486|i586) ARCH="i686" ;;
        armv7l|armv7hl) ARCH="armv7" ;;
        riscv64) ARCH="riscv64gc" ;;
        ppc64le) ARCH="powerpc64le" ;;
    esac

    LIBC="gnu"
    if ! getconf GNU_LIBC_VERSION >/dev/null 2>&1; then
        case "$(ldd --version 2>&1 || true)" in
            *musl*) LIBC="musl" ;;
            *)
                # Minimal musl systems may not provide ldd.
                for loader in /lib/ld-musl-*.so.1; do
                    if [ -e "$loader" ]; then LIBC="musl"; break; fi
                done
                ;;
        esac
    fi

    [IF target.x86_64-unknown-linux-gnu]
    if [ "$ARCH" = "x86_64" ] && [ "$LIBC" = "gnu" ]; then TARGET="x86_64-unknown-linux-gnu"; fi
    [/IF]
    [IF target.aarch64-unknown-linux-gnu]
    if [ "$ARCH" = "aarch64" ] && [ "$LIBC" = "gnu" ]; then TARGET="aarch64-unknown-linux-gnu"; fi
    [/IF]
    [IF target.i686-unknown-linux-gnu]
    if [ "$ARCH" = "i686" ] && [ "$LIBC" = "gnu" ]; then TARGET="i686-unknown-linux-gnu"; fi
    [/IF]
    [IF target.armv7-unknown-linux-gnueabihf]
    if [ "$ARCH" = "armv7" ] && [ "$LIBC" = "gnu" ]; then TARGET="armv7-unknown-linux-gnueabihf"; fi
    [/IF]
    [IF target.riscv64gc-unknown-linux-gnu]
    if [ "$ARCH" = "riscv64gc" ] && [ "$LIBC" = "gnu" ]; then TARGET="riscv64gc-unknown-linux-gnu"; fi
    [/IF]
    [IF target.loongarch64-unknown-linux-gnu]
    if [ "$ARCH" = "loongarch64" ] && [ "$LIBC" = "gnu" ]; then TARGET="loongarch64-unknown-linux-gnu"; fi
    [/IF]
    [IF target.s390x-unknown-linux-gnu]
    if [ "$ARCH" = "s390x" ] && [ "$LIBC" = "gnu" ]; then TARGET="s390x-unknown-linux-gnu"; fi
    [/IF]
    [IF target.powerpc64le-unknown-linux-gnu]
    if [ "$ARCH" = "powerpc64le" ] && [ "$LIBC" = "gnu" ]; then TARGET="powerpc64le-unknown-linux-gnu"; fi
    [/IF]

    # Prefer GNU builds on glibc; musl builds also serve as a fallback when
    # the corresponding GNU target is disabled in the release configuration.
    [IF target.x86_64-unknown-linux-musl]
    if [ "$ARCH" = "x86_64" ] && [ -z "$TARGET" ]; then TARGET="x86_64-unknown-linux-musl"; fi
    [/IF]
    [IF target.aarch64-unknown-linux-musl]
    if [ "$ARCH" = "aarch64" ] && [ -z "$TARGET" ]; then TARGET="aarch64-unknown-linux-musl"; fi
    [/IF]
    [IF target.armv7-unknown-linux-musleabihf]
    if [ "$ARCH" = "armv7" ] && [ -z "$TARGET" ]; then TARGET="armv7-unknown-linux-musleabihf"; fi
    [/IF]
    [IF target.loongarch64-unknown-linux-musl]
    if [ "$ARCH" = "loongarch64" ] && [ -z "$TARGET" ]; then TARGET="loongarch64-unknown-linux-musl"; fi
    [/IF]
elif [ "$OS" = "darwin" ]; then
    # Keep this branch valid when no macOS targets are enabled.
    :
    [IF target.x86_64-apple-darwin]
    if [ "$ARCH" = "x86_64" ]; then TARGET="x86_64-apple-darwin"; fi
    [/IF]
    [IF target.aarch64-apple-darwin]
    if [ "$ARCH" = "arm64" ] || [ "$ARCH" = "aarch64" ]; then TARGET="aarch64-apple-darwin"; fi
    [/IF]
else
    echo "Unsupported OS: $OS"
    exit 1
fi

if [ -z "$TARGET" ]; then
    if [ "$OS" = "linux" ]; then
        echo "No enabled release target for Linux architecture $ARCH with $LIBC libc"
    else
        echo "Unsupported architecture: $ARCH"
    fi
    exit 1
fi

ASSET="${BIN_NAME}-${VERSION}-${TARGET}.tar.gz"
DOWNLOAD_URL="${REPO}/releases/download/v${VERSION}/${ASSET}"
TMP_DIR=$(mktemp -d)

echo "Downloading $DOWNLOAD_URL..."
curl -sL -f -o "$TMP_DIR/$ASSET" "$DOWNLOAD_URL"

echo "Extracting..."
tar -xzf "$TMP_DIR/$ASSET" -C "$TMP_DIR"

EXTRACTED_DIR="$TMP_DIR/${BIN_NAME}-${VERSION}-${TARGET}"
if [ -d "$EXTRACTED_DIR" ]; then
    cp "$EXTRACTED_DIR/$BIN_NAME" "$_PATH/"
else
    cp "$TMP_DIR/$BIN_NAME" "$_PATH/"
fi

chmod +x "$_PATH/$BIN_NAME"
rm -rf "$TMP_DIR"

echo "$BIN_NAME installed successfully to $_PATH/"
echo "Please make sure $_PATH is in your PATH."
