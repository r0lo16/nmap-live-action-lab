#!/bin/bash
set -e

SUBNET="10.10.20"
NET_NAME="nmap_lab_net"
LAB_DIR="$(pwd)"
ANSWERS_FILE="${LAB_DIR}/odpowiedzi.txt"

CONTAINERS=(
  lab-nginx-auth lab-apache lab-ssh lab-ftp lab-redis
  lab-mariadb lab-postgres lab-samba lab-mail lab-altweb
  lab-dvwa lab-juiceshop lab-caddy lab-tomcat lab-mongo
  lab-memcached lab-nginx-8443 lab-nginx-9000 lab-ssh-2 lab-ftp-2
  kali-attacker
)

echo "[*] Czyszczenie starego środowiska..."
docker rm -f "${CONTAINERS[@]}" 2>/dev/null || true
docker network rm "$NET_NAME" 2>/dev/null || true

echo "[*] Przygotowanie plików WWW (z HTTP Basic Auth na /panel/) i Samby..."
mkdir -p "${LAB_DIR}/web/panel" "${LAB_DIR}/nginx_conf" "${LAB_DIR}/samba_share"

cat << 'EOF' > "${LAB_DIR}/web/index.html"
<!DOCTYPE html>
<html lang="pl">
<head><meta charset="UTF-8"><title>Portal Firmowy</title></head>
<body>
  <h1>Witaj w wewnętrznym portalu</h1>
  <p>System działa poprawnie. Panel administracyjny wymaga autoryzacji.</p>
</body>
</html>
EOF

cat << 'EOF' > "${LAB_DIR}/web/robots.txt"
User-agent: *
Disallow: /panel/
EOF

cat << 'EOF' > "${LAB_DIR}/web/panel/index.html"
<!DOCTYPE html>
<html lang="pl">
<head><meta charset="UTF-8"><title>Panel Admina</title></head>
<body>
  <h2>Zalogowano do chronionego panelu /panel/!</h2>
  <p>FLAG{http_basic_auth_zlamany_hydra}</p>
</body>
</html>
EOF

# Wygenerowanie pliku .htpasswd (admin:admin123) przy użyciu kontenera httpd:alpine
docker run --rm httpd:alpine htpasswd -nb admin admin123 > "${LAB_DIR}/nginx_conf/.htpasswd"

cat << 'EOF' > "${LAB_DIR}/nginx_conf/default.conf"
server {
    listen 80;
    server_name localhost;
    root /usr/share/nginx/html;
    index index.html;

    location /panel/ {
        auth_basic "Panel Administracyjny";
        auth_basic_user_file /etc/nginx/.htpasswd;
    }
}
EOF

echo "Poufny plik testowy - Samba" > "${LAB_DIR}/samba_share/info.txt"

echo "[*] Tworzenie izolowanej sieci ${SUBNET}.0/24..."
docker network create --subnet="${SUBNET}.0/24" "$NET_NAME" > /dev/null

echo "[*] Losowanie 20 unikalnych adresów IP..."
mapfile -t IPS < <(shuf -i 10-250 -n 20)

echo "[*] Uruchamianie 20 kontenerów..."

# 1. Nginx z HTTP Basic Auth na /panel/
docker run -d --name lab-nginx-auth --net "$NET_NAME" --ip "${SUBNET}.${IPS[0]}" \
  -v "${LAB_DIR}/web:/usr/share/nginx/html:ro" \
  -v "${LAB_DIR}/nginx_conf/default.conf:/etc/nginx/conf.d/default.conf:ro" \
  -v "${LAB_DIR}/nginx_conf/.htpasswd:/etc/nginx/.htpasswd:ro" \
  nginx:alpine > /dev/null

# 2. Apache
docker run -d --name lab-apache --net "$NET_NAME" --ip "${SUBNET}.${IPS[1]}" httpd:alpine > /dev/null

# 3. OpenSSH (2222)
docker run -d --name lab-ssh --net "$NET_NAME" --ip "${SUBNET}.${IPS[2]}" \
  -e USER_NAME=student -e USER_PASSWORD=password123 -e PASSWORD_ACCESS=true \
  -e PUID=1000 -e PGID=1000 linuxserver/openssh-server > /dev/null

# 4. FTP (21)
docker run -d --name lab-ftp --net "$NET_NAME" --ip "${SUBNET}.${IPS[3]}" \
  -e FTP_USER=admin -e FTP_PASS=admin123 -e PASV_ADDRESS="${SUBNET}.${IPS[3]}" fauria/vsftpd > /dev/null

# 5. Redis (6379)
docker run -d --name lab-redis --net "$NET_NAME" --ip "${SUBNET}.${IPS[4]}" redis:alpine > /dev/null

# 6. MariaDB (3306)
docker run -d --name lab-mariadb --net "$NET_NAME" --ip "${SUBNET}.${IPS[5]}" \
  -e MARIADB_ROOT_PASSWORD=root123 mariadb:10 > /dev/null

# 7. PostgreSQL (5432)
docker run -d --name lab-postgres --net "$NET_NAME" --ip "${SUBNET}.${IPS[6]}" \
  -e POSTGRES_PASSWORD=postgres123 postgres:alpine > /dev/null

# 8. Samba (139, 445)
docker run -d --name lab-samba --net "$NET_NAME" --ip "${SUBNET}.${IPS[7]}" \
  -v "${LAB_DIR}/samba_share:/mount" dperson/samba -p -s "public;/mount;yes;no;yes" > /dev/null

