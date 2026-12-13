---
status: in-progress
slug: article-fetch-reliability
build_order: 14
---

# Epic: The reader exhausts the article fetch chain before giving up

> **Area:** 01-reading-experience · **Risk:** high · **Class:** Bug · **Appetite:** S

## Why

Editorial Panfleto often reaches its "No pudimos traer el texto completo" state even though Miniflux
already owns a direct → unwall.app → optional WallHop fetch chain. Editorial waited less time than
Miniflux's outbound request budget, used a lower thin-content threshold than Miniflux, and skipped
the provider chain for a Techmeme entry even after finding its cited publisher URL.

## Platform-first note

Keep provider fetching in the existing Miniflux `autofetch.Fetch` seam. Editorial calls the existing
authenticated `fetch-content` API. No provider, credential, or persistence path is added. The cited
URL is extracted by Miniflux from a Techmeme entry's own link markup and is never accepted as an
arbitrary caller-supplied URL.

## Architecture decisions

| # | Decision | State |
|---|---|---|
| **D1** | Keep the existing fallback chain and feed-credential opt-out | Locked — reuse `autofetch.Fetch` |
| **D2** | Use the 2,000-character threshold already configured by Miniflux for both the on-demand trigger and incomplete-text state | Locked |
| **D3** | Fetch a Techmeme citation through the existing chain, preferring an eligible stored link whose text matches the entry title, then falling back to the first eligible external HTTP(S) link; never write publisher content back into the Techmeme entry | Locked |
| **D4** | Allow 75 seconds for the fetch and 90 seconds for each Editorial article route, covering the configured direct/provider request budgets and rendering overhead | Locked |
| **D5** | Change the custom Miniflux fork only because neither a per-feed rule nor an existing API option can target a cited URL while reusing the shared fetch chain; add no migration or provider | Locked |
| **D6** | When Editorial cleanup says the body is thin, Miniflux tries configured providers even if its raw-text check passed; a complete provider result may replace the longer raw scrape, while Editorial compares cleaned bodies before display | Locked |
| **D7** | Never send credentialed, signed, unresolved, or private-target article URLs to third-party fallback providers; reject mixed public/private DNS answers and redact query strings, fragments, and userinfo from provider requests/logs | Locked |

## Production security boundary

Miniflux resolves and rejects private or mixed DNS answers before submitting a URL, then repeats that
check immediately before the provider request. The providers resolve the hostname themselves and may
follow redirects; Miniflux cannot pin or validate those remote connection hops. Their public
documentation does not establish that every provider blocks private targets on every resolution and
redirect. Treat this as an explicit product-owner risk decision before production merge. If the risk is
not accepted, an empty `FETCH_FALLBACK_CHAIN` disables third-party provider calls.

## Scope — stories

| Sprint | Story | Risk | Status |
|---|---|---|---|
| 1 | 1.1 — Let Editorial finish Miniflux's fetch chain before showing the fallback | high | 🏗️ in progress |

## Definition of Done

- [ ] A short article triggers Miniflux fetch-content using the aligned threshold and forces a provider attempt after a thin cleaned result.
- [ ] A Techmeme citation uses the Miniflux provider chain without replacing the aggregator entry.
- [ ] Private-feed credential rules remain enforced; the cited URL is only available on the authenticated Techmeme path.
- [ ] The fallback message remains when the final cleaned article is still thin.
- [ ] Go and Editorial deterministic checks pass; preview smoke covers a normal paywalled publisher and a Techmeme citation.
- [ ] Changes are reviewed and deployed through their respective project workflows.
