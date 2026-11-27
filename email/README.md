# Samba, Postfix e Dovecot: VM2

A VM2 hospeda o compartilhamento `projetos` e recebe e-mails internos de `cardeal.local`. O Postfix entrega em `~/Maildir/`, e o Dovecot lê essa caixa para o Thunderbird.

## 1. Preparar a VM2

Use Ubuntu Server 24.04 LTS com Dovecot 2.3. Conecte a VM2 e a VM3 à rede interna `cardeal-lan` no VirtualBox e configure `10.0.0.10/24` na interface LAN da VM2. Confira com `ip -br -4 addr`. A VM2 precisa de acesso aos repositórios APT se os pacotes ainda não estiverem instalados.

O BIND deve resolver `mail.cardeal.local` e `files.cardeal.local` para `10.0.0.10`. O MX de `cardeal.local` aponta para `mail.cardeal.local`. Consulte o roteiro do DNS e o roteiro da VM3 para configurar a resolução do domínio `.local`. Também é possível testar os serviços pelo IP.

Se houver firewall na VM2, permita TCP a partir de `10.0.0.0/24` para as portas 445 (Samba), 25 (SMTP interno), 587 (envio autenticado) e 993 (IMAPS).

## 2. Executar o script

O roteiro é para a primeira instalação em uma VM2 limpa, com `celina`, `lucas`, `cardeal-arquivos` e `[projetos]` disponíveis para criação. Em uma VM já configurada, use os blocos abaixo conforme o estado atual da instalação. A etapa TLS gera uma nova CA e novas chaves, o que exige importar a nova CA no Thunderbird caso já exista uma anterior.

Na raiz do repositório na VM2, rode:

```bash
cd email
bash setup.sh
```

`cd` entra na pasta do roteiro. `bash` executa o arquivo com seu usuário. Cada comando administrativo usa `sudo` para obter os privilégios necessários. No script, `set -e` interrompe a execução se um comando falhar.

## 3. Instalar os pacotes e criar o compartilhamento

```bash
sudo apt update
sudo apt install samba postfix dovecot-imapd openssl

# cria as contas Linux e cadastra as senhas do Samba
sudo adduser celina
sudo adduser lucas
sudo groupadd cardeal-arquivos
sudo usermod -aG cardeal-arquivos celina
sudo usermod -aG cardeal-arquivos lucas
sudo smbpasswd -a celina
sudo smbpasswd -a lucas

share=/srv/samba/projetos
sudo install -d -o celina -g cardeal-arquivos -m 2750 "$share"
```

- `apt update` atualiza o índice dos repositórios. `apt install` instala os servidores Samba, SMTP e IMAP e a ferramenta OpenSSL. Se o instalador do Postfix perguntar, selecione **Internet Site** e informe `cardeal.local` como **System mail name**.
- `adduser` cria as contas e suas pastas pessoais em `/home`. A senha pedida nessa etapa é a do e-mail.
- `groupadd` cria o grupo de acesso aos arquivos. `usermod -aG` adiciona cada usuário ao grupo suplementar e preserva os demais grupos da conta.
- `smbpasswd -a` cadastra cada conta no Samba e solicita a senha usada no compartilhamento.
- `share` guarda o caminho do compartilhamento. `install -d` cria a pasta com `celina` como dono (`-o`) e `cardeal-arquivos` como grupo (`-g`). O modo `2750` dá acesso total ao dono, leitura e entrada ao grupo e ativa o setgid para o conteúdo herdar o grupo.

```bash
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
```

O comando `sudo tee -a /etc/samba/smb.conf >/dev/null <<'SAMBA'` grava como root. A opção `-a` acrescenta ao arquivo e `>/dev/null` descarta apenas a cópia que seria exibida no terminal. O bloco acrescenta a seção `[projetos]` ao arquivo. `path` indica o diretório, `guest ok = no` exige login e `valid users` limita o acesso a `celina`e `lucas`. `read only = yes` define leitura para ambos e `write list = celina` permite que `celina` grave. As opções `mask` limitam as permissões solicitadas pelo cliente, e `force ... mode` aplica os bits indicados. Os arquivos ficam com modo `0640` e as pastas com `2750`.

## 4. Criar a CA e o certificado TLS

```bash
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
```

