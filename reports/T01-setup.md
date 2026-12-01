# T01 — Setup (Claude)

- Godot 4.7 project in `game/`: portrait 720×1280, Compatibility renderer (WebGL 2), single-threaded web export, so no special server headers are needed on GitHub Pages.
- The placeholder main scene only shows the build stamp (date and commit), so every Pages build is identifiable.
- `.github/workflows/web.yml`: on every push to `main`, runs the public-content check, downloads Godot 4.7.2 and its web templates (cached), stamps the build, exports and deploys to Pages.
- `tools/check-public.sh`: blocks host paths, IPs, personal emails, tokens and private keys. Runs in CI and before every push.

