#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# configuração do NAT da VM1 e do firewall
sudo nft -c -f "$SCRIPT_DIR/configs/nftables.conf"
sudo cp "$SCRIPT_DIR/configs/nftables.conf" /etc/nftables.conf
sudo nft -f /etc/nftables.conf
sudo systemctl enable --now nftables

# configura o IP da LAN e habilita o encaminhamento IPv4
sudo install -m 600 "$SCRIPT_DIR/configs/60-cardeal-lan.yaml" /etc/netplan/60-cardeal-lan.yaml
sudo netplan apply
sudo install -m 644 "$SCRIPT_DIR/configs/99-cardeal-forwarding.conf" /etc/sysctl.d/99-cardeal-forwarding.conf
sudo sysctl -p /etc/sysctl.d/99-cardeal-forwarding.conf

# verifica configs
echo "=== interfaces de rede ==="
ip -br addr

echo "=== tabela de roteamento ==="
ip route

echo "=== ip forwarding ==="
sysctl net.ipv4.ip_forward

echo "=== regras do nftables ==="
sudo nft list ruleset

echo "configuração do gateway concluída."
