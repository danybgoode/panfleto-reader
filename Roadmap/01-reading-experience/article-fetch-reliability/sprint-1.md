# Sprint 1 — Let the article fetch chain finish

> **Build contract**
>
> - Keep article fetching in Miniflux's existing `autofetch.Fetch` pipeline; do not duplicate provider
>   clients in Editorial.
> - When Editorial marks the cleaned body thin, Miniflux tries configured providers even if its raw text
>   threshold passed. Editorial compares the cleaned response before replacing the display body.
> - The new cited-article option is authenticated, Techmeme-only, derived from stored entry links, and
>   never persists cited publisher text into the aggregator entry.
> - Citation selection prefers an eligible link whose visible text matches the Techmeme entry title,
>   then falls back to the first eligible publisher link. Sensitive URL parameters, fragments, and
>   userinfo are excluded from third-party provider calls and logs; DNS names are checked for private
>   and mixed public/private answers before each provider call.
> - Preserve the existing feed credential/cookie guard around third-party fallbacks.
> - Editorial waits 75 seconds; its two article routes allow 90 seconds. The plain publisher probe for
>   a Techmeme citation is capped at five seconds to leave time for Miniflux's provider chain.

## Story 1.1 — Let Editorial finish Miniflux's fetch chain before showing the fallback

**As a** reader, **I want** the article page to give Miniflux's configured fetchers enough time and use
them for cited Techmeme articles, **so that** the full text appears when a provider can retrieve it.

**Acceptance:**

- A cleaned article under 2,000 characters triggers Miniflux's on-demand fetch path.
- If Miniflux's direct body passes its raw threshold but Editorial still finds it thin after cleanup, the
  request forces the configured providers to run.
- A Techmeme citation is fetched by Miniflux from the cited publisher URL through the normal direct and
  configured fallback chain, not from the Techmeme homepage.
- The caller cannot submit an arbitrary target URL; Miniflux prefers the entry link whose visible text
  matches the Techmeme title, falls back to its first eligible external link, and only accepts the
  option for a Techmeme entry.
- Cited publisher text is returned to Editorial without replacing stored Techmeme content.
- Feed credentials and cookies continue to disable third-party fallbacks.
- When every attempt returns no usable body, the page still says "No pudimos traer el texto completo."

**Risk:** high — one authenticated API path now fetches an external citation; target selection and
feed credential handling stay inside Miniflux.

## QA

- Deterministic gate: `go test ./internal/api ./internal/reader/processor ./internal/reader/autofetch`
  in `panfleto-core`; Editorial typecheck and the focused personalized article specs.
- There is no per-PR Miniflux preview. Editorial's preview can exercise normal publisher articles;
  the authenticated Techmeme flow and stored-entry check are owed to the product owner after both
  production releases.
- **Product-owner risk decision before merge:** Miniflux preflights its own DNS answers, but cannot
  control how Unwall or WallHop resolve hostnames or validate redirects. Provider-side private-target
  protection is not confirmed from public documentation.

## Sprint 1 — Smoke walkthrough (do these in order)

Env: production · `https://panfleto.com.mx/tu-edicion` and `https://app.panfleto.com.mx`

1. **(auth path — owed to the product owner by name)** Sign in to Panfleto and open **Tu edición**.
   → The signed-in reader's edition loads.
2. Open an existing **New York Times** story whose Miniflux entry has a preview or paywall notice.
   → The article page waits for the reader's configured fetch chain and shows the clean publisher text
   when a provider returns usable content; the fallback message remains only when the final cleaned body
   is still thin.
3. Open a **Techmeme** story whose first external citation is a paywalled publisher article.
   → The article page uses the cited publisher's text when available, and its source link points at that
   publisher article.
4. In another tab, open the same Techmeme entry in `https://app.panfleto.com.mx` and reload it.
   → It still contains Techmeme's own summary and links; the cited publisher text was not saved over the
   aggregator entry.
5. Open a short story whose configured providers cannot retrieve a body.
   → The article page still shows **“No pudimos traer el texto completo.”**

If any step fails, note the step number and what appeared. The signed-in checks are product-owner work;
they are not claimed by the build or test results.
