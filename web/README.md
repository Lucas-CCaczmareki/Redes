# Servidor Web — VM2

A VM2 executa o Apache HTTP Server, responsável pela hospedagem da página institucional interna da Cardeal Ltda.

A página está disponível aos computadores da rede interna através do endereço `http://www.cardeal.local`.

## 1. Pré-requisitos

A implementação pressupõe que as configurações de infraestrutura e endereçamento da VM2 já foram realizadas, conforme descrito no README do servidor DNS.

| Parâmetro | Configuração |
|---|---|
| Máquina virtual | cardeal-servidor |
| Sistema operacional | Ubuntu Server 24.04.5 LTS |
| Interface de rede | enp0s3 |
| Endereço IPv4 | 10.0.0.10/24 |
| Gateway padrão | 10.0.0.1 |
| Rede interna | cardeal-lan |
| Software servidor | Apache2 |
| Protocolo de aplicação | HTTP |
| Protocolo de transporte | TCP |
| Porta | 80 |
| Domínio | www.cardeal.local |

A VM1 deve estar ligada durante a instalação do Apache, permitindo o acesso aos repositórios de pacotes do Ubuntu.

Para acessar o site pelo nome de domínio, o servidor DNS da VM2 e a configuração de resolução de nomes da VM3 também devem estar funcionando.

## 2. Estrutura dos arquivos

```text
web/
├── README.md
├── setup.sh
├── configs/
│   └── cardeal.conf
└── site/
    └── index.html
```

| Arquivo | Finalidade |
|---|---|
| setup.sh | Automatiza a instalação e configuração do Apache. |
| cardeal.conf | Configuração do Virtual Host da Cardeal. |
| index.html | Página institucional interna da empresa. |

## 3. Organização das configurações do Apache

O Apache utiliza a seguinte estrutura de configuração no Ubuntu:

```text
/etc/apache2/
├── apache2.conf
├── ports.conf
├── sites-available/
├── sites-enabled/
├── mods-available/
├── mods-enabled/
├── conf-available/
└── conf-enabled/
```

O arquivo `apache2.conf` contém as configurações globais do servidor e inclui os demais arquivos de configuração.

O arquivo `ports.conf` determina as portas e os endereços nos quais o Apache recebe conexões.

Os diretórios `sites-available` e `sites-enabled` armazenam, respectivamente, as configurações dos Virtual Hosts disponíveis e habilitados.

A habilitação de um site é realizada através da criação de um link simbólico em `sites-enabled`, apontando para seu arquivo de configuração em `sites-available`.

Não foi necessário modificar os arquivos `apache2.conf` e `ports.conf`, pois suas configurações padrão atendem às necessidades do projeto.

## 4. Configuração das portas

A configuração padrão do arquivo `/etc/apache2/ports.conf` contém a diretiva:

```apache
Listen 80
```

Essa diretiva determina que o Apache receba conexões TCP na porta 80 dos endereços locais disponíveis.

A implementação utiliza HTTP convencional, sem TLS, permitindo a análise das mensagens HTTP durante as capturas realizadas no Wireshark.

Não foi configurado HTTPS, pois o serviço é destinado a um ambiente acadêmico isolado e não realiza autenticação ou transmissão de informações confidenciais.

## 5. Arquivos da página Web

Os arquivos da página institucional são armazenados no seguinte diretório:

```text
/var/www/cardeal/
└── index.html
```

O arquivo `index.html` contém o documento HTML disponibilizado aos clientes.

A página é estática, não necessitando de banco de dados, backend ou processamento dinâmico no servidor.

O Apache é responsável por localizar e transmitir o documento HTML, enquanto o navegador do cliente é responsável por interpretá-lo e renderizá-lo.

## 6. Configuração do Virtual Host

O arquivo de configuração do site é armazenado em:

```text
/etc/apache2/sites-available/cardeal.conf
```

Seu conteúdo é:

```apache
<VirtualHost *:80>
    ServerName www.cardeal.local
    DocumentRoot /var/www/cardeal

    <Directory /var/www/cardeal>
        Options -Indexes
        AllowOverride None
        Require ip 10.0.0.0/24
    </Directory>

    ErrorLog ${APACHE_LOG_DIR}/cardeal-error.log
    CustomLog ${APACHE_LOG_DIR}/cardeal-access.log combined
</VirtualHost>
```

