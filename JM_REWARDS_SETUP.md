# JM Essentials Rewards implementation

## Campaign rules configured

- Friend's first qualifying purchase: **5% off** using the referrer's personal code/link.
- Referrer reward: **5% coupon** after the referred order is marked **Delivered**.
- Referrer coupon validity: **90 days**.
- One referral per new customer; self-referrals are rejected.
- Cancelled or undelivered orders do not earn a referrer coupon.
- Monthly photo competition is separate from referral rewards.
- Photo entry needs customer consent for competition review. Separate explicit consent is required before JM Essentials republishes a photo in marketing.
- Facebook Page visit/like and personal Facebook sharing are optional promotional actions. The app does not claim to verify either action.

## What is implemented in this ZIP

1. JM Rewards customer panel and profile creation for the browser demonstration.
2. Personal referral codes and shareable referral URLs.
3. Referral code capture from `?ref=CODE` links.
4. 5% friend discount and 5% referrer reward logic in the demo checkout.
5. Reward coupon issuance when an administrator changes a referred order to `Delivered`.
6. 90-day coupon expiry and one-time coupon redemption in the demo.
7. Monthly photo competition entry form with image preview/compression, consent capture and submission status.
8. Admin tools for referral reporting, photo entry approval/rejection and winner selection.
9. Configurable official Facebook Page URL for an optional Page link.
10. Retained King, Queen, Princess, Youth and Kids catalogue corrections and dedicated His & Hers / Family bundle artwork from the preceding updated package.

## Important deployment limitation

This project began as a static GitHub Pages application. Its original catalogue and orders use browser `localStorage`, which is isolated to one browser/device. The included browser implementation is therefore a functional **single-browser demonstration**, not a production multi-customer referral service. A referral link opened on another person's device cannot reliably look up the referrer's code from that person's local storage. Browser storage is also not a secure place for customer records or unmoderated photo uploads.

For live automatic referrals across different customers/devices, configure Supabase:

1. Create a Supabase project.
2. Enable Supabase Auth and configure the required sign-in method.
3. Run `supabase/jm_rewards_schema.sql` in the Supabase SQL Editor.
4. Set an administrator's Supabase Auth `app_metadata.role` to `admin` using a trusted server/admin process. Do not use editable user metadata for admin roles.
5. Connect the storefront to Supabase Auth and the database. Replace the demo `localStorage` profile/referral/order calls with authenticated Supabase reads and RPC calls:
   - Create/retrieve `jm_profiles` after sign-in.
   - Resolve `?ref=CODE` against `jm_profiles.referral_code`.
   - Create the order in `jm_orders` and call `jm_attach_referral(order_id, code)` before order processing.
   - Call `jm_redeem_coupon(order_id, code)` for earned coupons.
   - Update order status only through an admin-authorised server process. The database trigger automatically issues the 5% referrer coupon on `Delivered`.
   - Upload competition photos to the private `jm-contest-photos` bucket under `<auth.uid()>/<filename>` and insert the corresponding `jm_photo_entries` row.
6. Add the actual official JM Essentials Facebook Page URL in the admin rewards panel.
7. Test with two separate customer accounts/devices: one referrer and one referred customer. Verify discount, delivery trigger, coupon expiry, coupon single-use, cancelled orders and photo privacy.

The Supabase SQL is a backend foundation and is not connected to this static ZIP because no Supabase project URL, anon key, authentication configuration or live order backend was supplied. Never put a Supabase service-role key in browser JavaScript.

## Facebook and photo competition

The Facebook share button opens the Facebook sharing flow for the campaign/referral URL. The customer must attach their own product photo manually in Facebook. The website cannot confirm that a post was published to a personal timeline or that a user liked/followed a Facebook Page. The photo competition is managed independently inside JM Rewards. Use voluntary prompts rather than making personal-timeline sharing or Page likes a condition of receiving a referral discount.

## Before launch

- Replace the demo admin passcode with secure authentication and role-based authorisation.
- Connect the Supabase backend described above.
- Set the actual Facebook Page URL.
- Publish clear competition dates, eligibility, prize, judging criteria and winner announcement terms.
- Publish privacy and photo-retention terms, and obtain separate marketing-use consent.
- Confirm discount margins, consumer terms and applicable tax treatment.
