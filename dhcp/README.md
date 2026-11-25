# DHCP na VM1

A VM1 executa o Kea DHCPv4 para distribuir endereços IPv4 e anunciar a máscara, o gateway padrão e o DNS aos clientes da rede interna da Cardeal.

## 1. Preparação das máquinas virtuais

| Máquina | Sistema | Função no teste |
|---|---|---|
| VM1 | Ubuntu Server 24.04 LTS | Servidor Kea na interface `enp0s8`, com IP fixo `10.0.0.1/24` |
| VM3 | Linux Mint | Cliente IPv4 em modo Automático (DHCP) |

Concluir a [configuração do gateway](../gateway/README.md) antes de instalar o Kea. A instalação inicial do pacote usa a conexão WAN da VM1 para acessar os repositórios do Ubuntu.

**Manter a VM1 ligada com o Kea ativo ao testar a VM3.** A VM1 responde às solicitações DHCP da rede interna.

## 2. Configuração dos adaptadores de rede

| Máquina | Adaptador | Modo | Configuração IPv4 |
|---|---|---|---|
| VM1 | 1 (`enp0s3`) | NAT | Automática pelo VirtualBox |
| VM1 | 2 (`enp0s8`) | Rede Interna `cardeal-lan` | `10.0.0.1/24` |
| VM3 | Adaptador conectado à LAN | Rede Interna `cardeal-lan` | Automática pelo Kea |

Marcar **Cabo conectado** nos adaptadores da LAN e usar exatamente o nome `cardeal-lan` nas duas VMs. Durante o teste, deixar a VM3 apenas na rede interna. O Kea é o único servidor DHCP dessa LAN.

## 3. Parâmetros do DHCP

| Campo | Valor | Finalidade |
|---|---|---|
| `interfaces-config` | `enp0s8` | Interface em que o Kea atende às solicitações da LAN. |
| `subnet4` | `10.0.0.0/24` | Define a sub-rede e a máscara `255.255.255.0`. O campo `id` identifica a sub-rede no Kea. |
| `pools` | `10.0.0.100` a `10.0.0.200` | Faixa dinâmica. Os IPs fixos da VM1 (`.1`) e da VM2 (`.10`) ficam fora dela. |
| `routers` | `10.0.0.1` | Gateway padrão anunciado à VM3. |
| `domain-name-servers` | `10.0.0.10` | DNS da VM2 anunciado à VM3. |
| `lease-database` | `memfile`, com `persist: true` | Armazena as concessões em disco. |
| `valid-lifetime` | `3600` | Tempo de concessão de uma hora. |

A VM3 pode receber a configuração de rede mesmo antes de o BIND da VM2 estar pronto. A resolução de nomes depende do BIND em funcionamento.

## 4. Estrutura dos arquivos

```text
dhcp/
├── README.md
├── setup.sh
└── configs/
    └── kea-dhcp4.conf
```

| Arquivo | Finalidade |
|---|---|
| `setup.sh` | Instala o Kea, valida e aplica a configuração, reinicia o serviço e exibe o estado da LAN. |
| `configs/kea-dhcp4.conf` | Define a interface, a faixa de IPs e as opções DHCP do projeto. |

## 5. Obtenção do repositório

Usar o clone `~/Redes` da VM1, obtido na [etapa de clonagem do gateway](../gateway/README.md#5-obtenção-do-repositório). Se `dhcp/` ainda não estiver no clone, copiar a pasta completa para `~/Redes`.

```bash
cd ~/Redes/dhcp
```

`cd` acessa a pasta do DHCP, onde estão o script e o diretório `configs/`.

## 6. Aplicação das configurações

Na VM1, verificar o endereço da LAN antes de iniciar:

```bash
ip -br -4 addr show dev enp0s8
```

A saída deve mostrar a interface `UP` com `10.0.0.1/24`. Executar o script com privilégios administrativos para instalar o pacote, gravar em `/etc/kea` e administrar o serviço:

```bash
sudo bash setup.sh
```

| Comando ou instrução | Finalidade |
|---|---|
| `#!/usr/bin/env bash` | Seleciona o Bash quando o arquivo é executado diretamente. |
| `set -euo pipefail` | Encerra em erros sem tratamento, em variáveis indefinidas e quando uma etapa de um pipeline falha. |
| `BASH_SOURCE[0]`, `dirname`, `cd` e `pwd` | Localizam a pasta do script e o arquivo de configuração a partir dela. |
| `command -v`, `apt-get update` e `apt-get install -y` | Detectam se o Kea está disponível. Se faltar, atualizam a lista de pacotes e instalam `kea-dhcp4-server`. |
| `mktemp`, `install -m 0644`, `trap` e `rm -f` | Criam uma cópia temporária em `/etc/kea`, diretório permitido pelo AppArmor para o Kea, e limpam a cópia na saída do script. |
| `kea-dhcp4 -t` e `cmp -s` | Validam a cópia temporária e comparam seu conteúdo com o arquivo instalado. |
| `mktemp`, `cp -p` e `mv -fT` | Quando a configuração muda, criam um backup da anterior, preservam seus atributos e instalam a versão validada no caminho definitivo. |
| `systemctl restart`, `systemctl is-active --quiet` e `journalctl` | Reiniciam o Kea para que reabra a interface LAN, verificam o serviço e exibem os logs em caso de falha. Se houve troca de arquivo, o script restaura a configuração anterior e tenta reiniciar de novo. |
| `systemctl enable`, `ip -br` e `systemctl is-active` | Habilitam o serviço na inicialização e exibem o estado da interface, o IPv4 e o estado do Kea. |

## 7. Validação das configurações

### Serviço DHCP na VM1

```bash
systemctl is-active kea-dhcp4-server
systemctl is-enabled kea-dhcp4-server
```

O primeiro comando verifica a execução atual e deve retornar `active`. O segundo verifica a inicialização automática e deve retornar `enabled`.

### Endereçamento da VM3

Com a VM1 ligada e o Kea ativo, colocar o IPv4 da conexão cabeada da VM3 em **Automático (DHCP)** e reconectar a interface.

```bash
ip -br -4 addr
ip -4 route
nmcli device show
ping -c 3 10.0.0.1
```

Verificar, nessa ordem, um IPv4 entre `10.0.0.100` e `10.0.0.200` com `/24`, a rota padrão por `10.0.0.1`, o DNS `10.0.0.10` e a resposta do gateway ao `ping`.

### Diagnóstico se a VM3 ficar sem IPv4

Conferir primeiro se a **VM1 está ligada**, se as duas VMs estão na `cardeal-lan` e se o cabo virtual está conectado. Na VM1, consultar as últimas mensagens do Kea com:

```bash
sudo journalctl -u kea-dhcp4-server -b -n 50 --no-pager
```

## 8. Estado da implementação

- [x] Configuração do servidor DHCP na VM1
- [x] Teste de conexão da VM3 na `cardeal-lan`
- [ ] Captura e análise do DHCP no Wireshark
