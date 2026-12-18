# PriceCheck: phone shopping lists for a supermarket, with no internet

Customers add items on their phones as they shop. The owner's phone sees every
cart and its total live, so at the counter the cashier only checks the basket
and takes the money. Nothing uses the internet, ever.

```
 Customer phones ──Wi-Fi──►  Owner's Android phone (hotspot)
 (PriceCheck app             PriceCheck Admin app
  or the web page)           = prices, carts, sales, all stored on the phone
```

## The two apps

| App | Who | What it does |
|---|---|---|
| **Shop Admin** (`apps/pricecheck_admin`, file PriceCheck-Admin.apk) | Shop owner / cashier | Products and prices, in stock or out of stock, live customer carts, taking payment and change, daily sales, shelf labels, door poster, backups. It is also the "server" every customer phone talks to. |
| **PriceCheck** (`apps/pricecheck_customer`) | Customers | Finds the shop by itself on the Wi-Fi, search or scan products, add to cart, live total, "I'm ready to pay", shows a big cart number, then a receipt. |

Customers who don't install anything can open the shop's web page instead
(scan the QR on the door poster). The admin app serves that page too.

## Install

The finished APK files are in:

- `APKs/PriceCheck-Admin.apk`: **owner's phone**
- `APKs/PriceCheck-Customer.apk`: **customers**

Copy the APK to the phone (WhatsApp, cable, Bluetooth, flash drive) and tap
it. Android will ask to allow "Install unknown apps" from that source the first
time; allow it.

To share the customer app in the shop: send the APK on WhatsApp, or use
Android's *Quick Share / Nearby Share*. Both work without internet.

## Opening the shop each day (owner)

1. Turn on the phone's **Mobile Hotspot** (Settings → Hotspot). Mobile data can
   stay off: the shop needs no internet.
2. Open **Shop Admin** (dark green price-tag icon). The banner says *Shop is open* and shows the address.
3. Keep the phone plugged in. The app keeps running with the screen off
   (there's a "PriceCheck shop is open" notification).

The first time only:

- **Settings → Stop Android from closing the shop server**: tap it and allow. Without this some
  phones (Tecno, Infinix, Samsung, Xiaomi…) close the app after a while.
- **Settings → Shop**: set the shop name, and the hotspot name and password so
  the door poster can show a "join Wi-Fi" QR code.
- **Settings → App lock → Set PIN**: set a PIN so customers can't open the owner screens.
- **Products**: add products, or **Import from CSV (Excel)**, or load the
  samples to try it.
- **Settings → Print the door poster**: print it and stick it at the entrance.

A laptop or tablet hotspot works the same way, but a phone hotspot usually
allows only **about 8–10 phones at once**. For a busy shop, buy a cheap Wi-Fi
router (no internet plan needed) and connect the owner's phone and customers to it.

## How customers shop

1. Join the shop Wi-Fi (scan the Wi-Fi QR on the poster). If the phone says
   *"This network has no internet"*, tap **Stay connected / Keep**.
2. Open **PriceCheck** (teal shopping-bag icon). It finds the shop by itself. If it doesn't, tap
   **Scan the poster** and scan the shop QR.
3. Tap **Start shopping**, add items (search, categories or scan a barcode).
   The total updates as they go.
4. Tap **I'm ready to pay** and show the big cart number at the counter.

## At the counter (cashier)

- The **Counter** tab lists carts; *ready to pay* ones are on top.
- Tap the cart, check the basket against the list (fix quantities if needed),
  type the cash received to see the change, tap **Mark as paid**.
  The customer's phone switches to a receipt.
- **Walk-in customer**: for someone without a smartphone, the cashier makes the
  cart and adds the items (a USB/Bluetooth barcode scanner works in the search box).

## Prices and stock

- **Products** tab: tap a product to change its price, name, size, category or barcode.
- The switch on each row is **Available / Out of stock**. Out-of-stock items
  show as unavailable on customers' phones straight away and can't be added.
- A price change reaches every customer cart immediately. The shelf-label
  screen (tag icon) lists the labels that need reprinting.

## Backups

**Settings → Backup → Save a backup** saves everything (products, sales,
settings) as one file. Send it to yourself on WhatsApp or keep it on a flash
drive, at least once a week. **Restore** loads it back, for example on a new phone.
The app also keeps 30 days of automatic backups on the phone.

## For developers

```
packages/pricecheck_core   Dart: models, store (JSON file), HTTP server, client, tests
apps/pricecheck_admin      Flutter, Android: owner app + embedded server (port 8080)
apps/pricecheck_customer   Flutter, Android (+ web for testing): customer app
```

- Tests: `cd packages/pricecheck_core && dart test`
- Test server without a phone:
  `dart run bin/serve.dart data.json ../../apps/pricecheck_admin/assets/web 8080`
- Build: `flutter build apk --release` in each app folder.
- API: `GET /api/catalog`, `POST /api/carts`, `GET|PUT /api/carts/:id`,
  `GET /api/poll?since=N` (long poll), `GET /api/events` (SSE, for the web page),
  `/` serves the no-install web page.
- The customer web page lives in `apps/pricecheck_admin/assets/web/`.

## App icons

The icons and launch screens are drawn by `branding/make_icons.py`. To change them, edit and run it, copy the PNGs into each app's `branding/` folder, then run `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create` in each app.
