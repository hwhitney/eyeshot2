#!/usr/bin/env bash
# Commit everything and push it to GitHub: tools/checkin.sh "what changed"
set -u
cd "$(dirname "$0")/.."
git add -A 2>/dev/null
if git diff --cached --quiet; then echo "nothing to commit"; exit 0; fi
git commit -q -m "$1

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>" && timeout 180 git push -q origin main 2>&1 | tail -2
git log --oneline -1
