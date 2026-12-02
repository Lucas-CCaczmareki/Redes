# REDES
Trabalho de redes <br>
Integrantes: Lucas Cavallin Caczmareki e Celina Gonçalves Lemos

## Divisão de tarefas
| | **Lucas** | **Celina** |
|---|---|---|
| Infraestrutura | Gateway: IP fixo, `ip_forward`, NAT e firewall (VM1) | DHCP (VM1) |
| Serviços | DNS (BIND) e Web (Apache) (VM2) | Samba e e-mail: Postfix e Dovecot (VM2) |
| Capturas Wireshark | DNS e HTTP | DHCP e e-mail |
| Relatório | Gateway, DNS e Web | DHCP, Samba e e-mail |

## Conexão via ssh
VM1: ssh -p 2222 gateway@127.0.0.1
VM2: ssh -J gateway@127.0.0.1:2222 servidor@10.0.0.10

## Samba
* No gerenciador de arquivos: smb://files.cardeal.local/projetos