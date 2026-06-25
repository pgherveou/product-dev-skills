Push a markdown document to HackMD for external sharing.

Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/hackmd-push.sh" $ARGUMENTS` from the repo root.

If no argument is provided, ask the user which file under `docs/` they want to push.

Requires `hackmd-cli` on `PATH` (installed via `npm install -g @hackmd/hackmd-cli` and authenticated with `hackmd-cli login`).

After the command runs, show the user the HackMD URL and remind them:
- Images must be committed and pushed to `main` to render (they are served via GitHub Pages).
- The note is created as owner-only. Use the HackMD UI to adjust sharing permissions.
- To pull edits back later, use `/hackmd-pull` with the note ID.
