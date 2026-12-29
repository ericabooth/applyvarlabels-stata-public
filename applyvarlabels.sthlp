{smcl}
{* *! version 1.0.6  2026-12-27}{...}
{viewerjumpto "Syntax" "applyvarlabels##syntax"}{...}
{viewerjumpto "Description" "applyvarlabels##description"}{...}
{viewerjumpto "Output" "applyvarlabels##output"}{...}
{viewerjumpto "Options" "applyvarlabels##options"}{...}
{viewerjumpto "Examples" "applyvarlabels##examples"}{...}
{viewerjumpto "Stored results" "applyvarlabels##results"}{...}
{viewerjumpto "Remarks" "applyvarlabels##remarks"}{...}
{viewerjumpto "Author" "applyvarlabels##author"}{...}

{title:Title}

{p2colset 5 23 25 2}{...}
{p2col :{cmd:applyvarlabels} {hline 2}}Label the variables in memory from a two-column (Variable, Label) crosswalk in Excel or CSV{p_end}
{p2colreset}{...}


{marker syntax}{...}
{title:Syntax}

{p 8 18 2}
{cmd:applyvarlabels} {cmd:using} {it:crosswalkfile} [{cmd:,} {it:options}]

{pstd}
{it:crosswalkfile} is a {cmd:.xlsx}/{cmd:.xls} workbook or a {cmd:.csv}/{cmd:.tsv}/{cmd:.txt}
file with one row per variable: a column of variable names and a column of the
labels to apply.  The dataset to label must already be in memory.

{synoptset 22 tabbed}{...}
{synopthdr}
{synoptline}
{syntab :Crosswalk layout}
{synopt :{cmdab:v:ariable(}{it:name}{cmd:)}}column holding the variable names; default {cmd:variable(Variable)}{p_end}
{synopt :{cmdab:l:abel(}{it:name}{cmd:)}}column holding the labels; default {cmd:label(Label)}{p_end}
{synopt :{cmd:sheet(}{it:name}{cmd:)}}worksheet holding the crosswalk (Excel only); default is the first sheet{p_end}
{synopt :{cmd:nocase}}match crosswalk names to variables ignoring case{p_end}

{syntab :Output and control}
{synopt :{cmdab:do:file(}{it:filename}{cmd:)}}write the generated relabel do-file here and keep it; default is a temp-dir file{p_end}
{synopt :{cmd:norun}}write the relabel do-file but do not apply the labels{p_end}
{synopt :{cmd:smcl(}{it:filename}{cmd:)}}write the inventory to this {cmd:.smcl} file; default is a temp-dir file{p_end}
{synopt :{cmd:replace}}overwrite an existing {cmd:dofile()} or {cmd:smcl()} file{p_end}
{synoptline}
{p2colreset}{...}


{marker description}{...}
{title:Description}

{pstd}
{cmd:applyvarlabels} labels the variables in memory from a crosswalk, which is
an Excel or delimited file that lists each variable name beside its label.
Labels are matched to variables by name, never by position.{p_end}

{pstd}
Use it when you have a dataset with many variables, none of them labeled, and a
separate spreadsheet of names and labels
({browse "https://www.statalist.org/forums/forum/general-stata-discussion/general/1768839":Statalist thread 1768839}).
A loop that takes the labels from {helpb levelsof} and steps through the
variables with {helpb tokenize} puts the wrong label on the wrong variable.
{cmd:levelsof} returns the distinct labels sorted alphabetically, so pairing
them with the variables by position puts them in the wrong order.{p_end}

{pstd}
{cmd:applyvarlabels} reads the crosswalk in row order and then does the
following:{p_end}

{phang2}1. It writes a relabel do-file with one {cmd:capture label variable}
line for each matched variable.  Crosswalk rows with no such variable are
reported and are not written to the do-file.  Because of {cmd:capture}, you
can rerun the file on other data that share the names: a variable that is
missing there is skipped without an error.{p_end}

{phang2}2. It runs the do-file to apply the labels to the data in memory, unless
you specify {cmd:norun}.{p_end}

{phang2}3. It prints an inventory of the crosswalk rows with no such variable and
of the variables in memory with no crosswalk row.  The inventory is also written
to a {cmd:.smcl} file that you can view.{p_end}

{pstd}
The data in memory are never sorted, dropped, or reordered.  The crosswalk is
read in its own {helpb frames:frame}, and only the variable labels
change.{p_end}

{pstd}
{cmd:applyvarlabels} requires Stata 16 or newer.{p_end}


{marker output}{...}
{title:Output}

{pstd}
Labels are applied in place to the variables whose names match the crosswalk.
Type {helpb describe} to see them.{p_end}

