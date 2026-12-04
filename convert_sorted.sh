#!/bin/bash

# === Einstellungen ===
INPUT_DIR="./vid"
OUTPUT_DIR="./converted"
CRF=30
PRESET=4

# === Ab hier nichts mehr ändern ===
INPUT_DIR="${INPUT_DIR%/}"
OUTPUT_DIR="${OUTPUT_DIR%/}"

mkdir -p "$OUTPUT_DIR"

# Alle relevanten Dateien rekursiv finden und nach Größe sortieren (kleinste zuerst)
mapfile -t files < <(
  find "$INPUT_DIR" -type f \( \
    -iname '*.mp4' -o -iname '*.mkv' -o -iname '*.avi' -o \
    -iname '*.mov' -o -iname '*.webm' -o -iname '*.m4v' -o \
    -iname '*.flv' -o -iname '*.wmv' -o -iname '*.ts' -o \
    -iname '*.mts' -o -iname '*.3gp' -o \
    -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.gif' \
  \) -printf '%s %p\n' | sort -n | cut -d' ' -f2-
)

if [ ${#files[@]} -eq 0 ]; then
  echo "Keine passenden Dateien gefunden."
  exit 0
fi

echo "Gefundene Dateien (kleinste zuerst): ${#files[@]}"
echo

for file in "${files[@]}"; do
  [ -f "$file" ] || continue

  # Relativen Pfad berechnen
  rel_path="${file#"$INPUT_DIR"/}"
  rel_dir=$(dirname "$rel_path")
  filename=$(basename "$file")
  extension="${filename##*.}"
  name="${filename%.*}"

  # Zielordner erstellen
  target_dir="$OUTPUT_DIR/$rel_dir"
  mkdir -p "$target_dir"

  size=$(du -h "$file" | cut -f1)

  # === JPG / JPEG / GIF → einfach verschieben ===
  if [[ "${extension,,}" == "jpg" || "${extension,,}" == "jpeg" || "${extension,,}" == "gif" ]]; then
    output="$target_dir/$filename"
    echo "→ Verschiebe Datei ($size): $rel_path"

    if mv -n "$file" "$output"; then
      echo "✓ Datei verschoben: $rel_path"
    else
      echo "✗ FEHLER beim Verschieben: $rel_path"
    fi
    echo
    continue
  fi

  # === Video → konvertieren ===
  output="$target_dir/${name}.mkv"
  echo "→ Konvertiere Video ($size): $rel_path"

  tmp_output="${output}.tmp.mkv"

  # Konvertierung
  if ffmpeg -n -i "$file" \
      -c:v libsvtav1 \
      -crf "$CRF" \
      -preset "$PRESET" \
      -pix_fmt yuv420p10le \
      -svtav1-params tune=0:enable-variance-boost=1 \
      -c:a libopus -b:a 96k \
      "$tmp_output"; then

    # Prüfung: Datei muss gültig sein
    if [ -s "$tmp_output" ] && \
       ffprobe -v error -select_streams v:0 \
               -show_entries stream=codec_name \
               -of csv=p=0 "$tmp_output" 2>/dev/null | grep -q .; then

      mv "$tmp_output" "$output"
      rm -f "$file"
      echo "✓ Fertig & Original gelöscht: $rel_path"
    else
      rm -f "$tmp_output"
      echo "✗ FEHLER: Ausgabedatei ungültig – Original bleibt erhalten: $rel_path"
    fi
  else
    rm -f "$tmp_output"
    echo "✗ FEHLER bei der Konvertierung – Original bleibt erhalten: $rel_path"
  fi

  echo
done

echo "Alle Dateien verarbeitet."
