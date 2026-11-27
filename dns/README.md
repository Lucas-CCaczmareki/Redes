# DNS — VM2

A VM2 executa o BIND9, responsável pela resolução de nomes internos e externos da rede da Cardeal Ltda.

O servidor desempenha duas funções:

- Servidor DNS autoritativo da zona `cardeal.local`.
- Resolvedor DNS para os clientes da rede interna, utilizando resolvedores externos como forwarders.

## 1. Criação da máquina virtual

Utilizar a ISO do Ubuntu Server 24.04.5 LTS (AMD64) e criar uma máquina virtual no VirtualBox com as seguintes configurações:

| Parâmetro | Configuração |
|---|---|
| Nome | cardeal-servidor |
| Sistema operacional | Ubuntu Server 24.04.5 LTS |
| Memória RAM | 2048 MB |
| Processadores | 2 |
| Disco virtual | 25 GB, dinamicamente alocado |
| EFI | Desabilitado |

Desabilitar a instalação automatizada (Unattended Installation).

## 2. Configuração dos adaptadores de rede

Antes de iniciar a máquina virtual, acessar Configurações → Rede no VirtualBox.

Configurar o Adaptador 1:

- Habilitar placa de rede.
- Modo: Rede Interna (Internal Network).
- Nome da rede: `cardeal-lan`.
- Tipo de adaptador: Intel PRO/1000 MT Desktop.
- Cabo conectado: habilitado.

Manter os demais adaptadores desabilitados.

A VM2 não possui uma interface conectada diretamente à rede externa. Toda comunicação externa deverá ocorrer através da VM1 (Gateway).

A configuração da VM1 deve estar concluída antes de prosseguir.

## 3. Instalação do Ubuntu Server

Manter a VM1 ligada durante a instalação da VM2.

Durante a instalação:

1. Selecionar o Ubuntu Server padrão.
2. Configurar manualmente o endereço IPv4 da interface `enp0s3`, conforme a tabela abaixo.
3. Deixar o campo de proxy vazio.
4. Utilizar o mirror padrão do Ubuntu.
5. Utilizar todo o disco virtual, sem LVM e sem criptografia.
6. Definir o hostname como `cardeal-servidor`.
7. Criar o usuário administrativo `servidor` e definir uma senha.
8. Dispensar a assinatura Ubuntu Pro.
9. Instalar o OpenSSH Server, caso seja desejado o acesso administrativo remoto.
10. Não selecionar pacotes Snap adicionais.

### Configuração IPv4

Na etapa Network Configuration, selecionar a interface `enp0s3`, acessar Edit IPv4 e selecionar o método Manual.

| Campo | Valor |
|---|---|
| Subnet | 10.0.0.0/24 |
| Address | 10.0.0.10 |
| Gateway | 10.0.0.1 |
| Name servers | 8.8.8.8, 1.1.1.1 |
| Search domains | Vazio |

Os servidores DNS públicos configurados nesta etapa permitem a resolução de nomes necessária para instalar os pacotes do BIND.

O endereço da VM2 é estático e está fora da faixa de endereços distribuída pelo servidor DHCP da VM1.

Após concluir a instalação, reiniciar a VM2 e remover a ISO.

## 4. Validação inicial da rede

Verificar o endereçamento IPv4:

```bash
ip -br -4 addr
```

Resultado esperado:

```text
enp0s3    UP    10.0.0.10/24
```

Verificar a tabela de roteamento:

```bash
ip -4 route
```

Principais rotas esperadas:

```text
default via 10.0.0.1 dev enp0s3
10.0.0.0/24 dev enp0s3
```

Testar a conectividade interna, externa e a resolução de nomes:

```bash
ping -c 4 10.0.0.1
ping -c 4 8.8.8.8
ping -c 4 google.com
```

Todos os testes devem funcionar antes da instalação do BIND.

## 5. Estrutura dos arquivos

```text
dns/
├── README.md
├── setup.sh
└── configs/
    ├── named.conf.options
    ├── named.conf.local
    └── db.cardeal.local
```

| Arquivo | Finalidade |
|---|---|
| setup.sh | Automatiza a instalação, configuração e ativação do BIND. |
| named.conf.options | Define o comportamento geral do servidor DNS. |
| named.conf.local | Declara a zona DNS administrada pelo BIND. |
| db.cardeal.local | Armazena os registros DNS autoritativos da Cardeal. |

## 6. Configurações do BIND

### 6.1. Comportamento geral

O arquivo `named.conf.options` estabelece as seguintes configurações:

| Parâmetro | Configuração |
|---|---|
| Diretório de trabalho | /var/cache/bind |
| Resolução recursiva | Habilitada |
| Clientes autorizados à recursão | 127.0.0.1 e 10.0.0.0/24 |
| Forwarders | 8.8.8.8 e 1.1.1.1 |
| Política de encaminhamento | forward only |
| Validação DNSSEC | Automática |
| Endereços IPv4 de escuta | 127.0.0.1 e 10.0.0.10 |
| Escuta IPv6 | Desabilitada |

A utilização de forwarders permite resolver nomes externos sem que o BIND precise consultar diretamente os servidores da hierarquia pública do DNS.

A opção `forward only` impede que o BIND recorra diretamente à hierarquia pública caso os forwarders não estejam disponíveis.

A resolução recursiva é restrita à rede interna da Cardeal e ao localhost da VM2.

