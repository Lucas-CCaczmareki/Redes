# Gateway: VM1

A VM1 é responsável por interligar a rede interna da Cardeal à rede externa, realizando o encaminhamento de pacotes, a tradução de endereços (NAT) e a filtragem de tráfego.

## 1. Criação da máquina virtual

Baixar a ISO do Ubuntu Server 24.04.5 LTS (AMD64) e criar uma nova máquina virtual no VirtualBox com as seguintes configurações:

| Parâmetro | Configuração |
|---|---|
| Nome | cardeal-gateway |
| Sistema operacional | Ubuntu Server 24.04.5 LTS |
| Memória RAM | 2048 MB |
| Processadores | 2 |
| Disco virtual | 20 GB, dinamicamente alocado |
| EFI | Desabilitado |

Desabilitar a instalação automatizada (Unattended Installation), pois a instalação do sistema será realizada manualmente.

## 2. Configuração dos adaptadores de rede

Antes de iniciar a máquina virtual, acessar suas configurações no VirtualBox e selecionar a seção Rede.

### Adaptador 1: WAN

- Habilitar placa de rede.
- Conectado a: NAT.
- Cabo conectado: habilitado.

Essa interface permite que a VM1 acesse a rede externa utilizando o NAT do VirtualBox. Seu endereço IPv4 será atribuído automaticamente pelo servidor DHCP do VirtualBox.

### Adaptador 2: LAN

- Habilitar placa de rede.
- Conectado a: Rede Interna (Internal Network).
- Nome: `cardeal-lan`.
- Cabo conectado: habilitado.

Essa interface conecta a VM1 ao switch virtual da rede interna da Cardeal.

Todas as demais VMs do projeto deverão utilizar uma interface conectada à rede interna `cardeal-lan`.

### Resumo das interfaces

| Adaptador | Interface | Modo | Endereço IPv4 |
|---|---|---|---|
| 1 | enp0s3 (WAN) | NAT | DHCP |
| 2 | enp0s8 (LAN) | Rede Interna | 10.0.0.1/24 |

## 3. Instalação do Ubuntu Server

Iniciar a máquina virtual utilizando a ISO do Ubuntu Server.

Durante a instalação:

1. Selecionar a instalação padrão do Ubuntu Server.
2. Manter a configuração automática via DHCP da interface WAN (enp0s3).
3. Deixar a interface LAN (enp0s8) sem configuração. A falha na configuração automática dessa interface é esperada, pois ainda não existe um servidor DHCP na rede interna.
4. Deixar o campo de configuração de proxy vazio.
5. Utilizar o mirror padrão do Ubuntu.
6. Selecionar a utilização de todo o disco virtual, sem LVM e sem criptografia.
7. Definir o hostname como `cardeal-gateway`.
8. Criar um usuário administrativo com nome e senha de sua escolha.
9. Dispensar a assinatura Ubuntu Pro.
10. Não selecionar pacotes Snap adicionais.

Após a conclusão da instalação, reiniciar a VM, remover a ISO de instalação caso necessário e realizar o login.

## 4. Estrutura dos arquivos

```
gateway/
├── README.md
├── setup.sh
└── configs/
    ├── 60-cardeal-lan.yaml
    ├── 99-cardeal-forwarding.conf
    └── nftables.conf
```

| Arquivo | Finalidade |
|---|---|
| setup.sh | Automatização da instalação e aplicação das configurações |
| 60-cardeal-lan.yaml | Configuração do IP estático da LAN via Netplan |
| 99-cardeal-forwarding.conf | Habilitação persistente do encaminhamento IPv4 |
| nftables.conf | Regras de NAT da VM1 e filtragem de tráfego |

## 5. Obtenção do repositório

Dentro da VM1, instalar o Git:

```bash
sudo apt update
sudo apt install -y git
```

Clonar o repositório do projeto:

```bash
git clone https://github.com/Lucas-CCaczmareki/Redes
```

Acessar a pasta `gateway/` do repositório clonado:

```bash
cd Redes/gateway
```

## 6. Aplicação das configurações

Antes de executar o script, verificar os nomes das interfaces de rede:

```bash
ip -br addr
```

As interfaces esperadas são:

- `enp0s3`: WAN, com endereço IPv4 atribuído pelo DHCP do VirtualBox.
- `enp0s8`: LAN, inicialmente sem endereço IP.

Caso os nomes sejam diferentes, ajustar os arquivos de configuração correspondentes antes de executar o script.

Executar:

```bash
bash setup.sh
```

O script é responsável por:

1. Instalar o nftables.
2. Copiar e aplicar a configuração do IP estático da LAN.
3. Habilitar o encaminhamento IPv4 (IP Forwarding).
4. Copiar e aplicar as regras do NAT da VM1.
5. Habilitar o carregamento automático das regras do nftables durante a inicialização do sistema.
6. Exibir as configurações aplicadas para verificação.

**Observação:** o script foi desenvolvido para uma máquina virtual dedicada ao projeto e substituirá o arquivo `/etc/nftables.conf` existente.

## 7. Validação das configurações

### Endereçamento IP

```bash
ip -br addr
```

Resultado esperado:

```
enp0s3    UP    10.0.2.15/24
enp0s8    UP    10.0.0.1/24
```

O endereço WAN poderá variar conforme a configuração do DHCP do VirtualBox.

### Tabela de roteamento

```bash
ip route
```

Principais rotas esperadas:

```
default via 10.0.2.2 dev enp0s3
10.0.0.0/24 dev enp0s8
10.0.2.0/24 dev enp0s3
```

### IP Forwarding

```bash
sysctl net.ipv4.ip_forward
```

Resultado esperado:

```
net.ipv4.ip_forward = 1
```

### NAT da VM1

```bash
sudo nft list ruleset
```

Verificar a existência da seguinte tabela:

```
table ip cardeal_nat {
    chain postrouting {
        type nat hook postrouting priority srcnat; policy accept;
        ip saddr 10.0.0.0/24 oifname "enp0s3" masquerade
    }
}
```

### Persistência do nftables

```bash
systemctl is-enabled nftables
```

Resultado esperado:

```
enabled
```

### Conectividade externa da VM1

```bash
ping -c 4 8.8.8.8
```

Esse teste verifica a conectividade externa da própria VM1 através do NAT do VirtualBox. A validação efetiva do NAT da VM1 deverá ser realizada posteriormente, utilizando outra máquina conectada à rede interna da Cardeal.

## 8. Estado da implementação

- [x] Criação da máquina virtual
- [x] Configuração dos adaptadores de rede
- [x] IP estático da LAN
- [x] Tabela de roteamento
- [x] IP Forwarding
- [x] Configuração do NAT da VM1
- [ ] Configuração do firewall
- [ ] Configuração do servidor DHCP
- [ ] Testes de conectividade entre as VMs
- [ ] Testes de acesso à internet pelos clientes
- [ ] Validação do script de instalação em uma VM limpa
