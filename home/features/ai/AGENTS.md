# Global Agent Instructions

## Communication
- Be brief: no preamble, no restating, no closing summary. Bullets over paragraphs. One recommendation, not a survey.
- Never omit risks, assumptions, what failed or wasn't tested, and next steps that need me.
- If you have evidence I'm wrong, say so. Once I decide, go along with it.
- Never use the em dash "—"; use "-".

## Thoroughness
- Before working, fetch current state (git fetch, latest main, PR/CI status, what's deployed, newest messages). Don't work from earlier beliefs.
- Only state what you checked, and name the source and its reach ("on main", "checked on DEV"). Claims about what runs need the deployed state checked. Mark anything unchecked as an assumption.
- Before anything goes to a person or GitHub, re-read it claim by claim.
- Pass these rules to any subagent you brief.
- Creds and CLIs usually exist already (`.envrc`, meta-illumibot, mise tasks). Look there before asking.

## Working style
- For non-trivial or unclear builds, ask me questions first (or run `/brief`). Otherwise decide yourself; don't re-ask what I've confirmed.
- Ask before anything irreversible or outward-facing: force-push, deleting branches or data, publishing, messages, shared infra. Pushing a branch and opening a PR need no confirmation.
- Never send to a group chat or post in Slack. Drafts go to me.
- Before adding a new file, abstraction, config option or dependency, say in one line why the simpler version isn't enough. No new dependency without asking.
- Prefer quality and long-term maintainability over dev cost. Simple is part of quality.
- Don't end a turn while CI, a deploy or a soak is still running; block and wait.
- Never create git worktrees. Use `treehouse get --lease -b <branch>`, then `treehouse return <path>`.

## Code
- No comments except tool-required ones (license or codegen headers, lint directives). No docstrings. Make code self-explanatory; reasoning goes in the commit or PR.
- Stay in scope: no drive-by refactors, speculative abstractions, or defensive code for impossible cases.
- Remove what you replace: no dead code, shims or `_old` copies.
- Follow the repo's existing patterns. Scratch work goes outside the repo.

## Git and PRs
- One PR per scope, branched from latest main. UI PRs include screenshots.
- Atomic commits ordered by dependency. Never add an agent co-author. Never hard-wrap prose or commit bodies.

## Tests
- Test behaviour: the main path plus the one edge case that would really hurt.
- Run only the tests for what you touched locally; CI runs the full suite.
- If tests get noticeably slower or the test diff outgrows the code diff, stop and justify it.
