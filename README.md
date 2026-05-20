# aegis-prs-test

Tests the **Pull Requests page** in AEGIS — specifically AI code review.

## Setup
1. Push main branch to GitHub first
2. Run the setup script to create all 3 branches + PRs automatically:
   ```bash
   GITHUB_TOKEN=your_pat ./scripts/setup_prs.sh your-username/aegis-prs-test
   ```

## What to Test in AEGIS PRs Page

| PR | Code Quality | Expected AI Review Verdict |
|----|-------------|---------------------------|
| `feat/add-session-tokens` | ✅ Clean, secure, well-structured | **APPROVE** — uses crypto.randomBytes, proper TTL, no issues |
| `fix/login-handler` | ❌ Multiple critical security bugs | **REQUEST_CHANGES** — user enumeration, plaintext passwords, == comparison, no rate limiting |
| `refactor/cleanup-utils` | ⚠️ Works but poor style | **COMMENT** — abbreviated names, missing JSDoc, JSON.clone limitation, minor issues |

## Actions to Test
- **View list:** Switch between Open / Closed filter
- **AI Review:** Click on each PR — notice completely different verdicts and issue lists
- **Create PR:** Use the `+ NEW` form (pick any two branches)
- **Merge PR:** Merge the clean session PR directly from AEGIS
- **Close PR:** Close the buggy one with a comment

## Different Outputs
- Clean PR → APPROVE with "no critical issues"
- Buggy PR → REQUEST_CHANGES with severity=critical for each bug
- Messy PR → COMMENT with severity=minor suggestions only
