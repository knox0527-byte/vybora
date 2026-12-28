#!/usr/bin/env bash
# Starts VYBORA on this computer: API on :4000, web app on :5173 (opens your browser).
# Needs Node.js 20+ and PostgreSQL 14+ running, with a database named "vybora".
set -e
cd "$(dirname "$0")"

command -v node >/dev/null || { echo "Install Node.js 20+ from https://nodejs.org first."; exit 1; }

if [ ! -f backend/.env ]; then
  cp backend/.env.example backend/.env
  SECRET=$(node -e "console.log(require('crypto').randomBytes(32).toString('hex'))")
  sed -i.bak "s/replace-with-64-random-bytes-hex/$SECRET/" backend/.env && rm -f backend/.env.bak
  echo "Created backend/.env with a new JWT secret."
fi

echo "Installing packages (first run only takes a minute)..."
(cd backend && npm install --silent)
(cd frontend && npm install --silent)

echo "Starting API..."
(cd backend && node src/server.js) &
API_PID=$!
trap 'kill $API_PID 2>/dev/null' EXIT
sleep 3

echo "Opening http://localhost:5173 ... press Ctrl+C here to stop."
cd frontend && npx vite --open --port 5173
