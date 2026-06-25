#!/usr/bin/env bash
# Pull a HackMD note back to the local repo.
# Uses the hackmd-sync tag to determine the target file,
# strips the tag, and rewrites Pages URLs back to relative paths.
#
# Usage: hackmd-pull <noteId>
set -euo pipefail

note_id="$1"

content="$(hackmd-cli export --noteId "$note_id")"

# Extract sync metadata
sync_line="$(echo "$content" | grep -m1 '<!-- hackmd-sync:' || true)"
if [[ -z "$sync_line" ]]; then
  echo "Error: no hackmd-sync tag found in note" >&2
  exit 1
fi

if [[ "$sync_line" =~ hackmd-sync:\ ([^/]+)/([^:]+):(.+)\ -- ]]; then
  org="${BASH_REMATCH[1]}"
  repo="${BASH_REMATCH[2]}"
  rel_path="${BASH_REMATCH[3]}"
else
  echo "Error: cannot parse hackmd-sync tag: $sync_line" >&2
  exit 1
fi

pages_base="https://$org.github.io/$repo"

repo_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [[ -z "$repo_root" ]]; then
  echo "Error: not inside a git repo" >&2
  exit 1
fi

target="$repo_root/$rel_path"
rel_dir="$(dirname "$rel_path")"
img_re='!\[([^]]*)\]\(([^)]+)\)'

# Strip sync tag, rewrite Pages URLs to repo-relative, then to file-relative
echo "$content" \
  | sed '1{/<!-- hackmd-sync:/d;}' \
  | sed '1{/^$/d;}' \
  | sed "s|$pages_base/||g" > /tmp/hackmd-pull-stage.md

while IFS= read -r line; do
  if [[ "$line" =~ $img_re ]]; then
    img_path="${BASH_REMATCH[2]}"
    if [[ "$img_path" =~ ^https?:// || "$img_path" =~ ^data: ]]; then
      printf '%s\n' "$line"
      continue
    fi
    rel_img="$(python3 -c "import os.path; print(os.path.relpath('$img_path', '$rel_dir'))")"
    printf '%s\n' "${line//$img_path/$rel_img}"
  else
    printf '%s\n' "$line"
  fi
done < /tmp/hackmd-pull-stage.md > "$target"

echo "Synced to $target"
