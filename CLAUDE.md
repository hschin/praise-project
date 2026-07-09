# PraiseProject — Claude Instructions

## Project
Rails app for Chinese church worship teams: search/paste song lyrics → Claude structures them with Simplified Chinese + tone-marked pinyin → build slide decks in-browser → export PowerPoint (.pptx).

## Stack
- **Ruby**: 4.0.1 (rbenv) · **Rails**: 8.1.x
- **Database**: PostgreSQL (Postgres.app locally, RDS in prod)
- **Frontend**: Hotwire (Turbo + Stimulus), Importmap, Tailwind — no Node/Webpack
- **Jobs**: Solid Queue · **Cable**: Solid Cable (async adapter in test — system tests receive real broadcasts)
- **AI**: Claude via `ClaudeLyricsService` (lyrics/pinyin + song search — Claude-only, no web-scraper fallback) and `ClaudeThemeService` (theme suggestions); Unsplash for backgrounds
- **PPTX generation**: python-pptx via subprocess — Rails pipes deck JSON to `lib/pptx_generator/generate.py` (only viable CJK option; Ruby PPTX gems rejected)
- **i18n**: English + Simplified Chinese (`config/locales/en.yml`, `zh-CN.yml`), session-stored locale

## Domain Model
- `User` — Devise auth, `admin` boolean gates `/admin`
- `Song` — shared library; `import_status` enum (pending/processing/done/failed); metadata: `english_title`, `ccli_number`, `default_key`
- `Lyric` — sections per song (`section_type`, `position`, `content`, `pinyin`)
- `Deck` — a service's slide deck (user, date, title, `show_pinyin`, `lines_per_slide` 1–8, optional `theme`)
- `DeckSong` — join Deck↔Song; `position`, `key`, `arrangement` (ordered array of lyric IDs)
- `Theme` — colors, font size, Unsplash URL or uploaded background (ActiveStorage)
- `Export` — audit of PPTX events; enum `event`: generated/downloaded
- `Slide` — belongs to DeckSong (legacy; slide preview is computed from `arrangement`, not persisted Slides)

## Key Flows
- **Import**: `SongsController#import` → `SearchSongJob` (web search) or `ImportSongJob` (paste) → Claude → Turbo Stream broadcasts progress on `song_import_<title.parameterize>` → redirect
- **Export**: `DecksController#export` → `GeneratePptxJob` → python subprocess → tmp file, token in `Rails.cache` (10 min TTL) → broadcast on `deck_export_<id>` → `download_export`
- Duplicate import detection: Jaccard ≥ 0.82 on normalized text in `ImportSongJob`

## Commands
```bash
rails s            # dev server
rails db:migrate
bin/jobs           # Solid Queue worker
bin/rails test     # unit/integration (CI runs this)
bin/rails test:system  # Capybara/Selenium headless Chrome (CI runs this too)
bin/rubocop
```

## Tests
- Minitest + fixtures. System tests: `test/application_system_test_case.rb` (headless Chrome, `sign_in_and_visit`)
- End-to-end money path: `test/system/core_flow_test.rb` (Claude + python subprocess stubbed at boundaries)
- Custom `Object#stub` + `Minitest::Mock` shims live in `test/test_helper.rb` (Minitest 6 compat)
- Test env: cable `async`, cache `memory_store` — both required by system tests; don't revert to `test`/`null_store`
- CSRF meta tag is absent in test env (forgery protection off) — JS fetches must optional-chain the token lookup

## Deployment (AWS, ap-southeast-1)
- ECS Fargate: cluster `praise-project-cluster`, service `praise-project-service`; ALB health check `GET /health`
- CI/CD: `.github/workflows/ci.yml` (rubocop, brakeman, importmap audit, tests, system tests) and `deploy.yml` (ECR build → ECS deploy → one-off migrate task) on push to `main`
- Secrets: SSM Parameter Store under `/praise-project/` (profile `excide`), injected via `aws/task-definition.json` — see README "Secrets Management"
- Email: AWS SES SMTP for Devise password resets. **SES may still be in sandbox** — resets to unverified addresses fail silently (SMTP errors rescued in passwords controller)
- Uploads: S3 via ActiveStorage
- Full infra details: `README.md` + `docs/aws-deployment.md`

## Conventions
- PostgreSQL everywhere (no SQLite); Solid Queue (no Redis/Sidekiq); Tailwind
- Design system: "Sanctuary Stone" — warm amber/stone palette, `font-headline`/`font-body`/`font-label`, tokens in Tailwind config; no generic gray/indigo
- Keep the Python interface simple: Rails serializes deck JSON → script → .pptx path back
- Planning docs in `.planning/` (PROJECT.md, ROADMAP.md, STATE.md); GSD knowledge in `.gsd/KNOWLEDGE.md`
