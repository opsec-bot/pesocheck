# PesoCheck

iPhone app (iOS 17+) for buying in Colombia.

- **Pesos:** type an amount in COP, see it in USD at the current rate.
- **Metals:** pick gold, silver or platinum, the stamp, the weight and the seller's price. It shows what the metal is worth and how far above or below that the price is.

Prices refresh on open and every minute. The last prices are saved for when you have no signal.

## Install

Every push to `main` builds an unsigned `PesoCheck.ipa` and puts it under **Releases**. Sign it with SideStore, AltStore or FlareStore.

## Price sources (no API keys)

| Price | Source |
|---|---|
| USD/COP | Coinbase. Falls back to ExchangeRate-API's daily rate if Coinbase is down or more than 5% off it |
| Gold, silver, platinum | gold-api.com spot price in USD per troy ounce |

`metal value = spot / 31.1034768 × purity × grams × COP rate`

The app can't tell whether a stamp or a scale is honest. The color cutoffs (5% below, 25% and 75% above metal value) are rules of thumb; change them in `MetalView.swift`.

Rates by [Exchange Rate API](https://www.exchangerate-api.com).
