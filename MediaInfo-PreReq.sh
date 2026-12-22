#!/usr/bin/env bash
set -euo pipefail

WITH_BIFTOOL="${WITH_BIFTOOL:-false}"
for arg in "$@"; do
   case "$arg" in
   --with-biftool) WITH_BIFTOOL=true ;;
   -h | --help)
      echo "Usage: $(basename "$0") [--with-biftool]"
      exit 0
      ;;
   *)
      echo "[mediainfo-prereq] Unknown option: $arg" >&2
      exit 2
      ;;
   esac
done

if ! command -v apt-get >/dev/null 2>&1 || [[ ! -r /etc/os-release ]]; then
   echo "[mediainfo-prereq] Error: Requires a Debian/Ubuntu container with apt-get (e.g. lscr.io/linuxserver/emby)." >&2
   exit 1
fi

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
   echo "[mediainfo-prereq] Error: Must be run as root inside the container." >&2
   exit 1
fi

need_core=true
if command -v mediainfo >/dev/null 2>&1 && command -v mkvpropedit >/dev/null 2>&1; then
   need_core=false
fi

need_bif=false
if [[ "$WITH_BIFTOOL" == "true" ]] && ! command -v biftool >/dev/null 2>&1; then
   need_bif=true
fi

if [[ "$need_core" == "false" && "$need_bif" == "false" ]]; then
   echo "[mediainfo-prereq] Required tools are already installed; skipping."
   exit 0
fi

# Only restore /tmp sticky-bit permissions if actually altered
if [[ -d /tmp && "$(stat -c '%a' /tmp)" != "1777" ]]; then
   chmod 1777 /tmp
fi

export DEBIAN_FRONTEND=noninteractive
# shellcheck source=/dev/null
. /etc/os-release
ARCH="$(dpkg --print-architecture)"

packages=()
if [[ "$need_core" == "true" ]]; then
   packages+=(mediainfo mkvtoolnix)
fi
if [[ "$need_bif" == "true" ]]; then
   if [[ "$ARCH" != "amd64" ]]; then
      echo "[mediainfo-prereq] Warning: biftool_linux.zip is x86_64-only; skipping on ${ARCH}." >&2
      need_bif=false
   else
      packages+=(unzip)
   fi
fi

apt_updated=false
if [[ "$need_core" == "true" || "$need_bif" == "true" ]]; then
   if ! command -v curl >/dev/null 2>&1 || [[ ! -s /etc/ssl/certs/ca-certificates.crt ]]; then
      apt-get update
      apt_updated=true
      apt-get install -y --no-install-recommends ca-certificates curl
   fi
fi

# Add upstream MKVToolNix repo on Ubuntu amd64 only if the running codename is published
if [[ "$need_core" == "true" && "${ID:-}" == "ubuntu" && "$ARCH" == "amd64" && -n "${VERSION_CODENAME:-}" ]]; then
   repo_url="https://mkvtoolnix.download/ubuntu/dists/${VERSION_CODENAME}/Release"
   if curl -fsSL -o /dev/null "$repo_url"; then
      mkdir -p /etc/apt/keyrings
      curl -fsSL https://mkvtoolnix.download/gpg-pub-moritzbunkus.gpg \
         -o /etc/apt/keyrings/gpg-pub-moritzbunkus.gpg
      echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/gpg-pub-moritzbunkus.gpg] https://mkvtoolnix.download/ubuntu/ ${VERSION_CODENAME} main" \
         >/etc/apt/sources.list.d/mkvtoolnix.download.list
      apt_updated=false
   else
      echo "[mediainfo-prereq] Info: No MKVToolNix upstream repo for '${VERSION_CODENAME}'; using Ubuntu universe." >&2
   fi
fi

if [[ "${#packages[@]}" -gt 0 ]]; then
   if [[ "$apt_updated" == "false" ]]; then
      apt-get update
   fi
   apt-get install -y --no-install-recommends "${packages[@]}"
fi

if [[ "$need_bif" == "true" ]]; then
   tmp_zip="$(mktemp)"
   trap 'rm -f "$tmp_zip"' EXIT
   curl -fsSL "https://github.com/rokudev/samples/raw/master/utilities/bif%20tool/biftool_linux.zip" \
      -o "$tmp_zip"
   unzip -oq "$tmp_zip" -d /usr/local/bin
   if [[ -f /usr/local/bin/biftool ]]; then
      chmod +x /usr/local/bin/biftool
   fi
   if [[ -f /usr/local/bin/biftool_processor ]]; then
      chmod +x /usr/local/bin/biftool_processor
   fi
fi

rm -rf /var/lib/apt/lists/*

echo "[mediainfo-prereq] Installed:"
if command -v mediainfo >/dev/null 2>&1; then
   mi_ver="$(mediainfo --Version 2>/dev/null | paste -sd ' ' -)"
   echo "  mediainfo:   $(command -v mediainfo) (${mi_ver})"
fi
if command -v mkvpropedit >/dev/null 2>&1; then
   mp_ver="$(mkvpropedit --version 2>/dev/null | head -n1)"
   echo "  mkvpropedit: $(command -v mkvpropedit) (${mp_ver})"
fi
if [[ "$WITH_BIFTOOL" == "true" ]] && command -v biftool >/dev/null 2>&1; then
   echo "  biftool:     $(command -v biftool)"
fi
