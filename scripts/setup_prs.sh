#!/bin/bash
# Sets up 3 branches with different code quality, then creates PRs
# Usage: GITHUB_TOKEN=xxx ./scripts/setup_prs.sh owner/repo
# Run AFTER pushing the main branch

REPO=$1
TOKEN=$GITHUB_TOKEN
BASE_URL="https://api.github.com/repos/$REPO"
H=(-H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -H "Accept: application/vnd.github+json")

echo "Fetching main branch SHA..."
MAIN_SHA=$(curl -s "${H[@]}" "$BASE_URL/git/ref/heads/main" | python3 -c "import sys,json; print(json.load(sys.stdin)['object']['sha'])")
echo "Main SHA: $MAIN_SHA"

# ── Branch 1: Clean PR (should get APPROVE) ──────────────────────────────────
echo "Creating branch: feat/add-session-tokens"
curl -s -X POST "${H[@]}" "$BASE_URL/git/refs" -d "{
  \"ref\": \"refs/heads/feat/add-session-tokens\",
  \"sha\": \"$MAIN_SHA\"
}" > /dev/null

# Add clean session token code
SESSION_CONTENT=$(python3 -c "
import base64
code = '''
const crypto = require(\\\"crypto\\\");

const sessions = new Map();
const SESSION_TTL_MS = 30 * 60 * 1000; // 30 minutes

function createSession(userId) {
  const token = crypto.randomBytes(32).toString(\\\"hex\\\");
  const expiresAt = Date.now() + SESSION_TTL_MS;
  sessions.set(token, { userId, expiresAt });
  return token;
}

function validateSession(token) {
  const session = sessions.get(token);
  if (!session) return null;
  if (Date.now() > session.expiresAt) {
    sessions.delete(token);
    return null;
  }
  return session.userId;
}

function destroySession(token) {
  sessions.delete(token);
}

// Clean up expired sessions periodically
setInterval(() => {
  const now = Date.now();
  for (const [token, s] of sessions.entries())
    if (now > s.expiresAt) sessions.delete(token);
}, 60_000);

module.exports = { createSession, validateSession, destroySession };
'''
print(base64.b64encode(code.encode()).decode())
")

curl -s -X PUT "${H[@]}" "$BASE_URL/contents/src/session.js" -d "{
  \"message\": \"feat: add secure session token management\",
  \"content\": \"$SESSION_CONTENT\",
  \"branch\": \"feat/add-session-tokens\"
}" > /dev/null

curl -s -X POST "${H[@]}" "$BASE_URL/pulls" -d '{
  "title": "feat: add secure session token management",
  "body": "## Summary\nAdds cryptographically secure session tokens with TTL and automatic cleanup.\n\n## Changes\n- `src/session.js`: New module with create/validate/destroy session functions\n- Uses `crypto.randomBytes` for unguessable tokens\n- 30-minute TTL with automatic expiry cleanup\n- No external dependencies\n\n## Security considerations\n- Tokens are 256-bit random values\n- Expired sessions are cleaned up to prevent memory growth\n- `validateSession` deletes expired tokens on access",
  "head": "feat/add-session-tokens",
  "base": "main"
}' > /dev/null && echo "✓ PR 1 created: Clean session code (expect APPROVE)"

sleep 2

# ── Branch 2: Buggy PR (should get REQUEST_CHANGES) ──────────────────────────
echo "Creating branch: fix/login-handler"
curl -s -X POST "${H[@]}" "$BASE_URL/git/refs" -d "{
  \"ref\": \"refs/heads/fix/login-handler\",
  \"sha\": \"$MAIN_SHA\"
}" > /dev/null

