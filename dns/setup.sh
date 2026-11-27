#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# instalação do BIND e das ferramentas de consulta e validação
sudo apt update
sudo apt install -y bind9 bind9-utils dnsutils

# copia os arquivos de configuração
sudo install -m 644 "$SCRIPT_DIR/configs/named.conf.options" /etc/bind/named.conf.options
sudo install -m 644 "$SCRIPT_DIR/configs/named.conf.local" /etc/bind/named.conf.local
sudo install -m 644 "$SCRIPT_DIR/configs/db.cardeal.local" /etc/bind/db.cardeal.local

# valida a configuração e os registros da zona DNS
sudo named-checkconf -z
sudo named-checkzone cardeal.local /etc/bind/db.cardeal.local

# reinicia o BIND e habilita sua inicialização automática
sudo systemctl restart named
sudo systemctl enable named

# verifica o estado do serviço
echo "=== estado do BIND ==="
systemctl is-active named
systemctl is-enabled named

# testa a resolução de nomes internos
echo "=== resolução DNS interna ==="
dig @127.0.0.1 www.cardeal.local A +short
dig @127.0.0.1 mail.cardeal.local A +short
dig @127.0.0.1 files.cardeal.local A +short

# testa a resolução de nomes externos
echo "=== resolução DNS externa ==="
dig @127.0.0.1 google.com A +short

echo "Configuração do servidor DNS concluída."