### 6.1. Identificação do site

| Diretiva | Finalidade |
|---|---|
| VirtualHost *:80 | Associa o Virtual Host à porta TCP 80 dos endereços locais em que o Apache está escutando. |
| ServerName | Identifica o nome de domínio associado ao site. |
| DocumentRoot | Define o diretório base dos arquivos disponibilizados pelo site. |

O Apache utiliza o cabeçalho `Host` da requisição HTTP para selecionar o Virtual Host correspondente.

Quando o cliente solicita o recurso `/`, o Apache utiliza a configuração padrão de índice para localizar o arquivo `index.html` dentro do DocumentRoot.

O Virtual Host não é responsável por abrir a porta TCP. Essa função pertence à diretiva `Listen`.

### 6.2. Controle de acesso

O bloco Directory estabelece regras específicas para o diretório que contém os arquivos do site.

| Diretiva | Finalidade |
|---|---|
| Options -Indexes | Desabilita a listagem automática do conteúdo do diretório. |
| AllowOverride None | Impede alterações de configuração através de arquivos .htaccess. |
| Require ip 10.0.0.0/24 | Autoriza somente clientes com endereço IP pertencente à rede interna. |

A restrição de acesso é realizada na camada de aplicação pelo Apache, independentemente das regras de firewall da VM1.

Essa configuração foi adotada como medida adicional de segurança, considerando que a página representa uma intranet corporativa.

### 6.3. Registros de funcionamento

Foram definidos arquivos de log específicos para o Virtual Host da Cardeal:

```text
/var/log/apache2/cardeal-error.log
/var/log/apache2/cardeal-access.log
```

O ErrorLog registra erros relacionados ao funcionamento do site.

O CustomLog registra os acessos HTTP utilizando o formato combined, definido na configuração global do Apache.

Esse formato permite identificar informações como:

- Endereço IP do cliente.
- Data e horário da requisição.
- Método HTTP.
- Recurso solicitado.
- Versão do protocolo HTTP.
- Código de resposta.
- Quantidade de bytes enviados.
- Referer.
- User-Agent.

## 7. Integração com o servidor DNS

O servidor DNS BIND da VM2 já possui o seguinte registro autoritativo:

```dns
www IN A 10.0.0.10
```

Dessa forma, o domínio `www.cardeal.local` é resolvido para o endereço IPv4 da VM2.

Não foi necessário modificar a configuração do BIND para implementar o servidor Web.

O DNS identifica o endereço IP da máquina que hospeda o serviço, enquanto o Apache utiliza o cabeçalho Host da requisição HTTP para identificar o site solicitado.

## 8. Instalação e aplicação das configurações

Obter ou atualizar o repositório do projeto na VM2.

Acessar a pasta `web/` e executar:

```bash
bash setup.sh
```

O script realiza as seguintes operações:

1. Instala o Apache2 e o curl.
2. Cria o diretório de armazenamento dos arquivos do site.
3. Copia o documento HTML.
4. Copia o arquivo de configuração do Virtual Host.
5. Habilita o Virtual Host da Cardeal.
6. Desabilita o Virtual Host padrão do Apache.
7. Valida a sintaxe das configurações.
8. Habilita a inicialização automática do serviço.
9. Reinicia o Apache.
10. Verifica o estado do serviço, os sockets TCP e os Virtual Hosts.
11. Realiza uma requisição HTTP de diagnóstico.

O script substitui os arquivos correspondentes do site e de sua configuração. Foi desenvolvido para uma máquina virtual dedicada ao projeto.

## 9. Validação do servidor Web

### 9.1. Sintaxe da configuração

Na VM2, executar:

```bash
sudo apache2ctl configtest
```

Resultado esperado:

```text
Syntax OK
```

O Apache pode apresentar o aviso AH00558, relacionado à ausência de um ServerName global. Esse aviso não impede o funcionamento do Virtual Host configurado.

### 9.2. Estado do serviço

```bash
systemctl is-active apache2
systemctl is-enabled apache2
```

Resultados esperados:

```text
active
enabled
```

### 9.3. Verificação dos sockets TCP

```bash
sudo ss -ltnp | grep apache2
```

O Apache deverá estar escutando na porta TCP 80.

### 9.4. Verificação do Virtual Host

