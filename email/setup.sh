#!/usr/bin/env bash
set -e

# instala os pacotes
sudo apt update
sudo apt install samba postfix dovecot-imapd openssl

# cria as contas Linux e cadastra as senhas do Sambac
sudo adduser celina
sudo adduser lucas
sudo groupadd cardeal-arquivos
sudo usermod -aG cardeal-arquivos celina
sudo usermod -aG cardeal-arquivos lucas
sudo smbpasswd -a celina
sudo smbpasswd -a lucas

share=/srv/samba/projetos
sudo install -d -o celina -g cardeal-arquivos -m 2750 "$share"
sudo tee -a /etc/samba/smb.conf >/dev/null <<'SAMBA'

[projetos]
    path = /srv/samba/projetos
    guest ok = no
    valid users = celina lucas
    read only = yes
    write list = celina
    create mask = 0640
    force create mode = 0640
    directory mask = 2750
    force directory mode = 2750
SAMBA

# cria a CA e assina o certificado do servidor
ca=/root/cardeal-ca
cert=/etc/ssl/certs/mail.cardeal.local.crt
key=/etc/ssl/private/mail.cardeal.local.key

sudo install -d -m 0700 "$ca"
sudo openssl req -x509 -newkey rsa:2048 -noenc -sha256 -days 365 \
  -keyout "$ca/ca.key" -out "$ca/ca.crt" \
  -subj '/CN=Cardeal Laboratorio CA' \
  -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' \
  -addext 'keyUsage=critical,keyCertSign,cRLSign'
sudo chmod 0600 "$ca/ca.key"

sudo openssl req -new -newkey rsa:2048 -noenc -sha256 \
  -keyout "$key" -out "$ca/mail.csr" -subj '/CN=mail.cardeal.local'
sudo chmod 0600 "$key"

sudo tee "$ca/mail.ext" >/dev/null <<'TLS'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:mail.cardeal.local,IP:10.0.0.10
TLS

sudo openssl x509 -req -sha256 -days 180 -in "$ca/mail.csr" \
  -CA "$ca/ca.crt" -CAkey "$ca/ca.key" -CAcreateserial \
  -extfile "$ca/mail.ext" -out "$cert"

sudo install -o root -g cardeal-arquivos -m 0640 "$ca/ca.crt" "$share/cardeal-ca.crt"

# a porta 25 recebe mensagens locais, a 587 exige TLS e login
sudo postconf -e \
  'myhostname = mail.cardeal.local' \
  'mydomain = cardeal.local' \
  'myorigin = $mydomain' \
  'mydestination = $myhostname, localhost.$mydomain, localhost, $mydomain' \
  'inet_protocols = ipv4' \
  'inet_interfaces = 127.0.0.1, 10.0.0.10' \
  'home_mailbox = Maildir/' \
  'smtpd_relay_restrictions = reject_unauth_destination' \
  'smtpd_sasl_auth_enable = no' \
  "smtpd_tls_cert_file = $cert" \
  "smtpd_tls_key_file = $key" \
  'smtpd_tls_security_level = may'
sudo postconf -M 'submission/inet=submission inet n - y - - smtpd'
sudo postconf -P \
  'submission/inet/smtpd_tls_security_level=encrypt' \
  'submission/inet/smtpd_sasl_auth_enable=yes' \
  'submission/inet/smtpd_sasl_type=dovecot' \
  'submission/inet/smtpd_sasl_path=private/auth' \
  'submission/inet/smtpd_recipient_restrictions=reject_unauth_destination,permit_sasl_authenticated,reject'

# o Dovecot lê o mesmo Maildir e autentica o cliente SMTP
sudo tee /etc/dovecot/conf.d/99-cardeal.conf >/dev/null <<'DOVECOT'
listen = 127.0.0.1, 10.0.0.10
protocols = imap
mail_location = maildir:~/Maildir
auth_mechanisms = plain login
disable_plaintext_auth = yes

ssl = required
ssl_cert = </etc/ssl/certs/mail.cardeal.local.crt
ssl_key = </etc/ssl/private/mail.cardeal.local.key

service imap-login {
  inet_listener imap {
    port = 0
  }
  inet_listener imaps {
    port = 993
    ssl = yes
  }
}

service auth {
  unix_listener /var/spool/postfix/private/auth {
    mode = 0660
    user = postfix
    group = postfix
  }
}
DOVECOT

sudo systemctl enable smbd dovecot postfix
sudo systemctl restart smbd dovecot
sudo systemctl restart postfix