# 9. Mailpit (1025, 8025)
docker run -d --name lab-mail --net "$NET_NAME" --ip "${SUBNET}.${IPS[8]}" axllent/mailpit > /dev/null

# 10. Nginx alt (8080)
docker run -d --name lab-altweb --net "$NET_NAME" --ip "${SUBNET}.${IPS[9]}" \
  nginx:alpine sh -c "sed -i 's/listen  *80;/listen 8080;/g' /etc/nginx/conf.d/default.conf && nginx -g 'daemon off;'" > /dev/null

# 11. DVWA (80)
docker run -d --name lab-dvwa --net "$NET_NAME" --ip "${SUBNET}.${IPS[10]}" vulnerables/web-dvwa > /dev/null

# 12. OWASP Juice Shop (3000)
docker run -d --name lab-juiceshop --net "$NET_NAME" --ip "${SUBNET}.${IPS[11]}" bkimminich/juice-shop > /dev/null

# 13. Caddy (80)
docker run -d --name lab-caddy --net "$NET_NAME" --ip "${SUBNET}.${IPS[12]}" caddy:alpine > /dev/null

# 14. Apache Tomcat (8080)
docker run -d --name lab-tomcat --net "$NET_NAME" --ip "${SUBNET}.${IPS[13]}" tomcat:9-jre11-temurin-jammy > /dev/null

# 15. MongoDB (27017)
docker run -d --name lab-mongo --net "$NET_NAME" --ip "${SUBNET}.${IPS[14]}" mongo:7 > /dev/null

# 16. Memcached (11211)
docker run -d --name lab-memcached --net "$NET_NAME" --ip "${SUBNET}.${IPS[15]}" memcached:alpine > /dev/null

# 17. Nginx (8443)
docker run -d --name lab-nginx-8443 --net "$NET_NAME" --ip "${SUBNET}.${IPS[16]}" \
  nginx:alpine sh -c "sed -i 's/listen  *80;/listen 8443;/g' /etc/nginx/conf.d/default.conf && nginx -g 'daemon off;'" > /dev/null

# 18. Nginx (9000)
docker run -d --name lab-nginx-9000 --net "$NET_NAME" --ip "${SUBNET}.${IPS[17]}" \
  nginx:alpine sh -c "sed -i 's/listen  *80;/listen 9000;/g' /etc/nginx/conf.d/default.conf && nginx -g 'daemon off;'" > /dev/null

# 19. OpenSSH #2 (2222)
docker run -d --name lab-ssh-2 --net "$NET_NAME" --ip "${SUBNET}.${IPS[18]}" \
  -e USER_NAME=dev -e USER_PASSWORD=qwerty -e PASSWORD_ACCESS=true \
  -e PUID=1000 -e PGID=1000 linuxserver/openssh-server > /dev/null

# 20. FTP #2 (21)
docker run -d --name lab-ftp-2 --net "$NET_NAME" --ip "${SUBNET}.${IPS[19]}" \
  -e FTP_USER=backup -e FTP_PASS=123456 -e PASV_ADDRESS="${SUBNET}.${IPS[19]}" fauria/vsftpd > /dev/null

cat << EOF > "$ANSWERS_FILE"
=== ŚCIĄGAWKA DLA PROWADZĄCEGO (20 MASZYN) ===
Sieć: ${SUBNET}.0/24

1.  lab-nginx-auth (80, /panel): ${SUBNET}.${IPS[0]}  (Basic Auth: admin:admin123)
2.  lab-apache (80):             ${SUBNET}.${IPS[1]}
3.  lab-ssh (2222):              ${SUBNET}.${IPS[2]}  (student:password123)
4.  lab-ftp (21):                ${SUBNET}.${IPS[3]}  (admin:admin123)
5.  lab-redis (6379):            ${SUBNET}.${IPS[4]}  (bez hasła)
6.  lab-mariadb (3306):          ${SUBNET}.${IPS[5]}  (root:root123)
7.  lab-postgres (5432):         ${SUBNET}.${IPS[6]}  (postgres:postgres123)
8.  lab-samba (139, 445):        ${SUBNET}.${IPS[7]}  (udział: public)
9.  lab-mail (1025, 8025):       ${SUBNET}.${IPS[8]}
10. lab-altweb (8080):           ${SUBNET}.${IPS[9]}
11. lab-dvwa (80):               ${SUBNET}.${IPS[10]} (admin:password)
12. lab-juiceshop (3000):        ${SUBNET}.${IPS[11]}
13. lab-caddy (80):              ${SUBNET}.${IPS[12]}
14. lab-tomcat (8080):           ${SUBNET}.${IPS[13]}
15. lab-mongo (27017):           ${SUBNET}.${IPS[14]}
16. lab-memcached (11211):       ${SUBNET}.${IPS[15]}
17. lab-nginx-8443 (8443):       ${SUBNET}.${IPS[16]}
18. lab-nginx-9000 (9000):       ${SUBNET}.${IPS[17]}
19. lab-ssh-2 (2222):            ${SUBNET}.${IPS[18]} (dev:qwerty)
20. lab-ftp-2 (21):              ${SUBNET}.${IPS[19]} (backup:123456)
EOF

echo "[+] GOTOWE! Uruchomiono 20 losowych kontenerów w sieci ${SUBNET}.0/24."
echo "[+] Ściągawka z adresami IP zapisana w: $ANSWERS_FILE"
