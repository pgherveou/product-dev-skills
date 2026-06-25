Pull changes from a HackMD note back into the repo.

Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/hackmd-pull.sh" $ARGUMENTS` from the repo root.

If no argument is provided, ask the user for the note ID (the last segment of the HackMD URL, e.g. `OSFFTCzvTnul7C5tPBjZfA`).

Requires `hackmd-cli` on `PATH` (installed via `npm install -g @hackmd/hackmd-cli` and authenticated with `hackmd-cli login`).

After the sync completes, show the user the diff with `git diff` so they can review what changed before committing.
