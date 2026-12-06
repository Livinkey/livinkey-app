# Livinkey update (December 2026)

## What changed

### 1. Admin web: tables, actions, responsiveness
* Tenants page rebuilt: header, a separate filter bar (search / PG / pending docs / export) and **6 grouped columns**
  (Tenant · Stay · Rent & deposit · Status · App · Actions) instead of 16. On phones every tenant is a card.
* Row actions are now **tinted icon buttons by meaning** (blue view, amber edit, green documents, purple security,
  orange block, red delete) with the rare ones in a "more" menu. `LKUI.actions([...])` builds them.
* Every other table in the admin (bills, maintenance, guests, ...) is compacted automatically: rows with 3+ icon
  buttons keep two visible and move the rest into the same "more" menu (`LKUI.compactActions`). Existing click handlers are untouched.
* Tenants CSV export is generated from the data (all columns), not from the grouped cells.

### 2. Cash payment code
* The tenant is now told to give the code to the Livinkey staff member collecting the cash (WhatsApp, SMS, e-mail).
  The generic "never share this code" wording is no longer used for cash.
* Optional approved WhatsApp template: `BIGTOS_CASH_OTP_TEMPLATE`  ({{1}} code, {{2}} amount, {{3}} minutes), e.g.
  "Your Livinkey cash payment code is {{1}}. Give it only to the Livinkey staff member collecting your cash payment of {{2}}. Valid for {{3}} minutes."
  Without it the message goes through `BIGTOS_CUSTOM_TEMPLATE`, then free text, so it works immediately.
* Admin screen explains: take the cash first, then ask for the code.

### 3. Phone first, e-mail only as a fallback
* One message per event goes to the phone (WhatsApp, then SMS). E-mail is sent only if the phone route fails
  (no number / not on WhatsApp / provider rejects / delivery proven failed).
* Removed `MESSAGING_EMAIL_COPY`; `MESSAGING_UNVERIFIED_ACTION` now defaults to `none`.
* The notifications page label now says so.

### 4. Maintenance: max 3 per service type per date
* `MAINTENANCE_SLOT_LIMIT=3`, `MAINTENANCE_SLOT_SCOPE=global|pg` (`global` = one pool for all PGs).
* Server: lock + re-count at submit time (two tenants cannot both take the last slot), duplicate / past-date checks,
  `409 SLOT_FULL` with suggested dates. New `GET /api/maintenance/availability?issue_type=...`.
* App: full dates are greyed out in the date picker, a 14-day strip shows Open / 1 left / Full, and the list refreshes when the service type changes.

### 5. Receipts (admin)
* New page **Receipts** (permission module `receipts`): list, search, filters, totals; live-preview editor;
  fetch from a tenant, a bill or a payment, or type it in; download PDF; send by WhatsApp (SMS link fallback), e-mail only as fallback; copy link / open in your own WhatsApp.
* "Booking amount was already received earlier" switch: ON = booking is left out of the Total and counted as Received
  (matches the sample: Total 18,500 / Received 4,000 / Balance 14,500). OFF = booking is an ordinary line.
* Receipt settings: address, footer line, terms, signatory label, drawn/uploaded signature, next receipt number.
* PDFs are produced with a built-in writer (no new npm packages). Receipt links are signed and expire after 30 days (`RECEIPT_LINK_DAYS`).

### 6. Stories
* Admin page **Stories** (permission module `stories`): text (fonts, backgrounds/gradients, colours, alignment, emoji),
  photo, video (max 30 s / 40 MB), audience (all / selected PGs), live phone preview, views per story, who viewed, delete.
* Tenant app: round story icon next to the bell (green ring + count = unwatched, grey = watched), full-screen viewer with progress bars,
  tap to skip, hold to pause, swipe down to close, re-watch until expiry (24 h), push notification on every new story.
* Media of expired stories is removed hourly.

## Deploy
1. Backend: `npm install` (no new packages), deploy, restart. New tables are created automatically on start
   (`receipts`, `receipt_settings`, `receipt_sends`, `stories`, `story_views`).
2. Add the new env values from `.env.example` (`MAINTENANCE_SLOT_*`, `BIGTOS_CASH_OTP_TEMPLATE`, optional `STORY_HOURS`, `RECEIPT_LINK_DAYS`).
   Your real credentials stay as they are.
3. Admin web: upload `livinkey_admin/frontend`.
4. Give sub-admins the new **Receipts** and **Stories** permissions on the Admins page (super admins have them already).
5. App: `flutter pub get` (adds `video_player`, `google_fonts`), then build. iOS: nothing extra; Android: INTERNET is already used.
6. Cloudinary must allow video uploads for stories.

Not tested on real devices or against your live database here: please try one story, one receipt and one maintenance booking on staging first.
