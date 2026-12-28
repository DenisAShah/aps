# APS journals: Quarto extension

Formats a Quarto manuscript for American Phytopathological Society journals.
One draft gives three outputs:

- `aps-pdf`: PDF for initial submission
- `aps-docx`: Word for co-authors and the accepted version
- `aps-html`: web page with the APS citation style and "Fig. 1", "Eq. 1" wording. It does
  not have the title page, line numbers, or APS section order of the other two.

Rules follow the [APS Information for Authors](https://apsjournals.apsnet.org/page/authorinformation)
and the [APS Author Checklist](https://apsjournals.apsnet.org/pb-assets/APSjournals_AuthorChecklist-1586798789600.pdf).

You need Quarto 1.7 or later (tested on 1.7.34, 1.8.25, and 1.11.10) and a LaTeX
installation for the PDF. If you have no LaTeX, run `quarto install tinytex` once.

## 1. Try the example first

This shows that your computer can produce the files before you touch your draft.
In a terminal, change to this folder and render:

```
cd path/to/aps
quarto render template.qmd
```

You should get `template.pdf` and `template.docx`, 8 pages each, and `template.html`.

## 2. Add the format to your draft

Commit or back up your draft first.

**a. Install.** In Positron (RStudio or other IDE), open your manuscript project, then open a terminal.
You must be in the folder that holds `_quarto.yml`. Use one of these, not both:

```
quarto add DenisAShah/aps      # from GitHub
quarto add "path/to/aps"       # from a folder on your computer
```

Answer yes to the prompts. Each paper keeps its own copy, so repeat this step for
each paper.

Quarto chooses the install folder, and an extension cannot change it
([Quarto documentation](https://quarto.org/docs/extensions/distributing)):

| Installed from | Folder in your project |
|---|---|
| GitHub | `_extensions/DenisAShah/aps/` |
| A local folder | `_extensions/aps/` |

The APS formats work the same from either. If a project has both folders, delete one;
otherwise Quarto may use the older copy.

**b. Edit `_quarto.yml`.** Replace `html:` with `aps-html:` and `docx: default`
with the PDF and Word formats, and
delete any `pdf:` block and line-number LaTeX you may have added earlier:

```yaml
project:
  type: manuscript

manuscript:
  article: index.qmd

format:
  aps-html:
    comments:
      hypothesis: true
  aps-pdf: default
  aps-docx: default
  jats: default

execute:
  freeze: auto
```

Use `aps-html`, not `html`. Plain `html` does not use the extension, so references appear
in Quarto's default Chicago style (article titles in quotation marks and Title Case).

`freeze: auto` reruns code when the source changes. With `freeze: true`, a project
render keeps old results even after you edit a chunk.

**c. Edit the YAML at the top of `index.qmd`.**

- `index.qmd` is typically the name of the main Quarto document specified in `_quarto.yml` (under manuscript:); see [Creating a Manuscript Project](https://quarto.org/docs/manuscripts/components.html#create) in the Quarto documentation for more details.  
- Delete any `csl:` line, here and in `_quarto.yml`. The APS formats find `aps.csl`
  themselves, and a `csl:` line overrides that.
- If you have `number-sections: true`, change it to `false`; APS headings are unnumbered.
- List 3 to 10 keywords.
- Add:

```yaml
aps:
  journal: Phytopathology
  funding: "Agency Name Grant Number: 0000"   # delete if none
```

**d. Render.**

```
quarto render index.qmd                  # all formats in _quarto.yml
quarto render index.qmd --to aps-pdf     # PDF only
quarto render index.qmd --to aps-docx    # Word only
quarto render index.qmd --to aps-html    # HTML only
```

Use your own file name if the draft is not `index.qmd`. Inside a manuscript project
(a folder with `_quarto.yml`), `quarto render` without a file name also works; it
renders the whole project. Without `_quarto.yml`, you must give the file name.

In a manuscript project the files are in `_manuscript/`. Close the Word file before
rendering again; Word locks open files.

## 3. Check the result

### Automatic checks

The render log prints lines starting with `[aps]`. `ok` passes; `CHECK` needs a fix.
They cover title length, number of keywords, journal, corresponding author and
e-mail, abstract length and paragraph count, and footnotes.

To confirm the checks work, delete all but one keyword and render. You should see
`[aps]  CHECK  1 keywords (APS asks for 3 to 10)`. Then undo the change.

### Check by eye, in both PDF and Word

| Where | What you should see |
|---|---|
| Every page | Page number at left; first author and journal at right |
| Every page | Letter paper, 1-inch margins, 12-pt sans serif, double spacing |
| Text | Line numbers that do not restart on each page |
| Page 1 | Title, authors with "and" before the last, numbered affiliations, asterisk on the corresponding author, keywords |
| Page 2 | Abstract, then the keywords again |
| Text | "Fig. 1", "Fig. 2A", "Eq. 1", "Table 1"; "Figure 1" or "Equation 1" only at the start of a sentence |
| After the text | Literature Cited, one table per page, Figure Captions, one figure per page |
| Anywhere | No `??` and no `?@`, which mark a broken cross-reference or citation |

In the PDF, search for `??` and `?@`. In Word, also:

1. Press Ctrl+A, then F9 (Cmd+A, then Fn+F9 on a Mac) to update the page numbers.
2. Click in a paragraph and confirm Arial, 12 pt, and double line spacing.
3. Use Print Layout view; other views hide line numbers.
4. Check that equations are readable and that no figure is cut off.

## 4. Cross-references

| You want | You write |
|---|---|
| ... in Fig. 1 | `@fig-growth` |
| Figure 1 shows ... | `Figure [-@fig-growth] shows` |
| ... in Fig. 2A | `@fig-panels-1` |
| ... in Eq. 1 | `@eq-logit` |
| Equation 1 shows ... | `Equation [-@eq-logit] shows` |
| ... in Table 1 | `@tbl-fit` |
| See Materials and Methods | `[Materials and Methods](#sec-methods)` |

The last one needs a label on the heading: `## Materials and Methods {#sec-methods}`.
Figure, table, and equation labels must start with `fig-`, `tbl-`, and `eq-`.

The three APS formats set this wording, so you do not need a `crossref:` block.

In HTML, panels are cited as "Fig. 2 (A)" rather than "Fig. 2A".

## 5. Options

All go under `aps:` in the YAML of the draft.

| Option | Values | Effect |
|---|---|---|
| `journal` | text | Name in the page header |
| `running-author` | text | Header name; the first author if omitted |
| `funding` | text | Funding line on the title page |
| `stage` | `initial` (default), `final` | `final` leaves the images out and keeps the captions, for accepted papers whose figures are uploaded separately |
| `floats` | `end` (default), `inline` | `inline` leaves tables and figures where you wrote them, easier for co-authors to read |

## 6. Start a new paper

In an empty folder, this copies the example and installs the format. The `.qmd` file is named after the folder:

```
quarto use template DenisAShah/aps
```

## 7. Known limits

- Table text has no line numbers in either format. PDF table captions have none.
- In Word, equation numbers sit next to the equation, not at the right margin.
- Equations cannot be numbered 1a and 1b; an aligned group shares one number.
- Journal names print as they appear in your `.bib` file, so abbreviate them there
  (`journal` or `shortjournal`).
- `gt` tables are restyled in Word to 12-pt Arial with black horizontal rules.
  Custom `gt` colors and fonts may not carry over; check these tables by eye.
- Two same-year papers by the same authors are cited as "2012a, 2012b", not the
  APS form "2012a, b". See section 8.
- Setting your own `reference-doc` turns off the automatic Word header. To change
  Word styles, edit `aps-base.docx` in the installed extension folder, not
  `aps-reference.docx`.

## 8. Changes to the citation style

`aps.csl` is a modified copy of the
[American Phytopathological Society style](https://www.zotero.org/styles/american-phytopathological-society)
in the Zotero style repository, by Julian Onions and contributors. The original and
this copy are licensed under
[CC BY-SA 3.0](http://creativecommons.org/licenses/by-sa/3.0/).

**Version checked (24 December 2026).** The original on Zotero and the one on
[GitHub](https://github.com/citation-style-language/styles/blob/master/american-phytopathological-society.csl)
are the same apart from the date stamp. Both include the fixes in
[pull request 7131](https://github.com/citation-style-language/styles/pull/7131), which
came from [this Zotero forum thread](https://forums.zotero.org/discussion/116075/style-error-plant-disease).

### Changes based on the APS written rules

Source: [APS Information for Authors](https://apsjournals.apsnet.org/page/authorinformation).

| Where | Original | This version | APS rule |
|---|---|---|---|
| Same authors, Literature Cited | Sorted by title within the same authors | Sorted by year, then title | Chronological order |
| Same first author, in text | Smith et al. 2010; Smith and Jones 2022 | Smith and Jones 2022; Smith et al. 2010 | Order in the APS example |
| Same authors and year, in text | Could print 2012b before 2012a | 2012a always first | Follows from the above |

### Changes based on published APS references

APS gives no written format for books, chapters, theses, or reports. These follow the
reference lists of 12 papers from 2025 and 2026 in Phytopathology, Plant Disease,
Plant Health Progress, and PhytoFrontiers, for example
[PHYTO-03-25-0113-R](https://apsjournals.apsnet.org/doi/10.1094/PHYTO-03-25-0113-R),
[PDIS-01-26-0067-FE](https://apsjournals.apsnet.org/doi/10.1094/PDIS-01-26-0067-FE), and
[PHP-02-25-0058-DG](https://apsjournals.apsnet.org/doi/10.1094/PHP-02-25-0058-DG).

| Where | Original | This version |
|---|---|---|
| Publisher | St. Paul, MN: American Phytopathological Society | American Phytopathological Society, St. Paul, MN |
| Edition | Plant Pathology. 5th ed. | Plant Pathology, 5th ed. |
| Chapter | In Book Title, eds. Jean B. Ristaino and Angela Records. City: Publisher, pp. 239–266. | Pages 239-266 in: Book Title. J. B. Ristaino and A. Records, eds. Publisher, City. |
| Thesis | Title only; degree and university missing | Title. Ph.D. thesis. University, City. |
| Report | Number and DOI missing | Title. Number. Institution, City. DOI or URL |
| Page range | 702–714 (en dash) | 702-714 (hyphen, full numbers) |
| Article DOI | Always printed | Printed only if volume or pages are missing (early online, preprint) |
| Book or chapter DOI | Always printed | Printed only if a book has no publisher or a chapter has no pages |
| Access date | 27 Oct 2025 | 27 October 2025 |
| URL without access date | Not printed | Printed for web pages and reports |
| Book titles | Italic | Roman |
| End of DOI or URL | Period added | No period, so the link stays intact |

**Italics.** In this version, only Latin names are italic.

**DOI.** To print a DOI for every article, replace the line
`<if variable="volume page" match="all"/>` in `aps.csl` with
`<if variable="DOI"><text macro="doi"/></if>`.

### What to check in your `.bib` file

The style prints what the entry contains, so:

- Abbreviate journal names, but not one-word names: `journal = {Plant Dis.}`.
- Italicize Latin names and protect their capitals:
  `title = {Epidemics of {\emph{Fusarium graminearum}}}`.
- Protect book titles with double braces to keep their capitals:
  `title = {{The Study of Plant Disease Epidemics}}`.
- Give theses a type, or they print as "PhD thesis" or "Master's thesis":
  `type = {Ph.D. thesis}` or `type = {M.S. thesis}`.
- Give books and chapters an `address`, for example `address = {St. Paul, MN}`.
- APS asks for software to be named in the text with its version and developer, not
  listed in Literature Cited. Many published papers list R anyway.

### Not fixed

**"2012a, b".** APS shortens "2012a, 2012b" to "2012a, b". The style
language has a setting for this (`collapse="year-suffix"`), but with Quarto's citation
processor it prints "2010; 2012a, b" where APS has "2010, 2012a, b", and it garbles
citations that include a page number. This version keeps the original's
`collapse="year"`, which is longer but correct. If the journal asks, shorten these
by hand in the final Word file.

To check the order yourself, cite a one-author, a two-author, and a three-author
paper with the same first author in one bracket, for example `[@a; @b; @c]`.

## Files

| File in `_extensions/aps/` | Purpose |
|---|---|
| `_extension.yml` | Settings for the three formats |
| `aps.lua` | Title page, section order, checks |
| `word-panels.lua` | Fits side-by-side panels in Word |
| `header.tex` | PDF fonts, spacing, line numbers, header |
| `aps-base.docx` | Word styles |
| `aps.csl` | Citation style, modified from the Zotero repository version; see section 8 |
