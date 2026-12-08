#!/usr/bin/env bash
# Fassung v2 (journalneutral, erweiterte Evaluation). Braucht pandoc und LibreOffice.
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
sed 's#figures/\(fig[0-9]_[a-z]*\)\.svg#../figures/\1.png#g' Manuscript_v2.md > "$tmp/ms.md"
pandoc "$tmp/ms.md" --resource-path=. --reference-doc=../reference_cageo.docx -o Manuscript_v2.docx
python3 fix_tables.py Manuscript_v2.docx
soffice --headless --convert-to pdf --outdir . Manuscript_v2.docx >/dev/null 2>&1
rm -rf "$tmp"
echo "-> Manuscript_v2.docx/.pdf"
