#!/usr/bin/env python3
"""paperC_ejfr.py -- Einreichfassung von Paper C fuer das European Journal of Forest Research.

Vorgaben (Springer, 'For Authors and Editors', EJFR): Abstract 150-250 Woerter, hoechstens fuenf
Keywords, Abschnitte Introduction, Materials and methods, Results, Discussion, Conclusions;
Acknowledgements nach dem Text und vor den References; nach den References Bildunterschriften,
dann Abbildungen. Literatur alphabetisch, DOIs als Link; Zitate Name Jahr ohne Komma.

  python scripts/paperC_ejfr.py   -> Paper_ODT/Forst_Benchmark_Paper/EJFR/Manuscript_EJFR.{md,docx}
"""
import re
import subprocess
from pathlib import Path

P = Path(__file__).resolve().parents[1] / "Paper_ODT" / "Forst_Benchmark_Paper"
OUT = P / "EJFR"


def section(s, name):
    i = s.index(f"## {name}")
    j = s.find("\n## ", i + 3)
    return s[i:j if j > 0 else len(s)].split("\n", 1)[1].strip()


def cite_style(t):
    # (Laino et al., 2024) -> (Laino et al. 2024); Kåsa, 1976 -> Kåsa 1976
    return re.sub(r"((?:et al\.)|(?:[A-ZÅÄÖÜ][\wÀ-ÿ'\-]+)),\s+(\d{4}[a-c]?\b)", r"\1 \2", t)


def ref_springer(e):
    """'- Abegg, M., Kükenbrink, D., ..., 2017. Title. Journal 8(6), 184. https://doi...'
    -> 'Abegg M, Kükenbrink D, ... (2017) Title. Journal 8(6):184. https://doi...'"""
    e = " ".join(e[2:].split())
    m = re.match(r"(.+?),\s+(\d{4}[a-c]?)\.\s+(.*)$", e)
    authors, year, rest = m.groups()
    parts = [a.strip() for a in re.split(r",\s*(?=[A-ZÅÄÖÜÉ][\wÀ-ÿ'\- ]+,\s*[A-Z])|,\s*(?=et al\.)|,\s*(?=the )", authors)]
    out = []
    for a in parts:
        if a.startswith("et al") or a.startswith("the "):
            out.append(a.rstrip(".") if a.startswith("the ") else "et al"); continue
        sur, ini = a.split(",", 1)
        out.append(f"{sur.strip()} {ini.replace('.', '').replace(' ', '').strip()}")
    au = ", ".join(x for x in out if x != "et al") + (" et al" if "et al" in out else "")
    rest = re.sub(r"(\d+(?:\([^)]*\))?),\s+(\S+?)\.(\s+https://doi|$)", r"\1:\2.\3", rest)
    out = f"{au} ({year}) {rest}"
    # Namen mit kleinem Praefix bzw. Akzent-Grossbuchstaben, die die Trennung oben verfehlt
    return (out.replace("Maas H-G,vonOheimb,G", "Maas H-G, von Oheimb G")
               .replace("Novo Pérez MA,Álvarez-González,JG", "Novo Pérez MA, Álvarez-González JG"))

# Hoechstens 9 Darstellungen (EJFR): 7 Abbildungen + 2 Tabellen im Text, Rest ins Online-Supplement.
FIG_MAP = {1: "1", 2: "2", 3: "S1", 4: "S2", 5: "3", 6: "4", 7: "5", 8: "6", 9: "7"}
TAB_MAP = {1: "S1", 2: "1", 3: "S2", 4: "S3", 5: "S4", 6: "2"}


def renumber(t):
    t = t.replace("(Figs. 3 and 6)", "(Fig. 4; Fig. S1)")
    t = re.sub(r"Supplementary\s+Section S1", "Online Resource 1, Section S1", t)
    t = re.sub(r"Fig\. (\d)(?![0-9])", lambda m: f"Fig. @{FIG_MAP[int(m.group(1))]}", t)
    t = re.sub(r"Table (\d)(?![0-9])", lambda m: f"Table @{TAB_MAP[int(m.group(1))]}", t)
    t = re.sub(r"\*\*Figure (\d)\.\*\*", lambda m: f"**Fig. @{FIG_MAP[int(m.group(1))]}**", t)
    t = re.sub(r"\*\*Table (\d)\.\*\*", lambda m: f"**Table @{TAB_MAP[int(m.group(1))]}**", t)
    return t.replace("@", "")


