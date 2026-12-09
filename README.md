# Trading App (Flutter)

A simulated stock-trading app built with Flutter. It has watchlists, a live market overview driven by a mock tick feed, a Buy/Sell order ticket and a holdings view with live P&L, using these 10 NSE stocks:

`RELIANCE, TCS, INFY, HDFCBANK, ICICIBANK, SBIN, ITC, LT, BHARTIARTL, AXISBANK`

> 🎥 **Walkthrough video:** _<add your Loom / screen-recording link here>_

---

## Run it

Requires Flutter **stable** (built and tested with Flutter 3.47 / Dart 3.13).

```bash
flutter pub get
flutter run
```

No backend, API keys or extra setup are needed. The market feed is simulated inside the app.

Run the tests:

```bash
flutter test      # 67 unit + widget tests
flutter analyze   # no issues
```

### Feed / demo controls

- **Tick rate:** on the **Markets** tab, tap ⚙ (top right). Presets run from *Calm* (0.5 ticks/s per stock) to *Stress* (5/s per stock = 50/s overall) and *Extreme* (10/s per stock = 100/s overall). A slider goes up to 20/s per stock. The badge next to ⚙ shows the **actual** ticks received per second.
- **Pause** the feed from the same sheet.
- **Reset portfolio:** on **Holdings**, open ⋮ and choose *Reset portfolio*. The wallet goes back to ₹10,00,000; watchlists are kept.
- The default tick rate is the constant `MockMarketFeed.defaultTicksPerSecondPerStock` in [`lib/features/market/data/mock_market_feed.dart`](lib/features/market/data/mock_market_feed.dart).

---

## Features

| Feature | Where | Highlights |
|---|---|---|
| **1. Watchlist** | `Watchlist` tab | Multiple lists (create / rename / delete), stock picker, drag to reorder, swipe to remove with *Undo*, empty states. Everything persists. Tap a row to open the ticket. |
| **2. Live prices** | `Markets` tab | All 10 stocks with LTP, change, change %, and a green/red flash on each tick. Configurable tick rate and live throughput meter. |
| **3. Buy/Sell ticket** | Tap any row | Live LTP and order value, inline validation, balance check (Buy) and quantity-held check (Sell), confirmation screen. Wallet and order history persist. |
| **4. Holdings** | `Holdings` tab | Quantity, average cost, LTP, current value, P&L ₹ and %, all live. Sort by P&L (default, descending), symbol or current value. Summary totals on top. |
| Order history | `Orders` tab | Every executed order, newest first, with realised P&L for sells. |

---

## Architecture

The code is organised by feature, with a small layered structure inside each feature:

```
lib/
├── main.dart                     # opens storage, runs the app
├── app/                          # composition root, theme, tab shell, navigation
├── core/
│   ├── money/                    # Money (integer paise) and Percent (basis points)
│   ├── storage/                  # KeyValueStore over SharedPreferences (+ in-memory)
│   └── widgets/                  # shared UI (EmptyState)
└── features/
    ├── market/                   # mock feed, QuoteStore, Markets screen, flash widget
    ├── watchlist/                # model, repository, controller, screen, picker
    ├── trading/                  # orders, holdings model, validation, portfolio, ticket
    └── holdings/                 # live holdings (sorting + summary), holdings screen
        ├── domain/               # immutable models and pure rules (no Flutter UI)
        ├── data/                 # persistence and the feed
        ├── application/          # ChangeNotifier controllers (state + use cases)
        └── presentation/         # screens and widgets
```

- **State management:** `provider` with plain `ChangeNotifier` / `ValueNotifier`. There is no code generation and the only runtime dependencies are `provider` and `shared_preferences`.
- **Dependency injection:** objects are created once in [`app.dart`](lib/app/app.dart) and passed down. The feed and storage are injectable, which is how the widget tests run the full app with a hand-driven fake feed and in-memory storage.

### Data flow

```
MockMarketFeed ──ticks──▶ QuoteStore ──ValueNotifier<Quote> per symbol──▶ rows / ticket / holdings
                               │
PortfolioController ◀──ltpOf(symbol) at submit (single source of price)
        │
        └──▶ LiveHoldings ──(sort order only when it changes)──▶ holdings list
                          └──(summary ValueNotifier, every tick)──▶ summary card
```

---

## Key design decisions

### 1. One price source, updates only where they're needed
- **`QuoteStore` is the only place prices live.** It holds **one `ValueNotifier<Quote>` per symbol**. Every screen (markets, watchlists, ticket, holdings, the stock picker) reads from it, so the same stock in two watchlists always shows the same value.
- **Updates touch only the affected cells.** A tick for TCS notifies only TCS listeners. Inside a row, only the price column is wrapped in a `ValueListenableBuilder`; the symbol and name are built once. A widget test checks that an INFY `Text` widget is the *same instance* after a TCS tick.
- **The flash only repaints the background.** [`PriceFlash`](lib/features/market/presentation/widgets/price_flash.dart) drives the background through an `AnimationController`, so only the background repaints during the fade and the text is not rebuilt. Each row has a `RepaintBoundary`.
- **The tick rate holds under load.** The feed wakes about every 16 ms and emits however many ticks are due for the **elapsed time**, carrying any fraction forward. The rate stays accurate at 50–200 ticks/s even when timers fire late. After a long pause the catch-up is capped, so it never sends a burst of stale ticks.
- **Reordering can't mix up prices.** Watchlist rows are keyed by symbol, so when a row moves, its element and its price subscription move with it. A row can never show another stock's ticks. This is covered by a real drag test.
- **Prices are never stale when you come back.** Tabs live in an `IndexedStack` and stay subscribed, so returning to a tab shows current prices. The feed pauses while the app is in the background and resumes on return.