{pstd}
The relabel do-file has one {cmd:capture label variable} line for each match.
It runs {cmd:set varabbrev off} before those lines and restores your setting
after them, so an abbreviated name can never resolve to the wrong variable.
Name the file with {cmd:dofile()} to keep it with your data-cleaning code.  Its
path is stored in {cmd:r(dofile)} and is printed as a link that you can click to
view the file.{p_end}

{pstd}
The inventory lists crosswalk rows with no such variable ({cmd:r(nomatch)}) and
variables with no crosswalk row ({cmd:r(nolabel)}).  It also notes duplicate
rows, empty-label rows, and labels past Stata's 80-character limit.  The path of
the {cmd:.smcl} file with the full inventory is stored in {cmd:r(smcl)}.{p_end}


{marker options}{...}
{title:Options}

{phang}{cmd:variable(}{it:name}{cmd:)} and {cmd:label(}{it:name}{cmd:)} name the
two crosswalk columns.  The defaults, {cmd:Variable} and {cmd:Label}, are
matched case-insensitively, so a header of {cmd:variable} or {cmd:VARIABLE}
also works.  If two columns differ only in case, the one spelled as you typed
it is read.{p_end}

{phang}{cmd:sheet(}{it:name}{cmd:)} selects the worksheet that holds the
crosswalk, for an Excel workbook whose crosswalk is not on the first sheet
(for example, a workbook whose first sheet is the data and whose second is the
labels).  For a delimited file, it is ignored with a note.{p_end}

{phang}{cmd:nocase} matches a crosswalk name to a variable ignoring case, so
{cmd:AgeYears} in the spreadsheet finds {cmd:ageyears} in the data.  The
generated do-file uses the variable's own spelling, so its {cmd:capture} lines
find the variable.  An exact match is used first; if several variables differ from
the crosswalk name only in case, the last of them gets the label.  Without this
option, matching is exact.{p_end}

{phang}{cmd:dofile(}{it:filename}{cmd:)} writes the relabel do-file to a path
you choose and keeps it; a {cmd:.do} suffix is added if you omit it.  Without
this option the file is written to a temporary directory, where you can view it
during the session until the next run overwrites it.  Use {cmd:replace} to overwrite an
existing named file.{p_end}

{phang}{cmd:norun} writes the relabel do-file but does not apply the labels.
You can inspect or edit the file and then {cmd:do} it yourself.  The inventory
still reports which names match and which do not.{p_end}

{phang}{cmd:smcl(}{it:filename}{cmd:)} writes the inventory to a {cmd:.smcl}
file you name (a {cmd:.smcl} suffix is added if omitted); {cmd:replace}
overwrites it.  By default, the inventory is written to a file in a temporary
directory, and a link to view it is printed.{p_end}

{phang}{cmd:replace} permits {cmd:applyvarlabels} to overwrite an existing
{cmd:dofile()} or {cmd:smcl()} target.  Without it, an existing file is left
alone and the command exits with return code 602.  Neither file may be the
crosswalk itself; that stops the command with return code 198.{p_end}


{marker examples}{...}
{title:Examples}

{pstd}Data in memory, crosswalk on its own sheet:{p_end}
{phang2}{cmd:. import excel using "survey.xlsx", sheet("data") firstrow clear}{p_end}
{phang2}{cmd:. applyvarlabels using "survey.xlsx", sheet("var_labels")}{p_end}

{pstd}Crosswalk columns named something other than Variable/Label:{p_end}
{phang2}{cmd:. applyvarlabels using "labels.xlsx", variable(varname) label(description)}{p_end}

{pstd}A CSV crosswalk (importer chosen from the extension):{p_end}
{phang2}{cmd:. applyvarlabels using "labels.csv"}{p_end}

{pstd}Names that differ only in case:{p_end}
{phang2}{cmd:. applyvarlabels using "labels.xlsx", nocase}{p_end}

{pstd}Keep the relabel do-file:{p_end}
{phang2}{cmd:. applyvarlabels using "labels.xlsx", dofile("relabel_survey.do") replace}{p_end}

{pstd}Write the relabel do-file without applying the labels, inspect it, and then
run it:{p_end}
{phang2}{cmd:. applyvarlabels using "labels.xlsx", norun dofile("relabel_preview.do") replace}{p_end}
{phang2}{cmd:. do "relabel_preview.do"}{p_end}

{pstd}The example do-file {cmd:example_applyvarlabels.do} uses the workbook
{cmd:example_varlabels.xlsx}, which has crosswalk rows with no matching variable
and a variable with no crosswalk row.  Both files are copied to the current
folder by {cmd:ssc install applyvarlabels, all}.{p_end}


{marker results}{...}
{title:Stored results}

