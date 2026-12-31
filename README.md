# Ledger FX — Forex Trading Journal

A single-page forex trading journal: log trades, tag strategies, write review notes, attach chart screenshots, import broker history (MT4/MT5/cTrader CSV or XLSX, or a screenshot of the trade history) and see dashboard statistics (win rate, profit factor, expectancy, R-multiples, drawdown, equity curve).

Everything is in `index.html`. Open it in a browser or host it on any static host (GitHub Pages, Vercel, Netlify). No build step.

## Where the data lives

**Cloud (Supabase).** When `SUPABASE_URL` and `SUPABASE_KEY` are filled in near the top of the cloud-sync section of `index.html`, the journal asks you to sign in and then saves journals, trades, strategies and review notes to Supabase tables, and screenshots to a private Supabase Storage bucket. Changes are saved automatically a moment after you make them; the sidebar shows whether everything is saved. Open the journal on any device and sign in to see the same data.

**This browser only.** With the two values left empty (or if you pick "Use offline on this device instead" on the sign-in screen) it works exactly like the original version and keeps everything in the browser's localStorage.

Theme and sidebar preferences always stay in the browser.

### Moving existing data into the cloud

The first time you sign in on a browser that already has journal data saved, the journal shows what it found (journals, trades, strategies, notes, screenshots) and offers to copy it into your account. Nothing is deleted from the browser, and items already in the cloud are not duplicated. If you skip it, the sidebar keeps a "Copy data saved in this browser" link. "Export backup" still works in both modes and includes screenshots.

## Supabase setup

This copy is wired to the Supabase project `tjtvgpamhlfgzjtxegny` (eu-west-1), where the migration below has already been applied.

1. Run `supabase/migrations/20261214000000_ledger_fx_init.sql` in the project (SQL editor or `supabase db push`). It creates:
   - `fxj_journals`, `fxj_strategies`, `fxj_trades`, `fxj_review_notes`, `fxj_screenshots`
   - Row Level Security on every table: a signed-in user can only read and write their own rows
   - a private `fxj-screenshots` bucket where each user can only touch files under their own folder
2. In **Authentication → Users**, add your user with email and password (tick auto-confirm). The journal has no sign-up screen.
3. In **Authentication → Sign In / Providers**, turn off "Allow new users to sign up" so nobody else can create an account with the public key.
4. Put the project URL and its **publishable** (or legacy anon) key in `index.html`. Never put the `service_role` / secret key in this file.

## Importing from a screenshot

On **Add trade**, open **Import broker history** and paste a screenshot of your broker's trade history (Ctrl+V / ⌘V), drag it in, or choose an image (PNG, JPG, WEBP and most other image types). The picture is read in your browser with [Tesseract.js](https://github.com/naptha/tesseract.js), so no API key, account or paid service is needed; the reader (a few MB) downloads from the jsDelivr CDN the first time and is cached after that. Nothing about the picture is sent anywhere.

- Rows are matched to the column headings in the picture (Ticket, Open/Close time, Open/Close price, Side or Type, Symbol, Volume, Profit, Commission, Swap). If no headings are in view, each line is read by its shape, which is less reliable.
- Every row is checked against itself: for forex pairs, gold and silver the journal works out the P&L from the prices and lot size. A dropped decimal point or digit is corrected that way, a missing lot size is worked out from the P&L, and anything that still does not match is highlighted.
- You get an editable table to fix values and untick rows before anything is saved. The ticket number goes into the trade's notes.
- Each trade is imported once. Rows that match a trade already in the journal (imported or typed by hand, using the same rule as the trade log's double-entry check, dated by open or close time) are left out, and so are repeats inside one screenshot or across screenshots pasted together. Rows with the same ticket but a different close price and P&L are kept as separate trades (partial closes); a different ticket number always means a different trade.
- Losses shown in red without a minus sign are read as negative.

## Notes

- Sync is "last save wins". If you edit on two devices at once, press **Refresh** in the sidebar before editing on the second one.
- Screenshot links are signed and last a week; reload the page to renew them.
