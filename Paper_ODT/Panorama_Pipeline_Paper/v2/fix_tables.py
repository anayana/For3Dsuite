#!/usr/bin/env python3
"""Tabellen im DOCX kompakt setzen: 8.5 pt, einfacher Zeilenabstand, volle Textbreite."""
import sys
from docx import Document
from docx.shared import Pt
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

d = Document(sys.argv[1])
for tb in d.tables:
    tblPr = tb._tbl.tblPr
    for el in tblPr.findall(qn("w:tblW")):
        tblPr.remove(el)
    w = OxmlElement("w:tblW"); w.set(qn("w:w"), "5000"); w.set(qn("w:type"), "pct")
    tblPr.append(w)
    for row in tb.rows:
        for cell in row.cells:
            for p in cell.paragraphs:
                pf = p.paragraph_format
                pf.line_spacing = 1.0
                pf.space_before = Pt(1); pf.space_after = Pt(1)
                for r in p.runs:
                    r.font.size = Pt(8.5)
d.save(sys.argv[1])
