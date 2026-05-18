# Pull all notes from an Apple Notes folder to a local directory
folder_name="${args[--folder]}"
output_dir="${args[--output]}"

if [ -z "$folder_name" ]; then
  echo "Error: --folder is required" >&2
  exit 1
fi

if [ -z "$output_dir" ]; then
  output_dir="."
fi

mkdir -p "$output_dir"

echo "Listing notes in Apple Notes folder: $folder_name"
notes_list=$(list_notes "$folder_name")

if [ -z "$notes_list" ]; then
  echo "No notes found in folder '$folder_name'"
  exit 0
fi

# Build a map of existing local files by their apple_notes_id
declare -A local_ids
for file in "$output_dir"/*.md; do
  [ -f "$file" ] || continue
  content=$(cat "$file")
  id=$(get_id_from_frontmatter "$content" 2>/dev/null) || true
  if [ -n "$id" ]; then
    local_ids["$id"]="$file"
  fi
done

count=0
while IFS=$'\t' read -r note_id note_name; do
  [ -z "$note_id" ] && continue

  # Check if we already have this note locally
  if [ -n "${local_ids[$note_id]}" ]; then
    local_file="${local_ids[$note_id]}"
    echo "Updating: $note_name → $(basename "$local_file")"
  else
    # Create new local file
    # Sanitize filename
    safe_name=$(echo "$note_name" | sed 's/[\/:]/-/g' | head -c 60)
    local_file="$output_dir/${safe_name}.md"
    # Avoid overwriting
    counter=1
    while [ -f "$local_file" ]; do
      local_file="$output_dir/${safe_name} ${counter}.md"
      counter=$((counter + 1))
    done
    echo "New: $note_name → $(basename "$local_file")"
  fi

  # Read note content from Apple Notes
  html_content=$(read_note "$note_id")
  if [ -z "$html_content" ]; then
    echo "  Warning: Could not read content, skipping" >&2
    continue
  fi

  # Convert to markdown
  markdown_body=$(echo "$html_content" | html_to_markdown)

  # Build frontmatter
  frontmatter="---
apple_notes_id: \"$note_id\"
---"

  # Write file
  printf '%s\n\n%s\n' "$frontmatter" "$markdown_body" > "$local_file"
  count=$((count + 1))

done <<< "$notes_list"

echo "Done: $count notes synced from '$folder_name' to $output_dir"
