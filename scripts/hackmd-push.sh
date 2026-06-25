#!/usr/bin/env bash
# Push a local markdown file to HackMD.
# Rewrites local image paths to GitHub Pages URLs and adds a sync tag.
#
# Reuses an existing note (same URL) instead of creating a new one when:
#   1. the doc contains a `<!-- hackmd-note: <id> -->` tag, or
#   2. this file was pushed earlier (cached note id, keyed by absolute path).
# Otherwise a new note is created and its id is cached for next time.
#
# Usage: hackmd-push <file.md>
# Prints the note URL on success.
set -euo pipefail

file="$1"
abs_file="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"

repo_root="$(git -C "$(dirname "$abs_file")" rev-parse --show-toplevel)"
remote_url="$(git -C "$repo_root" remote get-url origin)"

if [[ "$remote_url" =~ github\.com[:/]([^/]+)/([^/.]+) ]]; then
  org="${BASH_REMATCH[1]}"
  repo="${BASH_REMATCH[2]}"
else
  echo "Error: cannot parse GitHub remote: $remote_url" >&2
  exit 1
fi

pages_base="https://$org.github.io/$repo"
file_dir="$(dirname "$abs_file")"
rel_file="${abs_file#$repo_root/}"
img_re='!\[([^]]*)\]\(([^)]+)\)'

# Cache mapping absolute file path -> note id, so repeated pushes reuse the URL.
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/hackmd-push"
mkdir -p "$cache_dir"
cache_file="$cache_dir/$(printf '%s' "$abs_file" | sha1sum | awk '{print $1}')"

# Resolve an existing note id: doc tag wins, then the cache.
note_id=""
doc_tag_id="$(grep -m1 -oE '<!-- hackmd-note: [^ ]+ -->' "$file" 2>/dev/null \
  | sed -E 's/<!-- hackmd-note: ([^ ]+) -->/\1/' || true)"
if [[ -n "$doc_tag_id" ]]; then
  note_id="$doc_tag_id"
elif [[ -f "$cache_file" ]]; then
  note_id="$(cat "$cache_file")"
fi

# Build the transformed content. Strip any existing sync/note tags so they
# never accumulate, then prepend a fresh sync tag.
{
  printf '<!-- hackmd-sync: %s/%s:%s -->\n\n' "$org" "$repo" "$rel_file"

  while IFS= read -r line; do
    if [[ "$line" =~ ^\<!--\ hackmd-(sync|note): ]]; then
      continue
    fi
    if [[ "$line" =~ $img_re ]]; then
      img_path="${BASH_REMATCH[2]}"

      if [[ "$img_path" =~ ^https?:// || "$img_path" =~ ^data: ]]; then
        printf '%s\n' "$line"
        continue
      fi

      full_path="$file_dir/$img_path"
      if [[ ! -f "$full_path" ]]; then
        echo "Warning: image not found: $full_path" >&2
        printf '%s\n' "$line"
        continue
      fi

      abs_img="$(cd "$(dirname "$full_path")" && pwd)/$(basename "$full_path")"
      rel_to_repo="${abs_img#$repo_root/}"
      pages_url="$pages_base/$rel_to_repo"

      printf '%s\n' "${line//$img_path/$pages_url}"
    else
      printf '%s\n' "$line"
    fi
  done < "$file"
} > /tmp/hackmd-push-content.md

content="$(cat /tmp/hackmd-push-content.md)"

# Extract title from first heading
title="$(grep -m1 '^# ' "$file" | sed 's/^# //' || basename "$file" .md)"

updated=0
if [[ -n "$note_id" ]]; then
  # Try to update the existing note; fall back to create if it's gone.
  if hackmd-cli notes update --noteId="$note_id" --content="$content" >/dev/null 2>&1; then
    updated=1
  else
    echo "Note $note_id could not be updated (deleted?); creating a new note." >&2
    note_id=""
  fi
fi

if [[ "$updated" -eq 0 ]]; then
  output="$(hackmd-cli notes create \
    --title="$title" \
    --readPermission=owner \
    --writePermission=owner \
    --commentPermission=disabled \
    --content="$content")"
  note_id="$(echo "$output" | tail -1 | awk '{print $2}')"
  echo "$output"
fi

# Cache the note id for next time.
printf '%s' "$note_id" > "$cache_file"

echo ""
if [[ "$updated" -eq 1 ]]; then
  echo "Updated existing note."
else
  echo "Created new note. To pin it across machines/commits, add this line near the top of the doc:"
  echo "  <!-- hackmd-note: $note_id -->"
fi
echo "https://hackmd.io/$note_id"