- As variáveis `ca`, `cert` e `key` guardam os caminhos da CA, do certificado e da chave do servidor.
- `install -d -m 0700 "$ca"` cria `/root/cardeal-ca` com acesso exclusivo de root.
- `openssl req -x509` gera o certificado autoassinado da CA por 365 dias. `-newkey rsa:2048` cria a chave RSA da CA, `-noenc` grava a chave sem frase secreta, `-sha256` seleciona o algoritmo de assinatura e `-subj` define o nome. Os dois `-addext` autorizam a CA a assinar certificados e limitam o encadeamento a certificados finais. `-keyout` e `-out` indicam os caminhos da chave e do certificado.
- `openssl req -new` cria outra chave RSA e o pedido de assinatura `mail.csr` para `mail.cardeal.local`.
- `sudo chmod 0600` limita a leitura e a escrita das duas chaves privadas ao root.
- `sudo tee "$ca/mail.ext" >/dev/null` grava as extensões do certificado do servidor. Elas identificam o certificado para uso em TLS de servidor e incluem `mail.cardeal.local` e `10.0.0.10` como identidades aceitas.
- `openssl x509 -req` assina o pedido com o certificado e a chave indicados em `-CA` e `-CAkey`. `-CAcreateserial` cria o arquivo de controle de série quando necessário. `-extfile` aplica as extensões e `-days 180` define a validade.
- `install -o root -g cardeal-arquivos -m 0640` publica a cópia do certificado público da CA no Samba para leitura pelas duas contas. As chaves privadas ficam na VM2.

## 5. Configurar o Postfix

```bash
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
```

`postconf -e` grava os parâmetros em `/etc/postfix/main.cf`.

| Parâmetros | Função |
|---|---|
| `myhostname`, `mydomain`, `myorigin` | Identificam o servidor e o domínio. O Postfix acrescenta o domínio aos endereços locais sem domínio. |
| `mydestination` | Define os nomes cujas mensagens serão entregues às contas locais. As aspas simples deixam o Postfix expandir `$myhostname` e `$mydomain`. |
| `inet_protocols`, `inet_interfaces` | Limitam a escuta a IPv4, no localhost e em `10.0.0.10`. |
| `home_mailbox = Maildir/` | Grava cada mensagem em um arquivo no Maildir da conta destinatária. |
| `smtpd_relay_restrictions` | Recusa encaminhamento a destinos externos. |
| `smtpd_sasl_auth_enable = no` | Desativa login na configuração SMTP geral. A porta 587 tem sua própria opção de autenticação. |
| `smtpd_tls_cert_file`, `smtpd_tls_key_file`, `smtpd_tls_security_level` | Carregam o certificado e a chave e oferecem STARTTLS opcional na porta 25. |

`postconf -M` registra o serviço `submission/inet` no `/etc/postfix/master.cf`. Ele executa o `smtpd` na porta TCP 587. `postconf -P` aplica as opções específicas dessa porta. `encrypt` exige STARTTLS, `smtpd_sasl_auth_enable=yes` habilita o login, `smtpd_sasl_type=dovecot` delega a autenticação ao Dovecot e `smtpd_sasl_path=private/auth` indica o socket local. As restrições de destinatário exigem autenticação e mantêm a entrega no domínio interno.

## 6. Configurar o Dovecot

```bash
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
```

`sudo tee /etc/dovecot/conf.d/99-cardeal.conf >/dev/null <<'DOVECOT'` grava o arquivo de configuração do laboratório.

- `listen` define os endereços de escuta e `protocols = imap` habilita IMAP.
- `mail_location = maildir:~/Maildir` aponta para a pasta onde o Postfix entrega. O `~` é o diretório pessoal da conta.
- `auth_mechanisms = plain login` habilita os mecanismos usados pela opção **Senha normal** do Thunderbird. `disable_plaintext_auth = yes` e `ssl = required` protegem o login remoto com TLS.
- `ssl_cert` e `ssl_key` carregam o certificado e a chave. O prefixo `<` manda o Dovecot ler o conteúdo do arquivo.
- `service imap-login` desativa IMAP na porta 143 com `port = 0` e ativa TLS desde o início da conexão IMAPS na porta 993.
- `service auth` cria `/var/spool/postfix/private/auth`. O dono e o grupo `postfix`, com modo `0660`, permitem a autenticação SMTP pelo socket.

## 7. Ativar os serviços

```bash
sudo systemctl enable smbd dovecot postfix
sudo systemctl restart smbd dovecot
sudo systemctl restart postfix
```

`systemctl enable smbd dovecot postfix` habilita os serviços na inicialização. `systemctl restart smbd dovecot` carrega as configurações de arquivo e IMAP e cria o socket de autenticação. `systemctl restart postfix` carrega SMTP depois que o Dovecot já está ativo.

## 8. Testar o acesso pela VM3

