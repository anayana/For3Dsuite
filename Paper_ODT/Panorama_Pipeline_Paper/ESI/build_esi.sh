#!/usr/bin/env bash
# ESI-Einreichfassung (Earth Science Informatics, Springer) aus den Markdown-Quellen. Braucht pandoc und LibreOffice.
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
sed 's#figures/\(fig[0-9]_[a-z]*\)\.svg#../figures/\1.png#g' Manuscript_ESI.md > "$tmp/ms.md"
pandoc "$tmp/ms.md" --resource-path=. --reference-doc=../reference_cageo.docx -o Manuscript_ESI.docx
pandoc Cover_Letter_ESI.md -o Cover_Letter_ESI.docx
soffice --headless --convert-to pdf --outdir . Manuscript_ESI.docx >/dev/null 2>&1
rm -rf "$tmp"
echo "-> Manuscript_ESI.docx/.pdf, Cover_Letter_ESI.docx"
