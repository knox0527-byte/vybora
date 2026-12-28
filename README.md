# VYBORA — Phase 1: Authentication, Profiles & Database

Backend: Node.js 20+, Express, PostgreSQL 14+, JWT access tokens + rotating refresh tokens.
Frontend: React + Vite (responsive, light/dark themes).

## Folder structure

```
vybora/
├── backend/
│   ├── src/
│   │   ├── app.js                    # Express app: security middleware, routes, errors
│   │   ├── server.js                 # Entry point: runs migrations, starts listening
│   │   ├── config.js                 # Environment configuration
│   │   ├── db/
│   │   │   ├── pool.js               # pg pool + withTransaction helper
│   │   │   ├── migrate.js            # Applies migrations/*.sql once each
│   │   │   └── migrations/001_auth_and_profiles.sql
│   │   ├── middleware/               # auth, validate, errorHandler, rateLimit
│   │   ├── routes/                   # auth.routes.js, user.routes.js
│   │   ├── services/                 # auth, user, token, mail
│   │   ├── validation/schemas.js     # zod input schemas
│   │   └── utils/                    # errors, crypto
│   ├── tests/auth.test.js            # 20 integration tests
│   ├── vitest.config.js
│   └── .env.example
└── frontend/
    ├── src/
    │   ├── App.jsx, main.jsx, api.js, auth.jsx, styles.css
    │   ├── components/               # Logo, Splash, ThemeToggle, GoogleSignIn
    │   └── pages/                    # AuthPages.jsx, ProfilePages.jsx
    ├── public/vybora-mark.svg
    └── vite.config.js
```

## Setup

Requires PostgreSQL 14+ and Node 20+.

```bash
createdb vybora
createdb vybora_test

cd backend
npm install
cp .env.example .env          # then set JWT_ACCESS_SECRET (see the comment in the file)
npm run dev                   # runs migrations on startup, API on :4000

cd ../frontend
npm install
npm run dev                   # web app on :5173 (proxies /api to :4000)
```

Run tests (uses `vybora_test`; the test DB user must exist):

```bash
cd backend && npm test
```

Without `SMTP_HOST`, verification and reset emails are printed to the server console (`[mail:dev]`).

## API (v1)

| Method | Path | Purpose |
|---|---|---|
| POST | `/api/v1/auth/register` | Create account + profile, send verification email |
| POST | `/api/v1/auth/verify-email` | Consume verification link |
| POST | `/api/v1/auth/resend-verification` | Re-send link (generic response) |
| POST | `/api/v1/auth/login` | Returns `accessToken`; sets HttpOnly refresh cookie |
| POST | `/api/v1/auth/refresh` | Rotates refresh cookie, returns new access token |
| POST | `/api/v1/auth/logout` | Revokes the current session |
| POST | `/api/v1/auth/forgot-password` | Sends reset link (generic response) |
| POST | `/api/v1/auth/reset-password` | Sets password, revokes all sessions |
| POST | `/api/v1/auth/google` | Sign in with a Google ID token |
| GET | `/api/v1/users/me` | Current account and profile |
| PATCH | `/api/v1/users/me` | Update username, display name, bio, privacy |
| POST | `/api/v1/users/me/onboarding` | Save profile and mark onboarding complete |
| POST | `/api/v1/users/me/avatar` | Upload profile photo (multipart field `avatar`, JPEG/PNG/WebP ≤ 5 MB) |
| POST | `/api/v1/users/me/password` | Change password (signs out other sessions) |
| DELETE | `/api/v1/users/me` | Delete account (password, or `confirm: "DELETE"` for Google-only) |
| GET | `/api/v1/users/:username` | Public profile; private accounts show a restricted view |
| GET | `/api/v1/health` | Health check |

Errors use one shape: `{ "error": { "code": "...", "message": "..." } }`.

## Security measures in this phase

- Passwords hashed with bcrypt (cost 12). Login timing is equalised for unknown emails; errors are identical.
- Access token: HS256 JWT, 15-minute lifetime, held only in memory by the web client.
- Refresh token: 48 random bytes, stored only as SHA-256, HttpOnly + SameSite=Strict cookie, rotated on every use. Reuse of an old token revokes all of that user's sessions.
- Email verification and password-reset links: random, stored hashed, single-use, expiring (24 h / 1 h).
- Login requires a verified email; Google sign-in requires a Google-verified email.
- Rate limits on auth endpoints (30 / 15 min / IP) and a general API limit (300 / min / IP).
- Input validation with zod on every endpoint; all SQL is parameterised; column names in dynamic updates come from a fixed whitelist.
- Helmet security headers; JSON body limit 100 KB; uploads checked by file signature, not MIME type, and served with `nosniff`.
- Account deletion cascades to profile, sessions and tokens, and removes the avatar file.

## Production checklist

- Set `NODE_ENV=production` (the server refuses to start without `JWT_ACCESS_SECRET`).
- Serve over HTTPS. The refresh cookie is `Secure` in production.
- Set `TRUST_PROXY=true` only behind a trusted reverse proxy.
- Use a real SMTP provider and a managed PostgreSQL instance with backups.

## Known gaps (planned for later phases)

- Block and restrict lists need the follow graph, so they arrive in Phase 2.
- Private-account viewing rules are enforced once followers exist (Phase 2).
- Changing the login email address is not implemented yet.
- Google sign-in code path is implemented but has not been exercised against a real Google client ID in this environment.
- Frontend has been production-built but not clicked through in a browser.
- Splash, onboarding polish and the full theme system are basic; the premium visual pass is planned with the feed work.

## Publishing on Render (one click after sign-in)

1. Push this repo to GitHub (or GitLab/Bitbucket).
2. In Render: **New → Blueprint**, pick the repo. Render reads `render.yaml`, creates the PostgreSQL database and the web service, generates `JWT_ACCESS_SECRET`, and deploys.
3. Open the service URL Render gives you. The API and web app are on the same address.
4. Migrations run automatically when the server starts.

Notes for testing on the free plan:
- The free web service sleeps after inactivity, so the first load can take ~30 seconds.
- Free PostgreSQL databases expire after a set period; upgrade or export before relying on the data.
- Email is not configured by default, so verification and reset links are written to the service logs (Render dashboard → Logs). Set the `SMTP_*` variables to send real email.
- Uploaded avatars are stored on the service's disk and are lost on redeploy. Move them to object storage before real use.
- Google sign-in needs `GOOGLE_CLIENT_ID` set on the service and `VITE_GOOGLE_CLIENT_ID` at build time.
