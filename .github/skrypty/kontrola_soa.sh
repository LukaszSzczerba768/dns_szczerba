#!/usr/bin/env bash
# Kontrola numeru seryjnego SOA: zmieniony plik strefy musi miec WIEKSZY numer seryjny.
#
# Z czym porownujemy (opis projektu, Czesc 3, pkt 5):
#   pull_request do main  -> z wersja pliku w galezi docelowej (pomijamy, gdy strefy tam nie ma),
#   push na galaz         -> z wersja sprzed pushu (pomijamy pierwszy push nowej galezi i nowa strefe),
#   tag v*.*.*, schedule  -> kontrola pomijana.
#
# Zmienne wejsciowe (ustawia przeplyw): ZDARZENIE, REF_TYPE, BASE_REF, PRZED.
# Lista stref jest odczytywana z bind-config/named.conf.local, wiec nowa strefa jest objeta kontrola
# bez zmian w tym skrypcie.
set -euo pipefail

PUSTY_SHA=0000000000000000000000000000000000000000

if [[ "$ZDARZENIE" == "schedule" ]]; then
  echo "Zdarzenie schedule - kontrola SOA pomijana."; exit 0
fi
if [[ "${REF_TYPE:-}" == "tag" ]]; then
  echo "Wypchniecie tagu Git - kontrola SOA pomijana."; exit 0
fi

case "$ZDARZENIE" in
  pull_request)
    git fetch --quiet --no-tags origin "$BASE_REF"
    BAZA="origin/$BASE_REF"
    OPIS="wersja w galezi $BASE_REF"
    ;;
  push)
    if [[ -z "${PRZED:-}" || "$PRZED" == "$PUSTY_SHA" ]]; then
      echo "Pierwszy push nowej galezi - kontrola SOA pomijana."; exit 0
    fi
    if ! git cat-file -e "${PRZED}^{commit}" 2>/dev/null; then
      echo "Commit sprzed pushu ($PRZED) jest niedostepny (np. force push) - kontrola SOA pomijana."; exit 0
    fi
    BAZA="$PRZED"
    OPIS="wersja sprzed pushu (${PRZED:0:7})"
    ;;
  *)
    echo "Zdarzenie $ZDARZENIE - kontrola SOA pomijana."; exit 0
    ;;
esac

# Numer seryjny strefy: z named-checkzone ("loaded serial N"), a gdy plik jest niepoprawny -
# z wiersza oznaczonego komentarzem "; Serial" (blad skladni wykrywa osobny test macierzy).
serial() {
  local strefa=$1 plik=$2 s
  s=$(named-checkzone "$strefa" "$plik" 2>/dev/null | sed -n 's/.*loaded serial \([0-9]\+\).*/\1/p')
  [[ -z "$s" ]] && s=$(grep -iE '^[[:space:]]*[0-9]+[[:space:]]*;[[:space:]]*serial' "$plik" | grep -oE '[0-9]+' | head -1)
  echo "${s:-0}"
}

BLAD=0
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "Porownanie z: $OPIS"
while read -r STREFA PLIK; do
  SCIEZKA="bind-config/$PLIK"
  if ! git cat-file -e "$BAZA:$SCIEZKA" 2>/dev/null; then
    echo "  $STREFA: nowa strefa (brak w $OPIS) - pominieta"
    continue
  fi
  if git diff --quiet "$BAZA" HEAD -- "$SCIEZKA"; then
    echo "  $STREFA: plik bez zmian (serial $(serial "$STREFA" "$SCIEZKA"))"
    continue
  fi
  git show "$BAZA:$SCIEZKA" > "$TMP/stara"
  STARY=$(serial "$STREFA" "$TMP/stara")
  NOWY=$(serial "$STREFA" "$SCIEZKA")
  if (( NOWY > STARY )); then
    echo "  $STREFA: plik zmieniony, serial $STARY -> $NOWY - OK"
  else
    echo "::error file=$SCIEZKA::Strefa $STREFA zmieniona, ale numer seryjny SOA nie zostal zwiekszony ($STARY -> $NOWY)"
    BLAD=1
  fi
done < <(awk '/^[[:space:]]*zone[[:space:]]/ { gsub(/"/, "", $2); z = $2 }
              /^[[:space:]]*file[[:space:]]/ { gsub(/[";]/, "", $2); n = split($2, p, "/"); print z, p[n] }' \
              bind-config/named.conf.local)

exit "$BLAD"
