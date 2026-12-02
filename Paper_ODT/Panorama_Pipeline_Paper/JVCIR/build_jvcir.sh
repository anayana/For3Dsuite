#!/usr/bin/env bash
# JVCIR-Einreichfassung (Elsevier). Braucht pandoc und LibreOffice.
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
sed 's#figures/\(fig[0-9]_[a-z]*\)\.svg#../figures/\1.png#g' Manuscript_JVCIR.md > "$tmp/ms.md"
pandoc "$tmp/ms.md" --resource-path=. --reference-doc=../reference_cageo.docx -o Manuscript_JVCIR.docx
pandoc Highlights.md -o Highlights.docx
pandoc Cover_Letter_JVCIR.md -o Cover_Letter_JVCIR.docx
soffice --headless --convert-to pdf --outdir . Manuscript_JVCIR.docx >/dev/null 2>&1
rm -rf "$tmp"
echo "-> Manuscript_JVCIR.docx/.pdf, Highlights.docx, Cover_Letter_JVCIR.docx"
