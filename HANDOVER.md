# HANDOVER — Backtest Gold

**Untuk:** projek Kiraan Gold (Claude yang sambung kerja app ni)
**Daripada:** projek "App BACKTEST"
**Tarikh:** 1 Jan 2027 · **Versi app:** v18.1
**Pemilik:** Hamzah (GitHub `hamzahkojai`)

---

## 1. Apa app ni

Backtest Gold ialah app replay/backtest GOLD M15 peribadi Hamzah, macam StrategyTune atau Bar Replay TradingView. Dia replay candle satu-satu, boleh BUY/SELL dengan SL/TP dalam akaun backtest yang realistik (modal, leverage, margin, stop out, komisen), dan keluarkan stats.

- Guna di phone Samsung S23 Ultra, sebagai **PWA yang di-install terus dari Chrome** (standalone, tiada link bar).
- Data datang **automatik dari laptop MT5 Hamzah** (EA GoldFeed). Tak payah upload CSV lagi.
- Semua trade dan sesi disimpan dalam phone sahaja (localStorage + IndexedDB). Tiada server.

## 2. Link & repo

| Benda | Link |
|---|---|
| App (PWA) | https://hamzahkojai.github.io/Backtest/ |
| Repo | https://github.com/hamzahkojai/Backtest (public) |
| Script laptop | https://hamzahkojai.github.io/Backtest/GoldFeedSync.zip |
| Data GoldFeed | https://raw.githubusercontent.com/hamzahkojai/Backtest/data/ |

Branch:
- `main` ialah kod. Edit di sini sahaja.
- `gh-pages` dijana oleh workflow. **Jangan edit tangan.**
- `data` diisi oleh laptop setiap jam (satu commit tanpa parent, force-push). **Jangan sentuh.**

## 3. Fail dalam repo (`main`)

| Fail | Guna |
|---|---|
| `index.html` | **Seluruh app** dalam satu fail (HTML + CSS + JS), ~1400 baris / 131 KB |
| `sw.js` | Service worker (cache offline + update) |
| `manifest.webmanifest` | PWA: nama "Backtest Gold", standalone, ikon any + maskable |
| `lightweight-charts.js` | TradingView Lightweight Charts **4.2.0**, disimpan dalam repo (Apache-2.0) |
| `icon-*.png` | Ikon fluffy "BACKTEST GOLD" (192/512 + maskable) |
| `goldfeed-sync/` | Script laptop: `GoldFeedSync.ps1`, `SETUP.bat`, `HANTAR-SEKARANG.bat`, `run-hidden.vbs` |
| `.github/workflows/pages.yml` | "Publish app": setiap push ke `main`, salin fail app ke `gh-pages` dan bina `GoldFeedSync.zip` |
| `.github/workflows/apk.yml` | "Build APK" (manual sahaja, **legasi**, jangan guna) |
| `android/`, `assetlinks.json`, `.well-known/`, `netlify.toml`, `_redirects`, `_headers` | **Legasi** (TWA/Netlify), dah tak diguna |

## 4. Cara deploy (ikut setiap kali)

1. Edit `index.html` / `sw.js` dalam `main`.
2. **Naikkan versi di dua tempat:**
   - `sw.js` → `const C='backtestgold-v18.1'` (tukar nama cache)
   - `index.html` → `<div class="ver">Backtest Gold v18.1</div>` (ditunjuk dalam tab Lagi)
3. Push ke `main`. Workflow "Publish app" akan force-push ke `gh-pages`, lepas tu GitHub Pages deploy (lebih kurang 1 minit).
4. Semak: `git show origin/gh-pages:index.html | grep "Backtest Gold v"`.

Update sampai ke phone sendiri. Sejak v18.1, SW ambil `index.html` dengan `cache:'no-cache'` (tak kena cache 10 minit GitHub Pages), dan page akan reload sekali bila SW baru ambil alih (`controllerchange`, dikawal oleh flag `sessionStorage.swReload`). Kalau ada masalah update, minta Hamzah tutup app (swipe dari recent apps) dan buka balik.

Fail baru yang app perlukan **mesti ditambah** dalam senarai `cp` dalam `pages.yml` dan dalam `ASSETS` dalam `sw.js`.

## 5. Seni bina `index.html`

