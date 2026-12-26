#!/bin/bash
echo "[*] Zatrzymywanie i usuwanie kontenerów..."
docker rm -f lab-nginx lab-apache lab-ssh lab-ftp lab-redis lab-mariadb lab-postgres lab-samba lab-mail lab-altweb 2>/dev/null || true
echo "[*] Usuwanie sieci..."
docker network rm nmap_lab_net 2>/dev/null || true
echo "[*] Usuwanie plików tymczasowych..."
rm -rf web samba_share odpowiedzi.txt
echo "[+] Czysto."
