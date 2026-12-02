#!/usr/bin/env bash
# TVC-Einreichfassung (Earth Science Informatics, Springer) aus den Markdown-Quellen. Braucht pandoc und LibreOffice.
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
sed 's#figures/\(fig[0-9]_[a-z]*\)\.svg#../figures/\1.png#g' Manuscript_TVC.md > "$tmp/ms.md"
pandoc "$tmp/ms.md" --resource-path=. --reference-doc=../reference_cageo.docx -o Manuscript_TVC.docx
pandoc Cover_Letter_TVC.md -o Cover_Letter_TVC.docx
soffice --headless --convert-to pdf --outdir . Manuscript_TVC.docx >/dev/null 2>&1
rm -rf "$tmp"
echo "-> Manuscript_TVC.docx/.pdf, Cover_Letter_TVC.docx"
