# JM ESSENTIALS — GitHub Pages Storefront Demo

A mobile-first static e-commerce and business-management prototype for the JM ESSENTIALS Zimbabwean underwear manufacturing and online retail concept.

## Run locally
Open `index.html` in a browser. For best results, use a local static server (for example `python -m http.server 8000`) and visit `http://localhost:8000`.

## Publish with GitHub Pages
1. Create a GitHub repository.
2. Upload the contents of this folder (keep `index.html` and `assets/` at the repository root).
3. In repository Settings → Pages, choose Deploy from a branch, select `main` and `/ (root)`.
4. Save and wait for the Pages URL.

## Demo admin access
Click **Admin** and enter `JM2026`.

## Included
- Customer catalogue for men, women, youth and kids.
- Product detail, size/colour selection, cart and family bundles.
- Admin product creation/editing/deletion, image upload, stock, individual discounts and bulk price updates.
- Store-wide percentage promotions.
- Configurable delivery tariff, handling charges, VAT and minimum order thresholds.
- Zimbabwe town/city reference list and interactive map.
- Road-distance lookup through the public OSRM demo service, with a distance estimate fallback.
- Cash on Delivery checkout and local order management.
- JSON export/import backup.

## Important production limitations
This is a front-end demonstration, not a production-ready commerce backend. Data is stored in the visitor's browser using localStorage; it is not shared between customers, devices or administrators. Admin access is a demo passcode in client-side code and is NOT secure. Product image uploads are limited by browser storage quotas. Orders are not transmitted to the business. No live SMS/WhatsApp notification, payment gateway, dispatch integration or guaranteed route service is connected.

Before taking real orders, connect a secure backend (for example Supabase with Row Level Security and server-side functions), secure administrator authentication, persistent image storage, verified routing/geocoding, notification provider, and an order-management workflow. Confirm Zimbabwe tax, consumer, privacy, packaging and delivery requirements with relevant professionals/authorities. The default 15% VAT field is a configurable placeholder and must be checked against the legally applicable rate and tax base before launch.

## Delivery calculation in this demo
- Origin: Harare CBD reference point.
- Default delivery rate: USD 1.80 for each 15 km band (rounded up).
- Harare handling: USD 1.50.
- Default Harare merchandise minimum: USD 10, excluding VAT and handling.
- Default outside-Harare merchandise minimum: strictly greater than USD 50, excluding VAT and handling.
- Town/city reference coordinates determine the tariff basis, not the customer's precise home location.
- Routing attempts to use OSRM road distance. If unavailable, it falls back to an approximate straight-line estimate with a road-detour factor.

## Collection catalogue and artwork

The storefront separates the catalogue into these customer-facing collections:

- **Men** — King Collection (men's boxer briefs only)
- **Women** — Queen Collection (women's underwear only)
- **Princess** — Princess Collection (young ladies)
- **Youth** — Youth Collection (boys' boxer briefs)
- **Kids** — children's underwear, with girls' and boys' styles

The collection cards and product defaults use the corresponding artwork in `assets/`. Bundle artwork is mapped separately: `his-hers-bundle.png` for **His & Hers Comfort Bundle**, and `family-essentials-bundle.png` for **Family Essentials Bundle**. The family bundle visual brings together the five supplied collection artworks.

On startup, the app migrates the known demo product and bundle IDs to the corrected category and image assignments while retaining their existing prices, stock quantities, orders, and other locally stored custom records. The original JM ESSENTIALS logo assets are retained unchanged.

## JM Rewards and monthly photo competition

This version adds a 5% friend discount, a 5% referrer coupon issued only after a referred order is marked Delivered, 90-day coupon expiry, customer referral links, a monthly photo-entry workflow, and an admin review/winner screen. See `JM_REWARDS_SETUP.md` for the campaign rules, limitations and live-backend setup. The Supabase schema foundation is in `supabase/jm_rewards_schema.sql`.

**Important:** The current GitHub Pages implementation is a browser-local demonstration. For live multi-customer tracking across devices, run the Supabase schema and connect Supabase Auth/database/RPCs as described in `JM_REWARDS_SETUP.md`. Do not deploy the localStorage demo as a production referral or customer-data system.