### 2. Money is exact
- **[`Money`](lib/core/money/money.dart) stores whole paise in an `int`.** `double` is never used for money.
- **Adding, subtracting and price × quantity are exact.** Division happens only for the average price and for reducing cost when selling part of a position. It always rounds explicitly, half away from zero, to the nearest paisa.
- **Holdings store the exact total cost**, not the average price. The average is derived for display only, so repeated buys never build up rounding errors.
- **[`Percent`](lib/core/money/percent.dart) is stored in basis points** (hundredths of a percent) using integer maths, so a displayed % always agrees with the displayed ₹ amount.
- **Prices move in multiples of ₹0.05**, the NSE tick size.
- Tests check that adding ₹0.05 a thousand times gives exactly ₹50.00, and that 600 buy/sell round-trips at the same price leave the wallet at exactly ₹10,00,000.00.

### 3. Orders execute at the LTP at the moment of submission
- **The ticket validates live.** On every tick it re-checks the order, updates the order value, and enables or disables submit.
- **Submit re-validates at that instant's price.** `PortfolioController.placeOrder` reads `QuoteStore.ltpOf(symbol)` and checks again at that price. If the price rose after the user last looked and they can no longer afford it, the order is rejected with an inline message instead of overdrawing the wallet.
- **Quantity input explains its errors.** The field accepts any text, and empty, fractional (`2.5`), negative, zero, non-numeric and above-maximum values each get a specific inline message. Silently dropping characters would hide the error from the user.
- **Wallet, holdings and order history are saved together** under one key, so they can never get out of step with each other.

### 4. Holdings: live sorting without rebuilding the list on every tick
[`LiveHoldings`](lib/features/holdings/application/live_holdings.dart) has two separate outputs:
- **The sort order** is recalculated on every tick of a held stock, but listeners are notified **only when the order actually changes** (for example, a row moving from loss to gain). A test checks that 100 ticks with no change in order cause zero list rebuilds.
- **The summary** is recalculated on every tick from the *same* `QuoteStore` values the rows display, so it always equals the sum of the rows. A test checks this over 500 random ticks.

### 5. Errors and edge cases
- **Unreadable saved data is ignored** and the app starts fresh: corrupt JSON, unknown symbols, duplicate symbols. If the device storage can't be opened, the app falls back to in-memory storage.
- **Watchlist names are validated:** not empty, at most 24 characters, and no case-insensitive duplicates. The error shows inline in the dialog.
- **Empty states** are shown when there are no watchlists, when a watchlist is empty, when there are no holdings and when there are no orders.
- **Submit is protected against double taps.**
- **Wide numbers on narrow screens** scale down instead of overflowing.

---

## Tests

| Area | File |
|---|---|
| Money / Percent precision and formatting | `test/core/money_test.dart` |
| Feed rate (including stress), price band, per-symbol notification | `test/features/market/market_feed_test.dart` |
| Markets screen: only the affected row rebuilds, flash colours, current after navigating away | `test/features/market/market_screen_test.dart` |
| Watchlist logic and persistence across restart | `test/features/watchlist/watchlist_controller_test.dart` |
| Watchlist UI: drag reorder, swipe remove / undo, shared stock, rename / delete | `test/features/watchlist/watchlist_screen_test.dart` |
| Order execution, average price, oversell, insufficient balance, persistence | `test/features/trading/portfolio_controller_test.dart` |
| Ticket UI: live value, inline errors, full buy → sell flow | `test/features/trading/order_ticket_test.dart` |
| Live holdings: re-sort when a row crosses zero, summary = sum of rows | `test/features/holdings/live_holdings_test.dart` |
| Holdings and Orders screens, all 10 held while scrolling under ticks | `test/features/holdings/holdings_screen_test.dart` |

---

## Trade-offs and possible next steps

- **Persistence:** `shared_preferences` with JSON is enough for this data size. A larger order history would move to SQLite (`drift`) with paging.
- **Hidden tabs:** they keep listening to prices so they are never stale. With far more symbols, I would pause hidden tabs' subscriptions and re-read the latest quote when a tab becomes visible.
- **Simulated market:** there is no market-hours or circuit-breaker simulation beyond a ±10% band, and no limit or stop orders.
- **Real exchange feed:** `MarketFeed` is an interface, so a WebSocket implementation could replace `MockMarketFeed` without touching any UI.
