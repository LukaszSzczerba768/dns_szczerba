#!/usr/bin/env bash
# Test po wdrozeniu serwera DNS (wspolne kryteria testow):
#   A   www.szczerba.lan        -> adres PROD
#   PTR adresu PROD             -> prod.szczerba.lan.
#   SOA szczerba.lan (serial)   -> numer z pliku strefy w obrazie, ktory mial zostac wdrozony
# Zmienne: SERWER (adres testowanego serwera), IP_PROD, OBRAZ, TAG.
set -euo pipefail
: "${SERWER:?}" "${IP_PROD:?}" "${OBRAZ:?}" "${TAG:?}"

OCZEKIWANY_SERIAL=$(docker run --rm "$OBRAZ:$TAG" named-checkzone szczerba.lan /etc/bind/db.szczerba.lan \
  | sed -n 's/.*loaded serial \([0-9]\+\).*/\1/p')
OCZEKIWANY_PTR="prod.szczerba.lan."
echo "Serwer: $SERWER | obraz: $OBRAZ:$TAG | oczekiwany serial: $OCZEKIWANY_SERIAL"

for PROBA in $(seq 1 10); do
  A=$(dig @"$SERWER" www.szczerba.lan A +short +time=2 +tries=1 || true)
  PTR=$(dig @"$SERWER" -x "$IP_PROD" +short +time=2 +tries=1 || true)
  SERIAL=$(dig @"$SERWER" szczerba.lan SOA +short +time=2 +tries=1 | awk '{print $3}' || true)
  echo "Proba $PROBA: A www.szczerba.lan = '${A}' (oczekiwany $IP_PROD) | PTR $IP_PROD = '${PTR}' (oczekiwany $OCZEKIWANY_PTR) | SOA serial = '${SERIAL}' (oczekiwany $OCZEKIWANY_SERIAL)"
  if [[ "$A" == "$IP_PROD" && "$PTR" == "$OCZEKIWANY_PTR" && "$SERIAL" == "$OCZEKIWANY_SERIAL" ]]; then
    echo "TEST OK: serwer $SERWER odpowiada zgodnie z kryteriami, dziala strefa z obrazu $TAG."
    exit 0
  fi
  sleep 3
done
echo "::error::Test po wdrozeniu nie powiodl sie na $SERWER"
exit 1
