#!/usr/bin/env bash
# Lanza todas las pruebas: la lógica de la vigilancia y el chequeo en varias distros y firewalls.
# Necesita Docker. Cada contenedor tiene su propia red: las reglas de prueba no tocan el host.
set -u
cd "$(dirname "$0")"
RAIZ=$(cd .. && pwd)
DISTROS=${DISTROS:-"ubuntu:24.04 debian:12 rockylinux:9"}
total=0; malos=()

bash vigilancia.sh || malos+=("vigilancia")

for d in $DISTROS; do
  img="medico-prueba:${d//[:\/]/-}"
  echo "== preparando $d"
  docker build -q --build-arg BASE="$d" -t "$img" . >/dev/null || { malos+=("$d (build)"); continue; }
  fws="abierto iptables nft"
  [[ $d == ubuntu* || $d == debian* ]] && fws+=" ufw"
  echo "== $d / instalador de la vigilancia"
  total=$((total+1))
  docker run --rm -v "$RAIZ:/plugin:ro" "$img" bash /plugin/tests/instalador.sh || malos+=("$d/instalador")
  for fw in $fws; do
    echo "== $d / $fw"
    total=$((total+1))
    docker run --rm --cap-add NET_ADMIN --sysctl net.ipv6.conf.all.disable_ipv6=0 \
      -e FW="$fw" -v "$RAIZ:/plugin:ro" "$img" bash /plugin/tests/escenario.sh || malos+=("$d/$fw")
  done
done

echo
if [ ${#malos[@]} = 0 ]; then echo "TODO BIEN ($total escenarios + vigilancia)"; else echo "FALLAN: ${malos[*]}"; exit 1; fi