```bash
sudo apache2ctl -S
```

A saída deverá incluir:

```text
*:80 www.cardeal.local (/etc/apache2/sites-enabled/cardeal.conf:1)
```

Verificar também os sites habilitados:

```bash
ls -l /etc/apache2/sites-enabled/
```

O diretório deverá conter o link simbólico para `cardeal.conf`, sem o site padrão `000-default.conf`.

### 9.5. Teste de acesso HTTP pela LAN

Na VM3, executar:

```bash
curl -sv http://www.cardeal.local/
```

Resultado esperado:

```http
HTTP/1.1 200 OK
```

A resposta deverá conter o documento HTML da Cardeal.

Esse teste valida conjuntamente a resolução DNS, o estabelecimento da conexão TCP e a comunicação HTTP entre a VM3 e a VM2.

### 9.6. Teste pelo navegador

Na VM3, abrir o Firefox e acessar:

```text
http://www.cardeal.local
```

A página institucional da Cardeal deverá ser exibida corretamente.

O aviso de conexão não segura apresentado pelo navegador é esperado, pois a implementação utiliza HTTP sem TLS.

### 9.7. Teste da restrição de acesso

Na VM2, executar:

```bash
curl -i http://127.0.0.1/
```

Resultado esperado:

```http
HTTP/1.1 403 Forbidden
```

O acesso deve ser negado porque o endereço de origem 127.0.0.1 não pertence à sub-rede autorizada pela diretiva Require ip.

Esse teste, combinado com o acesso bem-sucedido pela VM3, demonstra o funcionamento da restrição configurada na camada de aplicação.

### 9.8. Verificação dos logs

Na VM2, executar:

```bash
sudo tail -n 10 /var/log/apache2/cardeal-access.log
```

Durante os testes realizados, foram observados os seguintes resultados:

| Origem | Requisição | Código | Cliente |
|---|---|---|---|
| 10.0.0.100 | GET / | 200 | curl |
| 10.0.0.100 | GET / | 200 | Firefox |
| 10.0.0.100 | GET /favicon.ico | 404 | Firefox |
| 127.0.0.1 | GET / | 403 | curl |

O código 404 referente ao favicon ocorreu porque a página inicialmente testada não disponibilizava esse recurso.

Os registros confirmam o funcionamento do serviço HTTP, da política de controle de acesso e do mecanismo de logs.

## 10. Protocolos utilizados

| Camada | Protocolo | Função |
|---|---|---|
| Aplicação | HTTP | Solicitação e transferência dos recursos Web. |
| Transporte | TCP | Estabelecimento da conexão e entrega confiável dos dados. |
| Rede | IPv4 | Endereçamento lógico dos dispositivos. |
| Enlace | Ethernet | Comunicação entre as máquinas da rede interna. |

A resolução prévia do nome do servidor utiliza adicionalmente o DNS, normalmente transportado por UDP na porta 53.

O ARP permite identificar o endereço MAC correspondente ao endereço IPv4 da VM2, quando necessário.

## 11. Integração com a infraestrutura

A comunicação HTTP entre a VM3 e a VM2 ocorre diretamente pela rede interna `cardeal-lan`.

Como ambas pertencem à mesma sub-rede, os pacotes HTTP não precisam ser encaminhados pelo gateway da VM1.

Não foi necessário alterar:

- As regras de firewall da VM1.
- As regras de NAT da VM1.
- A configuração do DHCP.
- Os registros do servidor DNS.
- A configuração de resolução de nomes da VM3.

O servidor Web funciona independentemente dos servidores de arquivos e de correio eletrônico, embora compartilhe a mesma máquina virtual.

## 12. Estado da implementação

- [x] Instalação do Apache2
- [x] Validação da configuração padrão
- [x] Criação da página institucional
- [x] Configuração do Virtual Host
- [x] Configuração da restrição de acesso à LAN
- [x] Configuração dos logs
- [x] Integração com o DNS
- [x] Validação do acesso HTTP utilizando curl
- [x] Validação do acesso pelo Firefox
- [x] Validação da restrição de acesso
- [x] Verificação dos logs
- [ ] Validação da configuração após reinicialização
- [ ] Validação do setup.sh em uma instalação limpa
- [ ] Captura e análise dos pacotes HTTP no Wireshark