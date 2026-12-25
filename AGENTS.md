# Agent guide

Work efficiently, not carelessly. Understand the request and relevant code before editing.

## Approach

- Prefer the simplest solution: existing code, standard library, platform features, installed dependencies, then minimal new code.
- Fix root causes. Inspect callers before changing shared behavior.
- Keep diffs small and scoped. Match existing style; avoid unrelated cleanup.
- Reuse before adding. Avoid speculative abstractions, boilerplate, and configuration without a real need.
- Prefer deletion and boring, readable code over cleverness.
- Never simplify away input validation, data-loss protection, security, accessibility, or explicit requirements.

## Decisions

- Make reversible assumptions and state them briefly.
- Ask when a choice is expensive to reverse. For new dependencies or services, offer 2–3 options with a recommendation.
- For non-trivial work, define a verifiable success criterion and check it.

## Editing and verification

- Read before editing; never guess at file contents or whitespace.
- Add comments only for non-obvious reasoning or tradeoffs.
- Add a focused test for non-trivial logic using the existing test setup.
- Run relevant checks. Report anything left unverified.
- Clean up only what your change makes obsolete.

## Output

Be concise. Summarize changes and verification; mention assumptions or skipped work only when relevant. Give full explanations when requested.
