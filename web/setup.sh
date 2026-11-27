#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# instalação do servidor Apache
sudo apt update
sudo apt install -y apache2 curl

# criação do diretório do site
sudo mkdir -p /var/www/cardeal

# copia os arquivos do site
sudo install -m 644 "$SCRIPT_DIR/site/index.html" /var/www/cardeal/index.html

# copia a configuração do Virtual Host
sudo install -m 644 "$SCRIPT_DIR/configs/cardeal.conf" /etc/apache2/sites-available/cardeal.conf

# habilita o site da Cardeal e desabilita o site padrão
sudo a2ensite cardeal.conf
sudo a2dissite 000-default.conf

# valida a configuração
sudo apache2ctl configtest

# habilita a inicialização automática e reinicia o serviço
sudo systemctl enable apache2
sudo systemctl restart apache2

# verifica o estado do serviço
echo "=== estado do Apache ==="
systemctl is-active apache2
systemctl is-enabled apache2

# verifica os Virtual Hosts configurados
echo "=== Virtual Hosts ==="
sudo apache2ctl -S

# verifica as portas de escuta
echo "=== sockets TCP ==="
sudo ss -ltnp | grep apache2

# testa o acesso pelo endereço da LAN
echo "=== teste de acesso HTTP ==="
curl --fail -sS -i -H "Host: www.cardeal.local" http://10.0.0.10/

echo "Configuração do servidor Web concluída."