#!/usr/bin/env bash
# Fassung The Photogrammetric Record (Wiley). Braucht pandoc und LibreOffice.
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
sed 's#figures/\(fig[0-9]_[a-z]*\)\.svg#../figures/\1.png#g' Manuscript_PhotRec.md > "$tmp/ms.md"
pandoc "$tmp/ms.md" --resource-path=. --reference-doc=../reference_cageo.docx -o Manuscript_PhotRec.docx
python3 ../v2/fix_tables.py Manuscript_PhotRec.docx
soffice --headless --convert-to pdf --outdir . Manuscript_PhotRec.docx >/dev/null 2>&1
rm -rf "$tmp"
echo "-> Manuscript_PhotRec.docx/.pdf"
