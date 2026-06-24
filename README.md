# Route Runner

Australian delivery route planner with OSRM road routing, GPS navigation, voice guidance, proof of delivery, and PWA support.

## Deploy on Render (free static site)

1. Push this repo to GitHub.
2. Go to [render.com](https://render.com) → **New** → **Static Site**.
3. Connect your GitHub repo.
4. Settings:
   - **Build Command:** leave empty (or `echo ok`)
   - **Publish Directory:** `.` (root)
5. Click **Create Static Site**.

Your live URL will be **`https://leaflock-route-runner.onrender.com`** (service name from `render.yaml`).

> **Note:** `https://route-runner.onrender.com` is a different, unrelated app — do not use that URL.

## Live URLs

| Host | URL |
|------|-----|
| **Render** (primary) | https://leaflock-route-runner.onrender.com |
| **GitHub Pages** (auto on push) | https://leaflock420-weedman.github.io/route-runner/ |

Deploy: `npm run deploy` (opens Render wizard; needs Render login in Chrome)

## Run locally

Serve the folder over HTTP (required for PWA + service worker):

```bash
npx serve -l 3000
```

Then open http://localhost:3000

## Features

- OSRM turn-by-turn routing
- Priority + time window optimization
- Live GPS tracking in navigation mode
- Voice guidance
- Proof of delivery (photo stamp + GPS + signature)
- Route history, PDF export, dark/driver mode