### Struktur skrin (mobile-first, satu skrin, tanpa scroll)
Atas ke bawah:
- Header: simbol, TF (select `#tf`), harga
- Baris masa `#pt`, chip **Beza**, butang **Tarikh**
- Strip akaun: Baki / Equity / Floating / Untung / Rugi, dan Net / Margin / Free / ML
- Chart `.fig`, dengan overlay canvas `#sep` untuk separator hari, berita dan garis pilih bar. Atas chart: pil berita `#newsTag`, butang ✂ `#selBtn` dan ✎ Garis `#drawBtn`
- Baris kawalan `.ctrl`: ▶, −10, ‹, ›, +10, Esok, 09:15 (skip ke jam), kelajuan (1x–500x)
- `#selBar` (ganti `.ctrl` masa mod pilih bar)
- Bar posisi ringkas (Close semua)
- Kotak SL $ / TP $
- SELL · Lot · BUY
- Tab bawah: Order / Posisi / Stats / Log / Lagi (setiap satu buka sheet)

### Data dalam memori
- `raw` ialah candle asas, M15 dari GoldFeed: `{time, open, high, low, close}`. `time` ialah **masa server MT5 yang disimpan sebagai saat "UTC"**. Ini bukan UTC sebenar; baca macam jam server.
- `baseTf` ialah TF asas (15). `bars` ialah `raw` yang di-resample ikut TF yang dipilih. TF yang ada: M1/M5/M15/M30/H1/H4/D1 ≥ baseTf (jadi M15 ke atas untuk GoldFeed).
- `idx` ialah candle semasa dalam `bars`. Chart cuma tunjuk `bars[0..idx]`. **Tiada intai masa depan.**
- `open`, `pend`, `closed` ialah posisi terbuka, pending order dan sejarah trade.

### Enjin replay
- Chart = Bid (close). BUY masuk pada Ask = Bid + spread.
- SL/TP/pending disemak guna high/low candle. Kalau SL dan TP kena dalam candle sama, **ambil SL dulu** (kes paling teruk).
- Margin = harga × contract size × lot ÷ leverage. Order ditolak kalau free margin tak cukup. Bila margin level ≤ stop out %, posisi paling rugi ditutup pada harga tepat (macam MT4). Komisen $ per lot.
- Undur (‹ / −10): ada snapshot state (`snap()`, maksimum 5000), **simpan bilangan `closed` sahaja** (bukan salin semua trade, sebab tu punca lag dulu).
- Kelajuan: `[1,2,5,10,25,50,100,200,300,500]` bar/saat.
- Simpan: throttled `save()` ke localStorage + IDB.

### Storan
- localStorage, semua key berawalan **`bz_`** (helper `ls.get/ls.set`, nilai JSON): `sess` (sesi replay), `tags`, `curTag`, `levels`, `lots`, `lmode`, `speedX`, `skipTime`, `tzo`, `bezaMode`, `uiStyle2` (tema), `feedBase`, `feedMeta`, `feedOn`, `newsOn`, `sepOn`, `sltpOn`, `vibOn`, `autoPause`, `setupDone`, `helloSkip`, `ema1`, `ema2`.
- IndexedDB `bezareplay`, store `kv`, key `data` (candle) dan `news` (berita).
- Origin `hamzahkojai.github.io` dikongsi dengan app lain Hamzah (Kiraan dan lain-lain), jadi **kekalkan prefix `bz_`** supaya tak berlanggar.

### Ciri (v18.1)
- Replay 1x–500x, undur, "Esok" (hari seterusnya), skip ke jam (default 09:15), pemilih tarikh (tahun/bulan/kalendar/jam)
- **✂ Pilih bar** (v18), macam Bar Replay TradingView: chart tunjuk semua candle (masa depan malap, guna siri `ghost`), tap untuk letak garis biru dengan label "Re: …", seret untuk scroll, lepas tu "▶ Mula sini". Kalau ada posisi, butang jadi "Tutup & mula" (tekan kali kedua). ✕ kembali ke pandangan asal. Mod ni juga boleh dibuka dari sheet Tarikh.
- Order market/limit/stop, lot tetap atau risk %, tarik garis SL/TP/pending atas chart
- Tag setup untuk setiap trade, Stats penuh, export CSV trade, log
- Separator hari, EMA ×2, garis level (✎ Garis), berita USD atas chart
- Tema: `body.apple.glass` (Glass, default), `apple`, `magic`
- Upload CSV sendiri (MT4/MT5 export) masih ada dalam tab Lagi

## 6. Paip data GoldFeed (laptop → app)

