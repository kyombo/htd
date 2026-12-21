# BetHub for iPhone

SwiftUI iPhone app (iOS 16+). Your betting sites inside one app, with money tracking, limits,
AI stakes, a Live watch tab (watch live games inside the app + Telegram risk alerts) and an
attractive login.

## Get the .ipa from GitHub (no Mac needed)
1. Create a new GitHub repository and upload everything in this folder (keep the hidden
   `.github` folder, `project.yml` and the `BetHub` folder).
2. Open the **Actions** tab. The **Build unsigned IPA** workflow runs on every push
   (or press **Run workflow**). It takes about 5 minutes.
3. Open the finished run, download the artifact **BetHub-unsigned-ipa**, unzip it: `BetHub-unsigned.ipa`.

## Install on your iPhone
The IPA is unsigned. Sign and install it with your own Apple ID using
**Sideloadly** or **AltStore** (free Apple IDs work, the app must be refreshed every 7 days),
or sign it with a paid Apple Developer account.

## What is inside
- Login / create account (PBKDF2 hashed passwords, each user has separate data)
- Home: today / month totals, budget and daily-limit bars, quick log (stake / win), per-site table
- Bets history by month, swipe to delete, CSV export
- Sites: betPawa, Fortebet, 1xBet and live TV sites open in-app and stay open; add or delete any site
- Live: Watch here + Add stream site (SelectSport or any site), watched bets, win-chance estimate, Telegram alerts
- Stakes: quarter-Kelly suggestion and a comparison of Flat, Fixed %, Kelly, Martingale, D'Alembert, Fibonacci
- Settings: limits, bankroll, Telegram bot

## AI picks
Open a betting site and tap **Send matches to AI picks** or **Analyse all tabs**. Predictions need a free football-data.org token.

## Not in the iPhone version
Claude AI picks, News to bets, in-play predictions and automatic reading of scores or Cash out.
