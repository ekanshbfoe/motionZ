# Project rules

- Make atomic commits: one logical change per commit, with a conventional-commit message.
- Never add Co-Authored-By trailers, session links, "Generated with" lines or any other AI attribution to commits or PRs.
- Never commit target APKs or other original binaries; keep them in `apk/`.
- Source `scripts/env.sh` before running `rea`, `jadx`, `apktool` or Ghidra from a shell.
- Back every finding in `analysis/` with the evidence REA returned (class, method, address or resource).