### 6.2. Declaração da zona

O arquivo `named.conf.local` declara a zona `cardeal.local` como uma zona primária, administrada pela VM2.

```conf
zone "cardeal.local" {
    type master;
    file "/etc/bind/db.cardeal.local";
};
```

### 6.3. Registros DNS

O arquivo `db.cardeal.local` contém os registros autoritativos da zona.

| Nome | Tipo | Valor | Finalidade |
|---|---|---|---|
| cardeal.local. | SOA | Parâmetros administrativos | Administração da zona |
| cardeal.local. | NS | ns.cardeal.local. | Identificação do servidor DNS autoritativo |
| ns.cardeal.local. | A | 10.0.0.10 | Localização do servidor DNS |
| www.cardeal.local. | A | 10.0.0.10 | Localização do servidor Web |
| mail.cardeal.local. | A | 10.0.0.10 | Localização do servidor de e-mail |
| files.cardeal.local. | A | 10.0.0.10 | Localização do servidor de arquivos |
| cardeal.local. | MX | 10 mail.cardeal.local. | Identificação do servidor de correio eletrônico |

O TTL padrão dos registros e o TTL negativo configurado no SOA são de 3600 segundos.

Todos os serviços internos utilizam o mesmo endereço IPv4, pois serão executados na VM2.

Não foi implementada uma zona reversa, pois ela não é necessária para atender aos requisitos do trabalho.

## 7. Obtenção do repositório

Na VM2, instalar o Git:

```bash
sudo apt update
sudo apt install -y git
```

Clonar o repositório do projeto:

```bash
git clone https://github.com/Lucas-CCaczmareki/Redes
```

Acessar a pasta do DNS:

```bash
cd Redes/dns
```

Caso o repositório já esteja disponível na VM2, atualizar o clone existente.

## 8. Aplicação das configurações

Executar:

```bash
bash setup.sh
```

O script realiza as seguintes operações:

1. Instala o BIND9 e suas ferramentas auxiliares.
2. Copia os arquivos de configuração para `/etc/bind/`.
3. Valida a configuração geral e os registros da zona DNS.
4. Reinicia o serviço.
5. Habilita sua inicialização automática.
6. Exibe o estado do serviço e realiza consultas DNS de diagnóstico.

**Atenção:** o script foi desenvolvido para uma VM dedicada ao projeto e substitui os arquivos de configuração correspondentes em `/etc/bind/`.

## 9. Validação do servidor DNS

### 9.1. Sintaxe e carregamento das zonas

```bash
sudo named-checkconf -z
sudo named-checkzone cardeal.local /etc/bind/db.cardeal.local
```

Os comandos devem finalizar sem erros.

### 9.2. Estado do serviço

```bash
systemctl is-active named
systemctl is-enabled named
```

Resultados esperados: `active` e `enabled`.

### 9.3. Resolução de nomes internos

Na VM2:

```bash
dig @127.0.0.1 www.cardeal.local A
dig @127.0.0.1 mail.cardeal.local A
dig @127.0.0.1 files.cardeal.local A
```

As consultas devem retornar o endereço `10.0.0.10`.

A presença da flag `aa` indica que a resposta é autoritativa.

### 9.4. Registros NS e MX

```bash
dig @127.0.0.1 cardeal.local NS
dig @127.0.0.1 cardeal.local MX
```

Resultados esperados:

```text
cardeal.local. 3600 IN NS ns.cardeal.local.
cardeal.local. 3600 IN MX 10 mail.cardeal.local.
```

### 9.5. Resolução de nomes externos

```bash
dig @127.0.0.1 google.com A
```

O servidor deverá retornar um ou mais endereços IPv4, demonstrando o funcionamento da resolução externa.

### 9.6. Consulta de nome inexistente

```bash
dig @127.0.0.1 inexistente.cardeal.local A
```

Resultado esperado: `status: NXDOMAIN`.

A resposta deverá conter o registro SOA da zona na seção de autoridade.

### 9.7. Teste a partir da VM3

Com a VM1 e a VM2 ligadas, executar no Linux Mint:

```bash
nmcli -g IP4.DNS device show enp0s3
dig @10.0.0.10 www.cardeal.local A
ping -c 4 google.com
ping -c 4 www.cardeal.local
```

O servidor DNS recebido pelo DHCP deve ser `10.0.0.10`.

A consulta direta ao BIND deve retornar `10.0.0.10`, e os testes de conectividade por nome devem funcionar.

## 10. Particularidade do domínio .local

O sufixo `.local` é reservado ao Multicast DNS (mDNS), podendo causar conflitos com os mecanismos de resolução de nomes do Linux.

Durante os testes, verificou-se que a VM3 conseguia consultar diretamente o BIND utilizando `dig`, mas não conseguia resolver nomes da Cardeal através do mecanismo padrão do sistema operacional.

O problema estava relacionado ao tratamento especial do `.local` pelo `systemd-resolved`.

Para solucionar o problema, foi necessário configurar o domínio de roteamento DNS `~cardeal.local` na conexão de rede da VM3 através do NetworkManager, além de priorizar o DNS convencional no `/etc/nsswitch.conf`.

Essas configurações pertencem à VM3 e estão documentadas na parte de configuração do cliente.

O aviso referente ao `.local` exibido pelo `dig` não representa uma falha do servidor BIND.