```
MT5 (laptop) + EA GoldFeed.mq5
   └─ tulis fail dalam %APPDATA%\MetaQuotes\Terminal\BB16F565FAAA6B23A20C26C49416FF05\MQL5\Files
        GOLDmicro_M15_ohlc.csv   GOLDmicro_news.csv   GOLDmicro_feed.json
Task Scheduler "GoldFeedSync" (setiap 60 minit, tersembunyi)
   └─ C:\goldfeed-sync\GoldFeedSync.ps1
        gzip + GitHub Git Data API → branch `data` (commit tanpa parent, force)
App (phone) bila dibuka
   └─ fetch raw.githubusercontent.com/hamzahkojai/Backtest/data/meta.json
        kalau uploaded_at berubah → muat turun .gz → DecompressionStream('gzip') → guna
```

### Format fail (dari EA GoldFeed v1.10)
- `GOLDmicro_M15_ohlc.csv`: header `time,open,high,low,close,volume`, baris `2026.12.24 08:45,3651.2,...`, **masa server**. EA tambah baris setiap 15 minit.
- `GOLDmicro_news.csv`: `time,currency,importance,event,actual,forecast,previous`. USD HIGH dari kalendar MT5, sejak 2014. Refresh setiap 6 jam, termasuk jadual akan datang.
- `meta.json` (dijana oleh script), contoh:
  `{"uploaded_at":"2026-12-31T18:04:52Z","symbol":"GOLDmicro","last_bar":"2026.12.31 19:30","gmt_offset":"7200","ohlc":"GOLDmicro_M15_ohlc.csv.gz","ohlc_sha":"…","ohlc_bytes":10926200,"news":"GOLDmicro_news.csv.gz"}`
- Saiz: lebih kurang 200k candle (29 Jun 2018 sampai sekarang), CSV ~10.9 MB, gzip ~3 MB. Berita ~6,800 baris.

### Script laptop (`goldfeed-sync/`)
- `SETUP.bat` (sekali): cari folder MT5 sendiri, minta **token GitHub fine-grained** (repo Backtest sahaja, Contents: Read and write), simpan disulitkan dengan DPAPI dalam `config.json`, daftar Task Scheduler, dan hantar data kali pertama.
- `HANTAR-SEKARANG.bat`: hantar paksa (`-Force`).
- Kalau tiada perubahan (SHA256 sama), dia langkau. Log dalam `goldsync.log`, state dalam `state.json`.
- Env untuk test: `GOLDSYNC_API`, `GOLDSYNC_DIR`, `GOLDSYNC_TOKEN`.
- Status: **aktif sejak 24 Dis 2026**. Folder di laptop: `C:\goldfeed-sync` (**jangan pindah**, Task Scheduler ingat laluan tu). Laptop Windows 10 build 18362.
- Bila token luput: Hamzah buat token baru (cara sama) dan jalankan `SETUP.bat` semula. **Jangan sekali-kali minta token dalam chat.**

### Peraturan sync dalam app (`syncFeed`)
- Auto bila buka app (kalau `feedOn`), atau guna butang "Muat data GoldFeed terkini" dalam Lagi.
- **Tak ganti** data kalau Hamzah tengah guna CSV sendiri (cuma bila tekan manual).
- **Tangguh** kalau ada posisi atau pending terbuka.
- Bandingkan `meta.uploaded_at` dengan `bz_feedMeta`. Kalau sesi yang sama (`FEED_SYM='GoldFeed M15'`), sesi disambung.
- SW **tak cache** `raw.githubusercontent.com`.

### Berita atas chart
- Garis putus oren, segi tiga, dan label pil di bawah (di atas label hari).
- Pil `#newsTag` di atas: `15:30 · 6j 30m · Jobless Claims`, `candle seterusnya`, `SEKARANG · NFP`. Sembunyi kalau lebih 24 jam lagi.
- Tap pil untuk toast forecast/previous. **Actual cuma ditunjuk lepas masa replay melepasi berita** (tak mengintai).
- Nama pendek ada dalam `NEWS_SHORT` (NFP, FOMC, CPI, PPI, GDP, …).

## 7. Masa & zon waktu
- Semua masa dalam app ialah **masa server XM** (GMT+2, atau GMT+3 masa DST; Europe/Athens, DST dari Ahad terakhir Mac sampai Ahad terakhir Oktober).
- Setting "Anjak jam (+/-)" (`tzo`) anjak jam paparan dan kiraan beza.
- Malaysia = server + 6 jam (atau +5 masa DST).