LOGIN_CONTENT=$(python3 -c "
import base64
code = '''
const db = require(\\\"./db\\\");
const auth = require(\\\"./auth\\\");

// BUG: Returns detailed error messages leaking user existence
// BUG: No rate limiting — brute force possible
// BUG: Password compared with == not crypto.timingSafeEqual (already in auth.js but bypassed here)
// BUG: No logging of failed attempts

function login(email, password) {
  const user = db.getUserByEmail(email);

  if (!user) {
    // SECURITY BUG: Reveals whether email exists in the system
    return { success: false, error: \\\"Email not found in our system\\\" };
  }

  // BUG: Direct string comparison instead of using verifyPassword()
  if (user.passwordHash == password) {
    return { success: true, userId: user.id };
  }

  return { success: false, error: \\\"Wrong password\\\" };
}

// BUG: Stores password in plain text during reset
function resetPassword(userId, newPassword) {
  const user = db.getUser(userId);
  if (user) user.passwordHash = newPassword;  // storing plaintext!
  return true;
}

module.exports = { login, resetPassword };
'''
print(base64.b64encode(code.encode()).decode())
")

curl -s -X PUT "${H[@]}" "$BASE_URL/contents/src/login.js" -d "{
  \"message\": \"fix: add login handler\",
  \"content\": \"$LOGIN_CONTENT\",
  \"branch\": \"fix/login-handler\"
}" > /dev/null

curl -s -X POST "${H[@]}" "$BASE_URL/pulls" -d '{
  "title": "fix: add login and password reset handlers",
  "body": "## Summary\nAdds login() and resetPassword() functions.\n\n## Changes\n- `src/login.js`: Login handler with email + password check\n- `src/login.js`: Password reset function",
  "head": "fix/login-handler",
  "base": "main"
}' > /dev/null && echo "✓ PR 2 created: Buggy auth code (expect REQUEST_CHANGES with critical findings)"

sleep 2

# ── Branch 3: Messy but mostly OK (should get COMMENT) ───────────────────────
echo "Creating branch: refactor/cleanup-utils"
curl -s -X POST "${H[@]}" "$BASE_URL/git/refs" -d "{
  \"ref\": \"refs/heads/refactor/cleanup-utils\",
  \"sha\": \"$MAIN_SHA\"
}" > /dev/null

UTILS_CONTENT=$(python3 -c "
import base64
code = '''
// utility helpers - refactored

// todo: add jsdoc
function fmt(n, cur) {
  cur = cur || \\\"USD\\\";
  return new Intl.NumberFormat(\\\"en-US\\\",{style:\\\"currency\\\",currency:cur}).format(n);
}

// returns true if valid email, use this before saving
const emailRe = /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$/;
function isEmail(s){ return emailRe.test(s) }

// pagination helper
function paginate(arr, page, size) {
  page = page || 1; size = size || 10;
  const start = (page-1)*size;
  return {
    data: arr.slice(start, start+size),
    page, size,
    total: arr.length,
    pages: Math.ceil(arr.length/size)
  }
}

// deep clone - uses JSON so loses functions/dates
function clone(obj) { return JSON.parse(JSON.stringify(obj)) }

module.exports = {fmt, isEmail, paginate, clone}
'''
print(base64.b64encode(code.encode()).decode())
")

curl -s -X PUT "${H[@]}" "$BASE_URL/contents/src/utils.js" -d "{
  \"message\": \"refactor: consolidate utility functions\",
  \"content\": \"$UTILS_CONTENT\",
  \"branch\": \"refactor/cleanup-utils\"
}" > /dev/null

curl -s -X POST "${H[@]}" "$BASE_URL/pulls" -d '{
  "title": "refactor: consolidate utility functions",
  "body": "## Summary\nMoved all utility helpers into one file and cleaned up.\n\n## Changes\n- `src/utils.js`: fmt, isEmail, paginate, clone helpers",
  "head": "refactor/cleanup-utils",
  "base": "main"
}' > /dev/null && echo "✓ PR 3 created: Messy but functional code (expect COMMENT with minor findings)"

echo ""
echo "Done! 3 PRs created with different code quality."
echo "In AEGIS → Pull Requests → click AI Review on each to see different verdicts."
