# PriceCheck: shop with your phone

Customers see every price on their phone, add items as they pick them, and show a cart number at the counter. The cashier sees the list and the total, already calculated from the shop's prices. No internet is needed: everything runs on the shop laptop over the shop's own Wi-Fi.

## What you need

- **A laptop** (Windows) that stays on while the shop is open
- **Node.js** installed once on it (free, from nodejs.org, the "LTS" version)
- **Wi-Fi in the shop.** Either:
  - the laptop's own **Mobile Hotspot** (Settings → Network & internet → Mobile hotspot). No router is needed, and it works with no data bundle. A laptop hotspot only takes about 8 phones at once.
  - or **any Wi-Fi router**, even one with no internet. This is better for a busy shop.
- Optional: a **printer** for shelf labels and the door poster, and a **USB barcode scanner** for the counter

## Every day

1. Turn on the Wi-Fi (or the laptop's Mobile Hotspot).
2. Double-click **Start PriceCheck.bat**. The owner page opens. Keep the black window open all day.
3. To close the shop, close the black window.

The first time, Windows asks whether to allow Node.js on networks. Tick **Private networks** and click **Allow**, otherwise phones can't connect.

## First-time setup (owner page)

1. Log in with PIN **1234**.
2. **Settings:** set the shop name, the Wi-Fi name and password, and a **new PIN**. Click Save.
3. **Products:** add the goods and prices, or import them from Excel (save as CSV with columns `name, price, size, category, barcode`).
4. **Settings → Customer poster:** print it and stick it at the entrance. Customers scan it with their camera to join the Wi-Fi and open the shop.
5. **Shelf Labels:** print price labels for the shelves.

## At the counter

- **Counter** shows every customer's cart live. Carts that are ready to pay are highlighted and appear at the top.
- Click a cart to see the items and the total. Check the basket against the list, enter the cash received to see the change, then click **Mark as paid**.
- **+ Walk-in customer** is for people without a smartphone: type or scan their items into a new cart.
- **Sales** shows what was sold each day, and can export it to Excel.

## Changing prices and stock

On **Products**, edit any price, or flip the **Available** switch off when an item runs out. Customers' phones update immediately. Out-of-stock items can't be added, and they are not counted in any total.

## Your data

Everything is saved in `data.json` in this folder. A copy is made every day in the `backups` folder (the last 30 days are kept). You can also use **Settings → Download backup** and keep the file on a flash drive.

## Files

- `server.js`: the shop server
- `public/shop.html`: the customer phone app
- `public/admin.html`: the owner page
- `standalone/index.html`: the older single-screen price checker (no phones, no server)