1. Abra `smb://files.cardeal.local/projetos` no gerenciador de arquivos. Entre como `celina` e crie um arquivo. Em uma nova sessão Samba, entre como Lucas e confira a leitura e a restrição de escrita.
2. Copie `cardeal-ca.crt` do compartilhamento no Samba.
3. No Thunderbird, abra **Configurações → Privacidade e segurança → Certificados → Gerenciar certificados → Autoridades → Importar**. Selecione `cardeal-ca.crt` e marque a opção de confiar nessa autoridade para identificar sites. Essa CA é específica do laboratório.
4. Adicione `celina@cardeal.local` e `lucas@cardeal.local` manualmente. Use a senha Linux da conta na VM2.

| Campo | Entrada | Saída |
|---|---|---|
| Protocolo | IMAP | SMTP |
| Servidor | `mail.cardeal.local` | `mail.cardeal.local` |
| Porta | 993 | 587 |
| Segurança | SSL/TLS | STARTTLS |
| Autenticação | Senha normal | Senha normal |
| Usuário | `celina` ou `lucas` | Mesmo usuário |

Envie uma mensagem de `celina@cardeal.local` para `lucas@cardeal.local`, abra-a na Caixa de entrada de `lucas` e responda.

## 9. Validar e diagnosticar

Na **VM2**, valide o compartilhamento, os ouvintes, a autenticação e a Caixa de entrada:

```bash
sudo testparm -s
sudo postfix check
sudo postconf -M submission/inet
sudo postconf -P | grep '^submission/inet/'
sudo doveconf -n
sudo ss -ltnp | grep -E ':(25|445|587|993)\b'
sudo doveadm auth test -x service=imap lucas
sudo doveadm auth test -a /var/spool/postfix/private/auth -x service=smtp lucas
sudo doveadm mailbox status -u lucas messages INBOX
```

- `testparm -s` carrega a configuração do Samba e exibe as seções efetivas, incluindo `[projetos]`.
- `postfix check` verifica a configuração, os arquivos e as permissões do Postfix.
- `postconf -M submission/inet` mostra a definição da porta 587. `postconf -P` lista as opções dos serviços e o `grep` filtra as da porta 587.
- `doveconf -n` mostra os ajustes efetivos do Dovecot. `ss -ltnp` lista portas TCP em escuta com os processos e o `grep` seleciona as quatro portas do projeto.
- O primeiro `doveadm auth test` testa a senha Linux para IMAP. O segundo usa o socket que atende ao Postfix e testa a mesma senha no envio SMTP.
- `doveadm mailbox status` abre a INBOX de Lucas e exibe a quantidade de mensagens.

Se a Caixa de entrada falhar ou o Dovecot tentar criar `/Maildir`, confira `getent passwd lucas`, `sudo doveadm user lucas`, `sudo doveconf -h mail_location` e `sudo namei -l /home/lucas/Maildir`. O `getent` consulta o cadastro Linux, o `doveadm user` mostra o diretório que o Dovecot enxerga, o `doveconf -h` imprime só o valor de `mail_location` e o `namei -l` detalha as permissões de cada pasta do caminho. O diretório pessoal esperado é `/home/lucas`. Se a conta estiver cadastrada com `/` como diretório pessoal, ajuste-a após conferir onde ficam os dados atuais:

```bash
sudo install -d -m 0700 -o lucas -g "$(id -gn lucas)" /home/lucas
sudo usermod -d /home/lucas lucas
```

O `install -d` cria a pasta pessoal com acesso exclusivo de Lucas. O `id -gn lucas` encontra o grupo principal dele e o `usermod -d` altera o caminho registrado para a conta. Abra a Caixa de entrada novamente após a correção. Para erros de entrega, use `sudo postqueue -p` para listar a fila e `sudo journalctl -u postfix -u dovecot -b -n 80 --no-pager` para ler os últimos 80 registros desses serviços desde o boot. Se houver uma configuração antiga com a grafia incorreta `smtpd_tls_key_files`, remova-a com `sudo postconf -X smtpd_tls_key_files`.

Na **VM3**, se precisar testar a confiança na CA e o acesso direto pelo IP, rode na pasta que contém `cardeal-ca.crt`:

```bash
openssl s_client -connect 10.0.0.10:993 \
  -CAfile cardeal-ca.crt -verify_ip 10.0.0.10 -verify_return_error </dev/null
openssl s_client -starttls smtp -connect 10.0.0.10:587 \
  -CAfile cardeal-ca.crt -verify_ip 10.0.0.10 -verify_return_error </dev/null
```

O primeiro `s_client` abre TLS direto na porta 993. O segundo começa em SMTP e negocia STARTTLS na 587. `-CAfile` indica a CA, `-verify_ip` confere a identidade pelo IP e `-verify_return_error` faz a conexão falhar se a validação der erro. `</dev/null` fecha a entrada interativa.
