# configuração do NAT da VM1
sudo nft -c -f "$SCRIPT_DIR/configs/nftables.conf"
sudo cp "$SCRIPT_DIR/configs/nftables.conf" /etc/nftables.conf
sudo nft -f /etc/nftables.conf
sudo systemctl enable --now nftables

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