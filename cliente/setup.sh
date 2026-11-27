#!/usr/bin/env bash
set -e

# identifica o perfil de conexão associado à interface de rede
CONNECTION="$(nmcli -g GENERAL.CONNECTION device show enp0s3)"

# prioriza o DNS convencional em relação ao mDNS
sudo sed -i.bak \
    's/^hosts:.*/hosts: files dns mdns4_minimal [NOTFOUND=return] myhostname/' \
    /etc/nsswitch.conf

# configura o roteamento das consultas DNS do domínio cardeal.local
sudo nmcli connection modify "$CONNECTION" +ipv4.dns-search "~cardeal.local"

# reaplica as configurações de rede
sudo nmcli connection up "$CONNECTION"

# verifica configurações
echo "=== endereçamento IPv4 ==="
ip -br -4 addr

echo "=== tabela de roteamento ==="
ip -4 route

echo "=== configuração da resolução de nomes ==="
grep '^hosts:' /etc/nsswitch.conf

echo "=== configuração DNS ==="
resolvectl status

echo "=== testes de conectividade ==="
ping -c 4 www.cardeal.local
ping -c 4 google.com

echo "Configuração do cliente concluída."