## 8. Beza (chip atas chart)
- Beza = |High candle 09:15 − High candle 10:15| (masa server), hari yang sama. Chip tunjuk "Beza 10:15" (tunggu) sampai candle 10:15 tutup. **Tiada intai.**
- Data asas M15, jadi nilai ≈ (tanda ≈). Formula kanonik Hamzah guna M1.
- Mod paparan (`bezaMode`): `std` (<10 darab 10), `raw`, `norm`.
- Setiap trade simpan `beza` semasa entry, untuk analisis dalam Stats / export CSV.

## 9. Cara test (yang dah terbukti jalan)
- Serve: `python3 -m http.server 8765 -d <repo>`, lepas tu Playwright Chromium, viewport 360×780, `is_mobile`, `has_touch`, `service_workers='block'`.
- Set `localStorage bz_setupDone=true` dan `bz_feedBase` ke server data tempatan (muat turun fail dari branch `data`, serve dengan header CORS).
- Hook test (cuma pada `file:` atau `localhost`): `window.__bz = {open, closed, idx, pend, series}`. **Variable `let` tak boleh dibaca terus dari `page.evaluate`**, jadi guna `__bz`.
- Semak sintaks: ekstrak `<script>` terakhir, lepas tu `node --check`.
- Script PowerShell boleh diuji dengan `pwsh` dan server GitHub tiruan (env `GOLDSYNC_*`).

## 10. Perangkap yang dah dijumpai (jangan ulang)
- **Tap tembus:** butang yang tukar layout (contoh `#selGo` hide `#selBar` dan tunjuk `.ctrl`) **jangan guna `fast()`** (pointerdown). Event `click` akan jatuh pada butang baru di tempat sama (dulu jadi skip 09:15). Guna `onclick`.
- **`fast(id,fn)`** = handler pointerdown untuk butang yang perlu respon segera (play/step/BUY/SELL). Dia juga `blurInputs()` supaya keyboard SL/TP tutup.
- **Tambah data pada siri lain** (contoh `ghost.setData`) boleh anjak pandangan chart ke hujung. Simpan dan pulihkan `getVisibleLogicalRange()`.
- **`[hidden]`** kena dengan CSS `display:grid/flex`. Tambah `.x[hidden]{display:none}`.
- **Lag:** elak `backdrop-filter` berat pada banyak elemen, dan elak JSON snapshot semua trade.
- **GitHub Pages** cache `max-age=600`. Dah diatasi dalam SW v18.1.
- Chart lib dibundle dalam repo. Logo TradingView (attribution) di kiri bawah **jangan dibuang**.
- Label atas chart kena elak bertindih dengan `.chipr` (✂ + Garis di kanan atas) dan `#newsTag` (kiri atas, `max-width: calc(100% - 200px)`).

## 11. Gaya kerja dengan Hamzah
- Bahasa Melayu santai / Manglish ("bro", "aku"). Jawapan pendek dan terus. Dia guna phone.
- **Buat terus** (edit, push, deploy). Jangan bagi dia senarai langkah teknikal kalau boleh buat sendiri.
- **Tak suka Netlify** dan link bar TWA. App kena jadi PWA dari GitHub Pages, install dari Chrome.
- Jangan minta password / token / keystore dalam chat. Token dimasukkan sendiri dalam tetingkap `SETUP.bat`.
- Sebelum cadang servis "percuma", semak halaman harga dulu.
- Jangan ulang amaran backtest lama bila dia bawa idea baru.
- Repo Backtest **public**, jadi data harga/berita dalam branch `data` boleh dilihat orang. Dia tahu dan OK.

## 12. Belum siap / idea seterusnya
- **Backtest auto teknik Beza:** tunggu Hamzah bagi rule (arah NAIK/TURUN ikut beza, masa entry, SL/TP, masa tutup). Lepas tu boleh buat runner yang jalan atas semua hari dan keluarkan stats.
- Integrasi dengan Kiraan Gold (contoh buka Backtest pada tarikh "follow" dari Kiraan). Ikut apa Hamzah nak.
- Pilihan: mod M1 kalau EA GoldFeed export M1 (beza lebih tepat).

## 13. Legasi (jangan hidupkan balik tanpa diminta)
- Netlify `ujikajigold.netlify.app` (Beza Replay / Gold Replay lama).
- APK TWA via PWABuilder / workflow "Build APK" / folder `android/` / `assetlinks.json`: semua ditinggalkan sebab masalah link bar. Fail keystore ada pada Hamzah, **jangan minta passwordnya**.
