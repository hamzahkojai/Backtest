# Backtest Gold

Replay & backtest GOLD (XAUUSD / GOLDmicro) guna data CSV dari MT4/MT5. Satu fail `index.html`, jalan sebagai PWA dan APK (TWA via PWABuilder).

**Install app:** buka https://hamzahkojai.github.io/Backtest/ dalam Chrome → tekan Install. App penuh skrin, offline, update sendiri setiap kali repo ni dikemaskini.

## Ciri utama
- Replay candle demi candle, M1 → D1, speed 1x–500x, undur (‹ / −10) dengan trade ikut sekali
- Akaun backtest: modal $1–$10k+, leverage, margin, stop out, komisen
- Market / Limit / Stop, lot tetap atau risk %, SL/TP, tarik garis SL/TP atas chart, BE, close ½ / semua / untung / rugi
- Beza harian auto (|High 09:15 − High 10:15|, masa server) — keluar lepas candle 10:15 tutup, 3 mode
- Tag setup setiap trade + stats ikut tag
- Separator hari, EMA, garis level, pemilih tarikh
- Stats: winrate, PF, expectancy, R, max DD, ikut arah / jam / hari / bulan / tag, export CSV
- Tema: Glass (default), Apple, Magic

## Deploy
GitHub Pages (branch `gh-pages`, root). Setiap push ke `main` dicerminkan ke `gh-pages`.

APK hanya perlu dibuat semula kalau tukar icon/nama. Guna `signing.keystore` yang sama (jangan commit keystore ke repo ni).

## Format CSV
`2024.01.02,01:00,2062.92,2065.10,2060.00,2063.40,1234` — MT4 History Center (F2) → Export. MT5 bertab dengan header `<DATE> <TIME>` pun boleh.

## APK (auto build)
Setiap push ke `main`, GitHub Actions build APK dan letak dalam Releases.
Download terus: https://github.com/hamzahkojai/Backtest/releases/latest/download/BacktestGold.apk

Sekali je setup — Settings → Secrets and variables → Actions → New repository secret:
| Nama | Isi |
|---|---|
| `KEYSTORE_B64` | isi fail KEYSTORE_B64.txt (keystore Gold Replay dalam base64) |
| `KEYSTORE_PASSWORD` | Key store password dari signing-key-info.txt |
| `KEY_ALIAS` | `my-key-alias` |
| `KEY_PASSWORD` | Key password dari signing-key-info.txt |

Tanpa secret, Actions masih build `BacktestGold-test.apk` (debug key — link bar akan nampak).

## Data GoldFeed auto (dari laptop MT5)
EA `GoldFeed.mq5` tulis `GOLDmicro_M15_ohlc.csv`, `GOLDmicro_news.csv`, `GOLDmicro_feed.json` dalam `MQL5\Files`.
Folder `goldfeed-sync/` hantar fail-fail tu (dimampatkan .gz) ke branch `data` setiap jam — satu commit je, repo tak membengkak.
App tarik dari `https://raw.githubusercontent.com/hamzahkojai/Backtest/data/` bila dibuka.

Pasang kat laptop (sekali):
1. Buat token: https://github.com/settings/personal-access-tokens/new → Repository access: Only select repositories → **Backtest** → Permissions → Repository → **Contents: Read and write** → Generate.
2. Download https://hamzahkojai.github.io/Backtest/GoldFeedSync.zip, extract ke `C:\GoldFeedSync`, klik dua kali `SETUP.bat`, paste token.
3. Siap. Log dalam `goldsync.log`. Hantar manual: `HANTAR-SEKARANG.bat`.
