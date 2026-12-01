#!/usr/bin/env bash
# Instala en la imagen de prueba las herramientas que el chequeo sabe leer
set -e
if command -v apt-get >/dev/null; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -q
  apt-get install -y -q --no-install-recommends iproute2 iptables nftables ufw openssh-server procps python3 openssl findutils cron util-linux curl ca-certificates
  apt-get clean
else
  dnf install -y -q iproute iptables-nft nftables openssh-server procps-ng python3 openssl findutils cronie util-linux passwd shadow-utils
  dnf clean all
fi