{pstd}{cmd:applyvarlabels} stores the following in {cmd:r()}:{p_end}
{synoptset 18 tabbed}{...}
{p2col 5 18 22 2: Scalars}{p_end}
{synopt :{cmd:r(N_variables)}}variables in memory{p_end}
{synopt :{cmd:r(N_applied)}}variables that received a label{p_end}
{synopt :{cmd:r(N_nomatch)}}crosswalk rows with no matching variable{p_end}
{synopt :{cmd:r(N_nolabel)}}variables in memory with no crosswalk row{p_end}
{synopt :{cmd:r(N_normalized)}}labels altered for Stata (straight quotes, backticks, line breaks, tabs){p_end}
{synopt :{cmd:r(N_long)}}labels over 80 characters (truncated by Stata){p_end}

{p2col 5 18 22 2: Macros}{p_end}
{synopt :{cmd:r(applied)}}variables that received a label{p_end}
{synopt :{cmd:r(nomatch)}}crosswalk names not found in memory{p_end}
{synopt :{cmd:r(nolabel)}}variables in memory with no crosswalk row{p_end}
{synopt :{cmd:r(dups)}}variables named more than once in the crosswalk (last label wins){p_end}
{synopt :{cmd:r(blanks)}}variables whose crosswalk label cell was empty (skipped){p_end}
{synopt :{cmd:r(normalized)}}variables whose label was altered for Stata (curly quotes, apostrophes, spaces for line breaks and tabs){p_end}
{synopt :{cmd:r(dofile)}}path of the generated relabel do-file{p_end}
{synopt :{cmd:r(smcl)}}path of the inventory {cmd:.smcl} file{p_end}
{p2colreset}{...}

{pstd}Under {cmd:norun}, {cmd:r(N_applied)} counts the variables that would be
labeled.  The do-file is written for you to run, and the labels are not yet on
the data.{p_end}


{marker remarks}{...}
{title:Remarks}

{pstd}
The labels are applied from a do-file so that you can inspect the commands, keep
them under version control, and rerun them.  The crosswalk can be broader than
the data (extra rows, a variable dropped upstream).  The labels are applied to
the variables that are present, and the other rows are reported and are not
written to the do-file.  Each line begins with {cmd:capture} so that you can also
rerun the do-file on other data in which some of its variables are missing.{p_end}

{pstd}
Matching is exact by default.  A crosswalk name must equal a variable name, and
Stata is case-sensitive.  Variable-name abbreviation is turned off while
matching and inside the generated do-file, so a crosswalk row {cmd:inc} is never
matched to a variable named {cmd:income}.  Use {cmd:nocase} for case-insensitive
matching.  Leading and trailing spaces in the crosswalk cells are
trimmed.{p_end}

{pstd}
Stata truncates a variable label longer than 80 characters.
{cmd:applyvarlabels} applies such labels truncated, prints a caution, and counts
them in {cmd:r(N_long)}.{p_end}

{pstd}
Apostrophes, ampersands, and dollar signs in labels are preserved.  A
{cmd:{c 36}}name in a label is escaped in the generated do-file so that it is not
macro-expanded when that file runs.{p_end}

{pstd}
Some characters are replaced before the label is written, and the affected
variables are listed in {cmd:r(normalized)} with a note.  A straight double quote
({cmd:{c 34}}) becomes a typographic (curly) quote.  A backtick
({cmd:{c 96}}), which would open a macro reference when the relabel do-file
runs, becomes an apostrophe.  A line break inside a cell (Excel Alt+Enter), which
would split the written line, becomes a space, as does a tab.{p_end}

{pstd}
A
{cmd:.csv} crosswalk is read with {cmd:bindquote(strict)}, so a quoted label
that spans lines stays in one cell.  A delimited file whose contents are valid
UTF-8 is read as UTF-8; any other file is read with the default encoding of
{helpb import delimited}.{p_end}

{pstd}
If the relabel do-file stops part way, {cmd:applyvarlabels} prints a warning and
rechecks the labels on the data.  {cmd:r(N_applied)} and {cmd:r(applied)} then
include only the variables whose label now matches the crosswalk, and the rest
are listed as not applied.  Your {cmd:varabbrev} setting is restored on every
exit.{p_end}

{pstd}
Only variable labels change, and only for matched variables.  The data keep
their sort order, their observations, and their variable order.  A variable that
already had a label and appears in the crosswalk is relabeled.  A variable that
is not in the crosswalk is left as it was and is listed in
{cmd:r(nolabel)}.{p_end}


{marker author}{...}
{title:Author}

{pstd}Eric A. Booth{break}
Sr Researcher, Texas 2036{break}
eric.a.booth@gmail.com{p_end}

{pstd}MIT License.  Report issues at the {browse "https://github.com/ericabooth/applyvarlabels-stata-public":GitHub repository}.{p_end}


{title:Also see}

{psee}Help: {helpb label}, {helpb label_language:label language}, {helpb import excel}, {helpb frames}{p_end}
{psee}Related: {helpb labelbook}, {helpb ds}, {helpb describe}{p_end}
