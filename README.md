# Serwer DNS firmy SzczerbaNet (repozytorium `dns_szczerba`)

[![DNS CI/CD (main)](https://github.com/LukaszSzczerba768/dns_szczerba/actions/workflows/dns.yml/badge.svg?branch=main)](https://github.com/LukaszSzczerba768/dns_szczerba/actions/workflows/dns.yml?query=branch%3Amain)
[![Ręczne wdrożenie](https://github.com/LukaszSzczerba768/dns_szczerba/actions/workflows/reczne_wdrozenie.yml/badge.svg)](https://github.com/LukaszSzczerba768/dns_szczerba/actions/workflows/reczne_wdrozenie.yml)
[![Wydanie](https://img.shields.io/github/v/release/LukaszSzczerba768/dns_szczerba)](https://github.com/LukaszSzczerba768/dns_szczerba/releases)

Autorytatywny serwer DNS (BIND 9) w kontenerze Docker dla strefy `szczerba.lan` oraz
strefy odwrotnej `56.168.192.in-addr.arpa`. Przepływy GitHub Actions są częścią
projektu do samodzielnego wykonania.

## Zawartość

| Plik / katalog | Przeznaczenie |
|---|---|
| `Dockerfile` | Obraz serwera BIND (Debian stable-slim + bind9 + narzędzia dig) |
| `bind-config/named.conf*` | Konfiguracja BIND (serwer autorytatywny, bez rekurencji) |
| `bind-config/db.szczerba.lan` | Strefa wewnętrzna (rekordy A) |
| `bind-config/db.56.168.192` | Strefa odwrotna (rekordy PTR) |
| `docker-compose.yml` | Uruchomienie kontenera na TEST/PROD (obraz i tag ze zmiennych `OBRAZ` i `TAG`) |
| `.dockerignore` | Pliki pomijane przy budowaniu obrazu |

## Zasady pracy ze strefami

- Przy **każdej** zmianie pliku strefy należy zwiększyć numer seryjny SOA (format
  `RRRRMMDDNN`). Przepływ CI ma wykrywać zmianę strefy bez zwiększenia numeru (Część 3, pkt 4).
- Czasy TTL są celowo krótkie, aby zmiany szybko docierały do klientów przez AdGuard Home.
- Strefa odwrotna zawiera **jeden** rekord PTR na adres, wskazujący nazwę kanoniczną serwera
  (`prod`, `test`, `jenkins`, `agent`, `agh`, `gitlab`). Nazwy pomocnicze wskazujące ten sam adres
  (`ns1`, `www`, `www-test`) nie mają własnych rekordów PTR.

## Testy lokalne (np. na AGENT lub TEST z zainstalowanym Dockerem)

```bash
docker build -t dns-test .
docker run --rm dns-test named-checkconf /etc/bind/named.conf
docker run --rm dns-test named-checkzone szczerba.lan /etc/bind/db.szczerba.lan
docker run --rm dns-test named-checkzone 56.168.192.in-addr.arpa /etc/bind/db.56.168.192
```

Test działającego serwera (np. po wdrożeniu na TEST):

```bash
dig @127.0.0.1 www.szczerba.lan +short          # oczekiwany adres PROD
dig @127.0.0.1 -x 192.168.56.14 +short               # oczekiwana nazwa prod.szczerba.lan.
dig @127.0.0.1 szczerba.lan SOA +short          # trzecie pole = numer seryjny strefy
```

Numer seryjny SOA pozwala sprawdzić, że serwer działa z właściwą wersją strefy. Wartość
oczekiwaną można odczytać z pliku strefy w obrazie, który miał zostać wdrożony, np.:

```bash
docker run --rm "$OBRAZ:$TAG" named-checkzone szczerba.lan /etc/bind/db.szczerba.lan
# wynik zawiera: "loaded serial <numer>"
```

Jeżeli na serwerze nie ma polecenia `dig`, można użyć narzędzi z obrazu, np.
`docker exec serwer-dns dig @127.0.0.1 www.szczerba.lan +short`.

## Wdrożenie (kontrakt dla przepływu)

```bash
OBRAZ=login_docker_hub/dns_szczerba TAG=b57-1a2b3c4 docker compose pull
OBRAZ=login_docker_hub/dns_szczerba TAG=b57-1a2b3c4 docker compose up -d
```

Zmienne `OBRAZ` i `TAG` są wymagane - brak któregokolwiek przerywa polecenie. Dzięki temu na
TEST i PROD zawsze trafia jawnie wskazany, przetestowany obraz.

## Do wykonania samodzielnie (nie ma w tym repozytorium)

- przepływy w katalogu `.github/workflows/` (CI, CD, wycofanie zmian) - Część 3 projektu.
