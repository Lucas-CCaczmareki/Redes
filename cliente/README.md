# Cliente — VM3

A VM3 representa uma estação de trabalho de um funcionário da Cardeal Ltda. É utilizada para acessar os serviços internos da empresa, navegar na internet e realizar testes e capturas de protocolos de rede.

## 1. Criação da máquina virtual

Utilizar a ISO do Linux Mint 22.3 Cinnamon (64-bit) e criar uma máquina virtual no VirtualBox com as seguintes configurações:

| Parâmetro | Configuração |
|---|---|
| Nome | cardeal-cliente |
| Sistema operacional | Linux Mint 22.3 Cinnamon |
| Memória RAM | 4096 MB |
| Processadores | 2 |
| Disco virtual | 25 GB, dinamicamente alocado |
| EFI | Desabilitado |
| Memória de vídeo | 128 MB |
| Controladora gráfica | VMSVGA |

Desabilitar a instalação automatizada (Unattended Installation).

## 2. Configuração da rede no VirtualBox

Antes de iniciar a máquina virtual, acessar Configurações → Rede.

Configurar o Adaptador 1:

- Habilitar placa de rede.
- Modo: Rede Interna (Internal Network).
- Nome da rede: `cardeal-lan`.
- Tipo de adaptador: Intel PRO/1000 MT Desktop.
- Cabo conectado: habilitado.

Manter os demais adaptadores desabilitados.

A VM3 não deve possuir um adaptador no modo NAT do VirtualBox, pois todo acesso externo deverá ocorrer através da VM1.

## 3. Instalação do Linux Mint

Iniciar a VM3 utilizando a ISO do Linux Mint.

Após o carregamento do ambiente Live, executar o instalador através do ícone Install Linux Mint.

Durante a instalação:

1. Selecionar o idioma e o layout do teclado desejados.
2. Não selecionar a instalação de codecs multimídia.
3. Selecionar a opção de apagar o disco virtual e instalar o Linux Mint.
4. Configurar o fuso horário.
5. Definir o nome do computador como `cardeal-cliente`.
6. Criar o usuário `cliente` e definir uma senha.

Caso o instalador apresente demora ou travamentos enquanto o servidor DNS da VM2 ainda não estiver disponível, desconectar temporariamente o cabo virtual da VM3.

Após concluir a instalação, reiniciar a máquina, remover a ISO e reconectar o cabo virtual, caso tenha sido desconectado.

## 4. Configuração IPv4

A VM3 utiliza endereçamento IPv4 dinâmico, fornecido pelo servidor DHCP (Kea) da VM1.

Não é necessário configurar manualmente seu endereço IP, gateway ou servidor DNS.

| Parâmetro | Configuração esperada |
|---|---|
| Interface | enp0s3 |
| Método IPv4 | Automático (DHCP) |
| Faixa de endereços | 10.0.0.100–10.0.0.200 |
| Máscara | 255.255.255.0 (/24) |
| Gateway padrão | 10.0.0.1 |
| Servidor DNS | 10.0.0.10 |

A VM1 deve estar ligada para fornecer a configuração DHCP e permitir o acesso à internet.

## 5. Validação inicial da conectividade

Verificar o endereço IPv4 recebido:

```bash
ip -br -4 addr
```

Verificar a tabela de roteamento:

```bash
ip -4 route
```

Verificar o servidor DNS anunciado pelo DHCP:

```bash
nmcli -g IP4.DNS device show enp0s3
```

Resultado esperado:

```text
10.0.0.10
```

Testar a conectividade interna e externa:

```bash
ping -c 4 10.0.0.1
ping -c 4 10.0.0.10
ping -c 4 8.8.8.8
```

A resolução de nomes depende do funcionamento do servidor BIND na VM2.

## 6. Configuração da resolução DNS

### 6.1. Problema relacionado ao domínio .local

O domínio `cardeal.local`, exigido pelo enunciado do trabalho, utiliza um sufixo reservado ao Multicast DNS (mDNS).

Durante os testes, identificou-se que o Linux Mint não conseguia resolver os nomes internos da Cardeal através do mecanismo padrão de resolução do sistema operacional, embora consultas diretas ao BIND funcionassem corretamente.