def split_tables(sec):
    return {int(n): ("**Table " + n + ".**" + b).strip()
            for n, b in re.findall(r"\*\*Table (\d)\.\*\*(.*?)(?=\n\*\*Table \d\.\*\*|\Z)", sec, re.S)}



def main():
    s = (P / "Manuscript_EN.md").read_text()
    title = s.splitlines()[0].lstrip("% ").strip()
    abstract = section(s, "Abstract").split("**Keywords")[0].strip()
    body = s[s.index("## 1. Introduction"):s.index("## Code availability")]
    body = body.replace("## 2. Methods", "## 2. Materials and methods")
    body = renumber(cite_style(body))
    allfigs = re.findall(r"!\[(\*\*Figure (\d)\.\*\*.*?)\]\((figures/[^)]+)\)", section(s, "Figures"), re.S)
    figs = sorted([(renumber(c), FIG_MAP[int(n)], f) for c, n, f in allfigs if not FIG_MAP[int(n)].startswith("S")],
                  key=lambda x: int(x[1]))
    sfigs = [(renumber(c), FIG_MAP[int(n)], f) for c, n, f in allfigs if FIG_MAP[int(n)].startswith("S")]
    caps = "\n\n".join(cite_style(" ".join(c.split())) for c, n, f in figs)
    figblocks = "\n\n".join(f"![]({f}){{width=16cm}}\n\n**Fig. {n}**\n\n\\newpage" for c, n, f in figs)
    tabs = split_tables(section(s, "Tables"))
    intab = sorted([(TAB_MAP[n], renumber(t)) for n, t in tabs.items() if not TAB_MAP[n].startswith("S")])
    stab = sorted([(TAB_MAP[n], renumber(t)) for n, t in tabs.items() if TAB_MAP[n].startswith("S")])
    tables = "## Tables\n\n" + "\n\n".join(cite_style(t) for _, t in intab)
    sup = (P / "Supplementary_EN.md").read_text().replace("# Supplementary material", "# Online Resource 1")
    sup = cite_style(sup) + "\n\n## Supplementary figures\n\n" + "\n\n".join(
        f"![{cite_style(' '.join(c.split()))}]({f}){{width=16cm}}" for c, n, f in sfigs)
    sup += "\n\n## Supplementary tables\n\n" + "\n\n".join(cite_style(t) for _, t in stab) + "\n"
    refs_raw = re.split(r"\n(?=- )", section(s, "References"))
    refs = "\n\n".join(ref_springer(e) for e in refs_raw if e.startswith("- "))
    data = cite_style((section(s, "Data availability") + " " + section(s, "Code availability")).replace("\n", " "))
    md = f"""---
title: "{title}"
---

**Angel Naya**

Independent Researcher, Berlin, Germany

Corresponding author: Angel Naya, angel.naya@posteo.de

## Abstract

{abstract}

**Keywords** Terrestrial laser scanning · Mobile laser scanning · Diameter at breast height · Occlusion · Forest inventory

{body.strip()}

## Acknowledgements

{section(s, "Acknowledgements")}

## Declarations

**Funding** {section(s, "Funding")}

**Competing interests** The author declares no competing interests.

**Author contributions** Angel Naya: conceptualization, methodology, software, formal analysis, investigation, data curation, visualization, writing – original draft, writing – review and editing.

**Data availability** {data}

**Use of generative AI** During the preparation of this work the author used Claude (Anthropic) to assist with programming, data analysis and drafting of the text. The author reviewed and edited all content and takes full responsibility for the publication.

**Ethics approval** Not applicable.

## References

{refs}

## Figure captions

{caps}

\\newpage

{figblocks}

{tables}
"""
    OUT.mkdir(exist_ok=True)
    (OUT / "Manuscript_EJFR.md").write_text(md)
    (OUT / "Online_Resource_1_EJFR.md").write_text(sup)
    for f in ("Manuscript_EJFR", "Online_Resource_1_EJFR"):
        subprocess.run(["pandoc", f"EJFR/{f}.md", "--resource-path=.", "-o", f"EJFR/{f}.docx"], cwd=P, check=True)
    print("->", OUT / "Manuscript_EJFR.docx")


if __name__ == "__main__":
    main()
