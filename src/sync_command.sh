# Bidirectional sync: push local changes + pull new notes from Apple Notes
folder_name="${args[--folder]}"
dir="${args[--dir]}"

if [ -z "$folder_name" ]; then
  echo "Error: --folder is required" >&2
  exit 1
fi

if [ -z "$dir" ]; then
  dir="."
fi

echo "=== Syncing with Apple Notes folder: $folder_name ==="

# Step 1: Push all local .md files that have changes
echo ""
echo "--- Pushing local changes ---"
for file in "$dir"/*.md; do
  [ -f "$file" ] || continue
  content=$(cat "$file")
  note_id=$(get_id_from_frontmatter "$content" 2>/dev/null) || true

  if [ -n "$note_id" ]; then
    # Has ID - check if note exists and push update
    html_content=$(echo "$content" | strip_frontmatter | markdown_to_html)
    if update_note "$note_id" "$html_content" 2>/dev/null; then
      echo "  Pushed: $(basename "$file")"
    fi
  else
    # No ID - create new note in Apple Notes
    html_content=$(echo "$content" | strip_frontmatter | markdown_to_html)
    new_id=$(create_note "$html_content" 2>/dev/null)
    if [ -n "$new_id" ]; then
      updated_content=$(update_frontmatter "$content" "$new_id")
      write_markdown_file "$file" "$updated_content"
      echo "  Created: $(basename "$file") → $new_id"
    fi
  fi
done

# Step 2: Pull new notes from Apple Notes that don't exist locally
echo ""
echo "--- Pulling new notes ---"
notes_list=$(list_notes "$folder_name")

# Build set of known IDs from local files
declare -A local_ids
for file in "$dir"/*.md; do
  [ -f "$file" ] || continue
  content=$(cat "$file")
  id=$(get_id_from_frontmatter "$content" 2>/dev/null) || true
  [ -n "$id" ] && local_ids["$id"]=1
done

new_count=0
while IFS=$'\t' read -r note_id note_name; do
  [ -z "$note_id" ] && continue
  # Skip if already tracked locally
  [ -n "${local_ids[$note_id]}" ] && continue

  # New note from Apple Notes - pull it
  safe_name=$(echo "$note_name" | sed 's/[\/:]/-/g' | head -c 60)
  local_file="$dir/${safe_name}.md"
  counter=1
  while [ -f "$local_file" ]; do
    local_file="$dir/${safe_name} ${counter}.md"
    counter=$((counter + 1))
  done

  html_content=$(read_note "$note_id")
  [ -z "$html_content" ] && continue
  markdown_body=$(echo "$html_content" | html_to_markdown)

  printf '---\napple_notes_id: "%s"\n---\n\n%s\n' "$note_id" "$markdown_body" > "$local_file"
  echo "  Pulled: $note_name → $(basename "$local_file")"
  new_count=$((new_count + 1))

done <<< "$notes_list"

echo ""
echo "=== Sync complete ($new_count new notes pulled) ==="
