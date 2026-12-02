#!/usr/bin/env bash
# PFG-Einreichfassung (Springer) aus den Markdown-Quellen. Braucht pandoc und LibreOffice.
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
sed 's#figures/\(fig[0-9]_[a-z]*\)\.svg#../figures/\1.png#g' Manuscript_PFG.md > "$tmp/ms.md"
pandoc "$tmp/ms.md" --resource-path=. --reference-doc=../reference_cageo.docx -o Manuscript_PFG.docx
pandoc Cover_Letter_PFG.md -o Cover_Letter_PFG.docx
soffice --headless --convert-to pdf --outdir . Manuscript_PFG.docx >/dev/null 2>&1
rm -rf "$tmp"
echo "-> Manuscript_PFG.docx/.pdf, Cover_Letter_PFG.docx"
