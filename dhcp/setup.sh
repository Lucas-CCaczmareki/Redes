#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source_config="$script_dir/configs/kea-dhcp4.conf"
target_config=/etc/kea/kea-dhcp4.conf
service=kea-dhcp4-server

if ! command -v kea-dhcp4 >/dev/null; then
    apt-get update
    apt-get install -y kea-dhcp4-server
fi

candidate="$(mktemp "${target_config}.check.XXXXXX")"
trap 'rm -f -- "$candidate"' EXIT
install -m 0644 -- "$source_config" "$candidate"
kea-dhcp4 -t "$candidate"

backup=
if ! cmp -s "$candidate" "$target_config"; then
    backup="$(mktemp "${target_config}.backup.XXXXXX")"
    cp -p -- "$target_config" "$backup"
    mv -fT -- "$candidate" "$target_config"
fi

if ! systemctl restart "$service" || ! systemctl is-active --quiet "$service"; then
    if [[ -n "$backup" ]]; then
        cp -p -- "$backup" "$target_config"
        systemctl restart "$service" || true
    fi
    exit 1
fi

systemctl enable "$service"

printf '\n=== Interface LAN do DHCP ===\n'
ip -br link show dev enp0s8
ip -br -4 addr show dev enp0s8

printf '\n=== Estado do Kea ===\n'
systemctl is-active "$service"
