<p align="center">
  <img src="docs/screenshots/icon-customer.png" width="96" alt="PriceCheck icon">
  &nbsp;&nbsp;
  <img src="docs/screenshots/icon-admin.png" width="96" alt="Shop Admin icon">
</p>

<h1 align="center">PriceCheck</h1>

<p align="center"><b>An offline shopping-cart system for small supermarkets.</b><br>
Customers add items on their own phones; the cashier sees every cart and its total live.<br>
No internet, no cloud, no monthly server bill: the owner's Android phone <i>is</i> the server.</p>

<p align="center">
  <img src="docs/screenshots/shop.png" width="230" alt="Customer app: product list with prices and a running total">
  <img src="docs/screenshots/ready.png" width="230" alt="Customer app: ready to pay, showing cart number">
  <img src="docs/screenshots/counter.png" width="230" alt="Shop Admin: counter screen with a cart ready to pay">
</p>

---

## The problem

In many small supermarkets in Ghana, shelves have no price tags. Customers have to ask
the price of almost everything, staff are interrupted all day, and at the counter the
cashier adds every item up again by hand. It's slow, and mistakes lead to arguments.

Internet in these shops is often unreliable or expensive, so a cloud app is not the answer.

## The solution

Two Flutter apps that talk over the shop's own Wi‑Fi hotspot, with no internet at all:

| | **Shop Admin** (owner) | **PriceCheck** (customer) |
|---|---|---|
| Runs on | The owner's Android phone | Customers' Android phones, or any phone's browser |
| Does | Hosts the shop: products, prices, stock, carts, sales | Browse prices, build a cart, tap *I'm ready to pay* |

1. The owner turns on the phone's hotspot and opens **Shop Admin**.
2. A customer joins the hotspot and opens **PriceCheck** (it finds the shop by itself),
   or scans the QR poster at the door to shop in the browser, with nothing to install.
3. The customer adds items; the total is calculated from the shop's current prices.
4. At the counter the cart is already on the owner's screen. The cashier checks the basket,
   types the cash received, sees the change, and taps **Mark as paid**.

## Features

- **Live carts:** every customer's cart and total appears on the counter screen in real time
- **Price control:** change a price once and every phone updates; switch items in or out of stock
- **Walk-in customers:** the cashier builds a cart for customers without a smartphone
- **Daily sales:** totals, customers and items per day, with CSV (Excel) export
- **Shelf labels and door poster:** printable price tags and a QR poster that joins the Wi‑Fi
- **PIN lock, backups, CSV import** of the product list
- **Keeps running** in the background with the screen off (Android foreground service)

<p align="center">
  <img src="docs/screenshots/pay.png" width="230" alt="Taking payment: cash received and change">
  <img src="docs/screenshots/products.png" width="230" alt="Products with in-stock switches">
  <img src="docs/screenshots/sales.png" width="230" alt="Today's sales">
</p>

## How it works

```
 Customer phones                          Owner's phone (Shop Admin)
 ┌───────────────┐                        ┌───────────────────────────────┐
 │ PriceCheck app│ ── HTTP over hotspot ─▶│ dart:io HTTP server :8080     │
 │ or browser    │ ◀─ long-poll updates ──│ JSON store + daily backups    │
 └───────────────┘                        │ Flutter UI (counter, products)│
                                          └───────────────────────────────┘
```

- **`packages/pricecheck_core`**: shared Dart package: models, cart and price rules, the
  `dart:io` HTTP server, the client, and unit tests. Prices are always taken from the shop,
  never from the customer's phone.
- **`apps/pricecheck_admin`**: Android app that embeds the server, runs it inside a
  foreground service, and serves a no-install web shop from its assets.
- **`apps/pricecheck_customer`**: Android + web app. Discovers the shop on the local network
  (gateway address, common hotspot addresses, saved address) and receives updates by long polling.
- **`web-version/`**: the earlier Node.js version (laptop as the server) and a single-file
  offline price checker.

**Built with:** Flutter, Dart, `dart:io`, flutter_foreground_task, Node.js (web version).

## Try it

Release APKs are on the [Releases](../../releases) page. Full owner and customer instructions
are in [docs/SETUP-GUIDE.md](docs/SETUP-GUIDE.md).

```bash
# run the core tests
cd packages/pricecheck_core && dart test

# run the apps
cd apps/pricecheck_admin && flutter run
cd apps/pricecheck_customer && flutter run
```

## Status

Working on real Android phones over a phone hotspot. Next: barcode scanning with the
phone camera, receipt printing, and a pilot in a real shop.

## Author

**Saviour Fafali Ankugah**, Computer Science student at KNUST, Ghana.
