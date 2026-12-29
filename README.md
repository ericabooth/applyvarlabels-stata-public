# applyvarlabels - apply Stata variable labels from an Excel/CSV crosswalk

`applyvarlabels` labels the variables in memory from a two-column (Variable,
Label) crosswalk in an Excel workbook or a CSV file. It matches labels to variables
by name, never by position. It writes a capture-guarded relabel do-file, runs it,
and prints an inventory of whatever did not line up.

## When to use it

Suppose you have a dataset with 100+ variables, none of them labeled, and a
separate spreadsheet that lists each variable name beside its label
([Statalist thread 1768839](https://www.statalist.org/forums/forum/general-stata-discussion/general/1768839)).
The intuitive loop fails:

```stata
import excel "labels.xlsx", sheet("var_labels") firstrow clear
levelsof Label, local(labels)     // <-- returns the labels sorted ALPHABETICALLY
use mydata, clear
ds _all
tokenize `r(varlist)'
foreach x of local labels {       // <-- so the wrong label lands on each variable
    lab var `1' "`x'"
    macro shift
}
```

`levelsof` returns the distinct labels sorted alphabetically, so pairing them
with the variables by position puts them in the wrong order. `applyvarlabels`
pairs them by name:

```stata
import excel "survey.xlsx", sheet("data") firstrow clear   // your unlabeled data
applyvarlabels using "survey.xlsx", sheet("var_labels")     // its labels, applied
```

```
------------------------------------------------------------------------
applyvarlabels  -  survey.xlsx
------------------------------------------------------------------------
labels applied: 13 of 14 variables in memory

crosswalk rows with no matching variable (2):
  q7_other income_2019

variables in memory with no crosswalk row (1):
  notes

the relabel do-file:
  >> click to VIEW the capture-guarded relabel do-file
  >> click to VIEW this inventory
------------------------------------------------------------------------
```

## What it does

1. Reads the crosswalk in row order from an `.xlsx`/`.xls` workbook or a
   `.csv`/`.tsv`/`.txt` file, in its own [frame](https://www.stata.com/help.cgi?frames),
   so your data in memory are never touched.
2. Matches each label to its variable by name (exact, or case-insensitively
   with `nocase`). Variable-name abbreviation is turned off during matching, so
   a crosswalk row `inc` is never matched to a variable named `income`.
3. Writes a relabel do-file with one `capture label variable` line per match.
   Because of `capture`, a variable that is named in the crosswalk but absent from
   the data is skipped without an error, so you can rerun the file on any dataset
   that shares the names.
4. Runs the do-file to apply the labels, unless you add `norun`.
5. Prints an inventory on screen and writes it to a viewable `.smcl` file. The
   inventory lists crosswalk rows with no such variable and variables in memory
   with no crosswalk row. It also notes duplicate rows, empty-label rows, and
   labels past Stata's 80-character limit.

To keep the generated do-file, name it with `dofile()` and commit it next to your
data-cleaning code.

## Install

`applyvarlabels` needs Stata 16 or newer and no other Stata packages. It installs
the command and its help file.

```stata
ssc install applyvarlabels
```

To install the development version from this repository instead:

```stata
net install applyvarlabels, from("https://raw.githubusercontent.com/ericabooth/applyvarlabels-stata-public/main/") replace
help applyvarlabels
```

To get the worked example and the example workbook as well, `net get` the
ancillary files:

```stata
net get applyvarlabels, from("https://raw.githubusercontent.com/ericabooth/applyvarlabels-stata-public/main/")
do example_applyvarlabels.do
```

## The example workbook

`example_varlabels.xlsx` (regenerate with `python3 make_example_varlabels.py`,
which needs the Python package openpyxl; the script is in the GitHub repository
and is not installed by `net install` or `net get`) has two sheets, laid out the way
these data arrive:

- `data` is the unlabeled dataset. The first row has the variable names, and the
  rows below have the values.
- `var_labels` is the crosswalk. It has a `Variable` column and a `Label` column,
  with one variable per row.

The crosswalk has mismatches so that both lists in the inventory have entries.
Two rows (`q7_other`, `income_2019`) name variables not in the data, and one data variable (`notes`) is missing from the crosswalk. The labels also
include an apostrophe and an ampersand.

## Quick start

```stata
* headline case: data in memory, crosswalk on its own sheet
import excel using "survey.xlsx", sheet("data") firstrow clear
applyvarlabels using "survey.xlsx", sheet("var_labels")
```

```stata
* crosswalk columns named something else
applyvarlabels using "labels.xlsx", variable(varname) label(description)
```

```stata
* a CSV crosswalk; importer is chosen from the extension
applyvarlabels using "labels.csv"
```

```stata
* names that differ only in case
applyvarlabels using "labels.xlsx", nocase
```

```stata
* keep the relabel do-file; dry-run first, inspect, then apply
applyvarlabels using "labels.xlsx", norun dofile("relabel_survey.do") replace
do "relabel_survey.do"
```

## Syntax

```
applyvarlabels using crosswalkfile [, variable(name) label(name) sheet(name)
    nocase dofile(filename) norun smcl(filename) replace]
```

`crosswalkfile` is the Excel or delimited file with a variable-name column and a
label column. The dataset to label must already be in memory. See
`help applyvarlabels` for every option.

## Stored results

| Result | Meaning |
| ------ | ------- |
| `r(N_variables)` | variables in memory |
| `r(N_applied)` | variables that received a label |
| `r(N_nomatch)` | crosswalk rows with no matching variable |
| `r(N_nolabel)` | variables in memory with no crosswalk row |
| `r(N_normalized)` | labels altered for Stata (straight quotes, backticks, line breaks, tabs) |
| `r(N_long)` | labels over 80 characters (truncated by Stata) |
| `r(applied)` | variables that received a label |
| `r(nomatch)` | crosswalk names not found in memory |
| `r(nolabel)` | variables in memory with no crosswalk row |
| `r(dups)` | variables named more than once (last label wins) |
| `r(blanks)` | variables whose crosswalk label cell was empty |
| `r(normalized)` | variables whose label was altered for Stata (curly quotes, apostrophes, spaces for line breaks and tabs) |
| `r(dofile)` | path of the generated relabel do-file |
| `r(smcl)` | path of the inventory `.smcl` file |

## Design notes

- Matching is exact by default, because Stata is case-sensitive. With `nocase`,
  letter case is ignored, and the generated do-file uses the variable's real
  spelling so that its `capture` lines find the variable. Leading and trailing
  spaces in the crosswalk are trimmed.
- Stata caps labels at 80 characters. Longer labels are applied truncated and
  counted in `r(N_long)`.
- Apostrophes, ampersands, and dollar signs in labels are preserved. (A `$name` is
  escaped in the generated do-file so it is not macro-expanded when the file runs.)
- Some characters are replaced before the label is written, and the affected
  variables are listed in `r(normalized)`. A straight double quote (`"`) becomes a
  curly quote. A backtick (`` ` ``), which would start a macro reference when the
  do-file runs, becomes an apostrophe. A line break inside a cell (Excel Alt+Enter)
  or a tab becomes a space.
- A `.csv` crosswalk is read with `bindquote(strict)`, so a quoted multi-line
  label stays in one cell. A delimited file that is valid UTF-8 is read as UTF-8.
- If the do-file stops part way, `applyvarlabels` rechecks the labels on the data,
  so `r(N_applied)` counts only those applied. Your `varabbrev` setting is restored
  on every exit.
- Only variable labels change, and only for matched variables. The data keep their
  observations, sort order, and variable order.
- The crosswalk can list more variables than the data have (variables dropped
  upstream, a superset codebook). The labels are applied to the variables that are
  present, and the extra rows are reported in `r(nomatch)` without an error.

## Changes

- **1.0.6** (2026-12-27): when two crosswalk columns differ only in case, the
  one spelled as in `variable()` or `label()` is read. A label may begin with an
  apostrophe and hold a closing parenthesis. `dofile()` and `smcl()` may not
  name the crosswalk file.
- **1.0.5** (2026-12-27): a tab inside a label becomes a space and is listed in
  `r(normalized)`. A label may begin with an apostrophe and hold `//` or `/*`.
  `nocase` also covers accented letters.
- **1.0.4** (2026-12-27): a `.csv` crosswalk saved as UTF-8 keeps its accented
  letters. A label may have a backslash before a dollar sign. `r(nolabel)` lists
  only the variables that have no crosswalk row; a variable whose label cell is
  empty is in `r(blanks)`.
- **1.0.3** (2026-12-25): a label may have a double quote beside an apostrophe.
- **1.0.2** (2026-12-24): a backtick may be the last character of a label; it is
  replaced by an apostrophe, like any other backtick.
- **1.0.1** (2026-11-09): a line break inside a crosswalk label becomes a space
  and is listed in `r(normalized)`. In a `.csv` crosswalk, a quoted label may
  span several lines. Your `varabbrev` setting is restored on every exit.
- **1.0.0** (2026-07-18): first public release.

## Author and license

Eric A. Booth, Sr Researcher, Texas 2036 (eric.a.booth@gmail.com).

MIT. See [LICENSE](LICENSE). Copyright (c) 2026 Eric A. Booth.