Por exemplo:

```bash
dig @10.0.0.10 www.cardeal.local A
```

Retornava corretamente o endereço `10.0.0.10`, enquanto:

```bash
ping -c 4 www.cardeal.local
```

Falhava na resolução do nome.

### 6.2. Configuração do NSS

O arquivo `/etc/nsswitch.conf` define a ordem dos mecanismos utilizados pelo sistema operacional para resolver nomes.

Configuração original:

```conf
hosts: files mdns4_minimal [NOTFOUND=return] dns myhostname
```

Configuração modificada:

```conf
hosts: files dns mdns4_minimal [NOTFOUND=return] myhostname
```

Essa alteração prioriza o DNS convencional em relação ao mDNS, sem desabilitar completamente este último.

Entretanto, essa alteração isoladamente não foi suficiente para resolver o problema.

### 6.3. Configuração do systemd-resolved

Através dos comandos:

```bash
resolvectl status
cat /etc/resolv.conf
```

Identificou-se que o Linux Mint utiliza o `systemd-resolved` como resolvedor intermediário local, escutando no endereço `127.0.0.53`.

O `systemd-resolved` encaminha as consultas ao servidor DNS anunciado pelo DHCP, mas possui tratamento especial para nomes terminados em `.local`.

Para validar a solução, configurou-se temporariamente um domínio de roteamento DNS:

```bash
sudo resolvectl domain enp0s3 '~cardeal.local'
```

Após essa alteração, a resolução de nomes internos funcionou corretamente.

### 6.4. Configuração persistente

Para manter a configuração após reinicializações, utilizou-se o NetworkManager.

Identificar o perfil de conexão:

```bash
nmcli connection show --active
```

Na VM utilizada durante a implementação, o perfil recebeu o nome `Conexão cabeada 1`.

Configurar o domínio de roteamento DNS:

```bash
sudo nmcli connection modify "Conexão cabeada 1" +ipv4.dns-search "~cardeal.local"
```

Reaplicar as configurações:

```bash
sudo nmcli connection up "Conexão cabeada 1"
```

O prefixo `~` indica que `cardeal.local` é um domínio de roteamento DNS.

Assim, as consultas referentes a esse domínio são encaminhadas ao servidor DNS da conexão, recebido automaticamente pelo DHCP.

Não foi necessário desabilitar o systemd-resolved, alterar manualmente o servidor DNS ou modificar o arquivo `/etc/resolv.conf`.

## 7. Estrutura dos arquivos

```text
cliente/
├── README.md
└── setup.sh
```

O script `setup.sh` automatiza as alterações no NSS e no NetworkManager.

## 8. Obtenção do repositório

Com a VM1 e a VM2 ligadas e os serviços de rede funcionando, instalar o Git:

```bash
sudo apt update
sudo apt install -y git
```

Clonar o repositório do projeto:

```bash
git clone <URL_DO_REPOSITORIO>
```

Acessar a pasta do cliente:

```bash
cd <NOME_DO_REPOSITORIO>/cliente
```

## 9. Aplicação das configurações

Executar:

```bash
bash setup.sh
```

O script realiza as seguintes operações:

1. Identifica o perfil de conexão associado à interface `enp0s3`.
2. Prioriza o DNS convencional no arquivo `/etc/nsswitch.conf`.
3. Configura o domínio de roteamento `~cardeal.local` no NetworkManager.
4. Reaplica as configurações de rede.
5. Exibe as configurações e realiza testes de conectividade.

O script foi desenvolvido para a VM3 dedicada ao projeto.

## 10. Validação das configurações

Verificar a configuração do resolvedor:

```bash
resolvectl status
```

A interface `enp0s3` deverá apresentar:

```text
DNS Servers: 10.0.0.10
DNS Domain: ~cardeal.local
```

Testar a resolução de nomes internos:

```bash
getent hosts www.cardeal.local
getent hosts mail.cardeal.local
getent hosts files.cardeal.local
```

Todos deverão retornar o endereço `10.0.0.10`.

Testar a conectividade utilizando nomes de domínio:

```bash
ping -c 4 www.cardeal.local
ping -c 4 google.com
```

Reiniciar a VM3 e repetir os testes para verificar a persistência das configurações.
