*! version 1.0.6  20261227  Eric A. Booth, Sr Researcher, Texas 2036
*! applyvarlabels: label the variables in memory from a two-column
*!                 (Variable, Label) crosswalk held in Excel or a CSV
* 1.0.6  27dec2026  when two crosswalk columns differ only in case, the one spelled
*                   as in variable() or label() is read; a label may begin with
*                   an apostrophe and hold a closing parenthesis; dofile() and
*                   smcl() may not name the crosswalk file
* 1.0.5  27dec2026  a tab inside a label becomes a space and is reported in
*                   r(normalized); a label may begin with an apostrophe and hold
*                   // or /*; nocase also covers accented letters
* 1.0.4  27dec2026  a .csv crosswalk saved as UTF-8 keeps its accented letters; a
*                   label may have a backslash before a dollar sign; r(nolabel)
*                   lists only the variables that have no crosswalk row
* 1.0.3  25dec2026  a label may have a double quote beside an apostrophe
* 1.0.2  24dec2026  a backtick may be the last character of a label
* 1.0.1  09nov2026  a line break inside a label becomes a space and is reported in
*                   r(normalized); quoted labels in a .csv crosswalk may span
*                   lines; varabbrev is restored on every exit
* 1.0.0  18jul2026  first public release
*
*  The problem (Statalist 1768839): you are handed a dataset of 100+ variables,
*  none of them labeled, alongside a spreadsheet that lists each variable name
*  beside the label it should carry.  The tempting loop -- levelsof the labels,
*  tokenize the variables, march down both -- fails, because levelsof returns
*  the distinct labels sorted ALPHABETICALLY, so pairing them positionally with
*  the variables lines them up in the wrong order.
*
*  applyvarlabels reads the crosswalk in ROW ORDER and matches every label to
*  its variable BY NAME, never by position.  It WRITES a capture-guarded relabel
*  do-file (a variable named in the crosswalk but absent from your data is simply
*  skipped, not an error), RUNS that do-file to apply the labels, and prints an
*  inventory of everything that did not line up: crosswalk rows with no such
*  variable, and variables in memory that the crosswalk never mentions.
*
*  The data in memory are never sorted, dropped, or reordered -- the crosswalk is
*  read in its own frame, so nothing changes but the variable labels themselves.
*  The generated do-file is a keepable, rerunnable artifact (see dofile()).

program define applyvarlabels, rclass
    version 16.0
    * the work runs in _applyvarlabels_main; this wrapper restores the user's
    * varabbrev setting on every exit, including an unexpected error
    local va0 = c(varabbrev)
    capture noisily _applyvarlabels_main `macval(0)'
    local rc = _rc
    set varabbrev `va0'
    if `rc' exit `rc'
    return add
end

program define _applyvarlabels_main, rclass
    version 16.0

    syntax using/ [, Variable(name) Label(name) SHEET(string)          ///
        DOfile(string) SMCL(string) REPLACE NOCASE NORUN ]
    mata: _avl_plain("dofile smcl")

    * ------------------------------------------------------------------ setup --
    if "`variable'" == "" local variable Variable
    if "`label'"    == "" local label    Label

    if c(k) == 0 {
        di as err "no variables in memory to label; use or import your data first"
        exit 2000
    }
    capture confirm file `"`using'"'
    if _rc {
        di as err `"crosswalk file not found: `using'"'
        exit 601
    }

    * exact name matching: turn off abbreviation so a crosswalk row "inc" never
    * silently lands on a variable named "income".  Restored on the way out.
    local va = c(varabbrev)
    set varabbrev off

    quietly ds
    local mainvars `r(varlist)'
    local nmain : word count `mainvars'

    * pick the importer from the file extension (Excel by default) --------------
    local low = lower(`"`using'"')
    if regexm(`"`low'"', "\.(csv|tsv|txt)$") local how delim
    else                                     local how excel
    local sheetopt ""
    if `"`sheet'"' != "" {
        if "`how'" == "excel" local sheetopt `"sheet(`"`sheet'"')"'
        else di as txt "note: sheet() ignored for a delimited crosswalk"
    }

    * where the relabel do-file will be written --------------------------------
    local tmpd `"`c(tmpdir)'"'
    if !inlist(substr(`"`tmpd'"', -1, 1), "/", "\") local tmpd `"`tmpd'/"'
    if `"`dofile'"' == "" {
        local dofile `"`tmpd'applyvarlabels_relabel.do"'
        local dodefault 1
    }
    else {
        if !regexm(lower(`"`dofile'"'), "\.do$") local dofile `"`dofile'.do"'
        capture confirm new file `"`dofile'"'
        if _rc & _rc != 602 {
            local rc = _rc
            set varabbrev `va'
            di as err `"cannot write the relabel do-file: `dofile'"'
            exit `rc'
        }
        if _rc & "`replace'" == "" {
            set varabbrev `va'
            di as err `"do-file `dofile' already exists; specify replace"'
            exit 602
        }
    }

    * where the inventory SMCL will be written (validated up front, like dofile) -
    if `"`smcl'"' == "" local smclout `"`tmpd'applyvarlabels_inventory.smcl"'
    else {
        local smclout `"`smcl'"'
        if !regexm(lower(`"`smclout'"'), "\.smcl$") local smclout `"`smclout'.smcl"'
        capture confirm new file `"`smclout'"'
        if _rc & _rc != 602 {
            local rc = _rc
            set varabbrev `va'
            di as err `"cannot write the inventory file: `smclout'"'
            exit `rc'
        }
        if _rc & "`replace'" == "" {
            set varabbrev `va'
            di as err `"smcl file `smclout' already exists; specify replace"'
            exit 602
        }
    }

    * neither file may be the crosswalk itself
    foreach f in dofile smclout {
        local same 0
        mata: st_local("same", strofreal(_avl_same(st_local("`f'"), st_local("using"))))
        if `same' {
            set varabbrev `va'
            di as err `"``f'' is the crosswalk file; choose another name"'
            exit 198
        }
    }

    * ------------------------------------------------ read the crosswalk frame --
    * a delimited file whose bytes are valid UTF-8 is read as UTF-8; otherwise
    * -import delimited- uses its own default
    local enc ""
    if "`how'" == "delim" mata: _avl_utf8(st_local("using"))
    tempname cw
    frame create `cw'
    frame `cw' {
        * quiet import; on failure the import is repeated noisily so its
        * own error message is shown
        if "`how'" == "excel" ///
            capture import excel using `"`using'"', `sheetopt' firstrow allstring clear
        else ///
            capture import delimited using `"`using'"', varnames(1) stringcols(_all) ///
                bindquote(strict) maxquotedrows(unlimited) `enc' clear
        if _rc {
            local importrc = _rc
            if "`how'" == "excel" ///
                capture noisily import excel using `"`using'"', `sheetopt' firstrow allstring clear
            else ///
                capture noisily import delimited using `"`using'"', varnames(1) stringcols(_all) ///
                    bindquote(strict) maxquotedrows(unlimited) `enc' clear
        }
        else {
            quietly ds
            local cols `r(varlist)'
            local vcol ""
            local lcol ""
            * a column spelled exactly as named comes first
            foreach c of local cols {
                if ustrlower("`c'") == ustrlower("`variable'") & "`vcol'" != "`variable'" local vcol `c'
                if ustrlower("`c'") == ustrlower("`label'")    & "`lcol'" != "`label'"    local lcol `c'
            }
            local ncross = _N
        }
    }
    if "`importrc'" != "" {
        capture frame drop `cw'
        set varabbrev `va'
        di as err `"could not read the crosswalk (import returned r(`importrc'))"'
        exit `importrc'
    }
    if "`vcol'" == "" | "`lcol'" == "" {
        capture frame drop `cw'
        set varabbrev `va'
        if "`vcol'" == "" di as err `"variable-name column "`variable'" not found in crosswalk (columns: `cols')"'
        if "`lcol'" == "" di as err `"label column "`label'" not found in crosswalk (columns: `cols')"'
        di as err "use variable() and label() to name the crosswalk columns"
        exit 111
    }

    * ---------------------------------------- write the capture-guarded do-file --
    local bq = char(96)     // `  -- placeholders so the generated file carries a
    local fq = char(39)     // '  -- LITERAL `avl_va', not this program's macro
    tempname fh
    capture file open `fh' using `"`dofile'"', write text replace
    if _rc {
        local rc = _rc
        capture frame drop `cw'
        set varabbrev `va'
        di as err `"cannot write the relabel do-file: `dofile'"'
        exit `rc'
    }
    file write `fh' `"*! relabel do-file written by -applyvarlabels- on `c(current_date)' `c(current_time)'"' _n
    file write `fh' `"*! crosswalk: `using'"' _n
    file write `fh' `"*! Each line is capture-guarded: a variable absent from the data is skipped,"' _n
    file write `fh' `"*! so this file is safe to rerun on any dataset that shares these names."' _n
    file write `fh' "" _n
    file write `fh' "local avl_va = c(varabbrev)" _n
    file write `fh' "set varabbrev off" _n

    local matched  ""       // real variable names that received a label
    local missing  ""       // crosswalk rows with no such variable in memory
    local dups     ""       // variables named more than once in the crosswalk
    local blanks   ""       // crosswalk rows whose label cell was empty
    local normalized ""     // labels altered for Stata (curly quotes, apostrophes)
    local nlong    = 0      // labels over Stata's 80-character limit
    local seen     ""
    local napplied = 0
    local nmisses  = 0      // crosswalk ROWS with no matching variable

    frame `cw' {
        forvalues i = 1/`ncross' {
            * the cells are cleaned in Mata, so that no text of the user's is
            * read as part of a Stata expression.  In a name, ? replaces what a
            * variable name cannot contain (reported as a nomatch, not parsed)
            mata: _avl_cells(`i', "`vcol'", "`lcol'")
            if `"`macval(vname)'"' == "" continue    // blank / spacer row

            * resolve the crosswalk name to a real variable in memory ----------
            local realname ""
            local hit : list posof "`vname'" in mainvars
            if `hit' local realname `vname'
            else if "`nocase'" != "" {
                mata: st_local("vlow", ustrlower(st_local("vname")))
                foreach m of local mainvars {
                    if ustrlower("`m'") == "`vlow'" local realname `m'
                }
            }
            if "`realname'" == "" {
                local missing `missing' `vname'
                local ++nmisses
                continue
            }
            * Some characters are replaced (the label still reads; the
            * affected variables are reported):
            *   - a straight double quote " -- Stata can store one, but later
            *     code that quotes the label then needs compound quotes; it
            *     becomes a curly quote;
            *   - a backtick ` -- no do-file escape exists for it, and it would
            *     open a macro reference when the relabel do-file runs; it
            *     becomes an apostrophe;
            *   - a line break (Excel Alt+Enter) -- it would end the written
            *     line, so the relabel do-file would abort; it becomes a space.
            *   - a tab -- -do- would expand it to several spaces; it becomes
            *     one space.
            * (_avl_cells() did this when the cell was read.)
            if `"`macval(vlab)'"' == "" {
                local blanks `blanks' `realname'
                continue
            }
            if `swapped' local normalized `normalized' `realname'
            local wasseen : list posof "`realname'" in seen
            if `wasseen' local dups `dups' `realname'
            local seen `seen' `realname'
            local nlong = `nlong' + (`lablen' > 80)

            * A dollar sign IS preserved: escape $ -> \$ in the WRITTEN line so it
            * is not macro-expanded when the relabel do-file is run; the label
            * applied to the data keeps a real $.  A backslash just before the
            * dollar sign is written as an inline char(92), so that it does not
            * use up the escape.
            local vlabw `"`macval(vlab)'"'
            mata: st_local("vlabw", _avl_escape(st_local("vlabw")))

            * capture label variable <name> `"<label>"'  (compound quotes keep
            * apostrophes and ampersands intact) ------------------------------
            local line `"capture label variable `realname' `"`macval(vlabw)'"'"'
            file write `fh' `"`macval(line)'"' _n
            local matched `matched' `realname'
            local ++napplied
            local want`napplied' `"`macval(vlab)'"'
        }
    }

    file write `fh' "set varabbrev `bq'avl_va`fq'" _n
    file close `fh'
    capture frame drop `cw'

    * ------------------------------------------------------- apply the labels --
    local dorc = 0
    if "`norun'" == "" {
        capture noisily quietly do `"`dofile'"'
        local dorc = _rc
    }
    set varabbrev `va'      // always restored, even if the do-file aborted
    if `dorc' di as err "warning: the relabel do-file did not run cleanly (r(`dorc')); some labels may be unapplied"

    * after a failed run, count as applied only the variables whose label in the
    * data now matches the crosswalk (the last row wins for a duplicate; a long
    * label counts when Stata's truncated label is its leading part)
    if `dorc' {
        local ok ""
        local done ""
        forvalues j = `napplied'(-1)1 {
            local m : word `j' of `matched'
            local isdone : list m in done
            if `isdone' continue
            local done `done' `m'
            local cur : variable label `m'
            mata: st_local("same", strofreal(st_local("cur") == usubstr(st_local("want`j'"), 1, 80)))
            if `same' local ok `m' `ok'
        }
        local matched0 `matched'
        local matched `ok'
        local unreached : list uniq matched0
        local unreached : list unreached - ok
        di as err "  labels verified on the data after the failed run: `: word count `matched''"
        if "`unreached'" != "" di as err "  crosswalk labels not applied: `unreached'"
    }

    * what did not line up ------------------------------------------------------
    local applied  : list uniq matched
    if "`matched0'" != "" local unlabeled : list mainvars - matched0
    else                  local unlabeled : list mainvars - matched
    local unlabeled : list unlabeled - blanks
    local dupsu    : list uniq dups
    local normalizedu : list uniq normalized
    local nmiss  = `nmisses'                // row count (robust to spaced names)
    local nunlab : word count `unlabeled'
    local nappliedv : word count `applied'
    local nnorm     : word count `normalizedu'

    * ------------------------------------------------------- SMCL inventory ----
    local haveinv 0
    capture {
        tempname sf
        file open `sf' using `"`smclout'"', write text replace
        file write `sf' "{smcl}" _n
        file write `sf' "{txt}{bf:applyvarlabels inventory}  {c -}  `c(current_date)' `c(current_time)'" _n
        file write `sf' "{hline 72}" _n
        file write `sf' `"{txt}crosswalk : `using'"' _n
        if "`norun'" == "" file write `sf' "{txt}applied   : `nappliedv' label(s) to `nappliedv' of `nmain' variables in memory" _n
        else               file write `sf' "{txt}applied   : none (norun) -- `nappliedv' variable(s) would be labeled; do-file written, not run" _n
        file write `sf' "{hline 72}" _n
        file write `sf' "{txt}{bf:Crosswalk rows with no matching variable} (`nmiss')" _n
        if `nmiss'  file write `sf' `"{res}  `missing'"' _n
        else        file write `sf' "{txt}  (none -- every crosswalk variable was found)" _n
        file write `sf' "{txt}{bf:Variables in memory with no crosswalk row} (`nunlab')" _n
        if `nunlab' file write `sf' `"{res}  `unlabeled'"' _n
        else        file write `sf' "{txt}  (none -- every variable has a crosswalk row)" _n
        if "`dupsu'" != "" file write `sf' `"{txt}{bf:Variables labeled more than once} (last wins): {res}`dupsu'"' _n
        if "`blanks'" != "" file write `sf' `"{txt}{bf:Crosswalk rows with an empty label} (skipped): {res}`blanks'"' _n
        if "`normalizedu'" != "" file write `sf' `"{txt}{bf:Labels normalized for Stata} (straight quotes {c 45}> curly, backticks {c 45}> apostrophes): {res}`normalizedu'"' _n
        if `nlong'          file write `sf' "{txt}{bf:Labels over 80 characters} (Stata truncates): {res}`nlong'" _n
        file write `sf' "{hline 72}" _n
        file close `sf'
        local haveinv 1
    }

    * ------------------------------------------------------- console report ----
    di as txt _n "{hline 72}"
    di as txt "{bf:applyvarlabels}  {c -}  " as res `"`using'"'
    di as txt "{hline 72}"
    if "`norun'" == "" di as txt "labels applied: " as res "`nappliedv'" as txt " of " as res "`nmain'" as txt " variables in memory"
    else               di as txt "norun: " as res "`nappliedv'" as txt " variable(s) would be labeled; do-file written, none applied"

    di as txt _n "crosswalk rows with {bf:no matching variable} " as res "(`nmiss')" as txt ":"
    if `nmiss' di as res "  `missing'"
    else       di as txt "  (none -- every crosswalk variable was found in memory)"

    di as txt _n "variables in memory with {bf:no crosswalk row} " as res "(`nunlab')" as txt ":"
    if `nunlab' di as res "  `unlabeled'"
    else        di as txt "  (none -- every variable has a crosswalk row)"

    if "`dupsu'" != ""  di as txt _n "note: labeled more than once (last label wins): " as res "`dupsu'"
    if "`blanks'" != "" di as txt "note: crosswalk rows with an empty label were skipped: " as res "`blanks'"
    if "`normalizedu'" != "" di as txt "note: labels normalized for Stata (straight quotes {c 45}> curly, backticks {c 45}> apostrophes): " as res "`normalizedu'"
    if `nlong'          di as txt "caution: " as res "`nlong'" as txt " label(s) exceed 80 characters and were truncated by Stata"

    di as txt _n "the relabel do-file:"
    di as smcl `"  {view "`dofile'":>> click to VIEW the capture-guarded relabel do-file}"'
    if !`haveinv' di as err `"  the inventory could not be written to `smclout'"'
    if `haveinv' di as smcl `"  {view "`smclout'":>> click to VIEW this inventory}"'
    di as txt "{hline 72}"

    * ------------------------------------------------------------ returns ------
    return local nolabel `"`unlabeled'"'
    return local nomatch `"`missing'"'
    return local applied `"`applied'"'
    return local dups    `"`dupsu'"'
    return local blanks  `"`blanks'"'
    return local normalized `"`normalizedu'"'
    if `haveinv' return local smcl `"`smclout'"'
    return local dofile  `"`dofile'"'
    return scalar N_normalized = `nnorm'
    return scalar N_long     = `nlong'
    return scalar N_nolabel  = `nunlab'
    return scalar N_nomatch  = `nmiss'
    return scalar N_applied  = `nappliedv'
    return scalar N_variables = `nmain'
end

mata:
// set local enc to encoding("utf-8") when every byte sequence in the file is
// valid UTF-8
void _avl_utf8(string scalar fn)
{
    real scalar   fh
    string scalar s, chunk

    fh = _fopen(fn, "r")
    if (fh < 0) return
    s = ""
    while ((chunk = fread(fh, 1000000)) != J(0, 0, "")) s = s + chunk
    fclose(fh)
    if (ustrinvalidcnt(s) == 0) st_local("enc", `"encoding("utf-8")"')
}

// 1 when two names refer to one file: linked folders are followed, and letter
// case and the two ways to store an accented letter do not count
real scalar _avl_same(string scalar out, string scalar in)
{
    string scalar a, b

    a = _avl_full(out)
    b = _avl_full(in)
    if (ustrlower(ustrnormalize(a, "nfc")) == ustrlower(ustrnormalize(b, "nfc"))) return(1)
    return(st_local("replace") != "" ? _avl_linked(a, b) : 0)
}

// the full name of a file: linked folders in its path are followed
string scalar _avl_full(string scalar f)
{
    string scalar p, d, b, w

    p = f
    if (p == "~" | substr(p, 1, 2) == "~/") {
        d = st_macroexpand(char(96) + ": environment HOME" + char(39))
        if (d != "") p = d + substr(p, 2, .)
    }
    w = pwd()
    pathsplit(pathresolve(w, p), d = "", b = "")
    // the last / matters: without it, _chdir() leaves out a .. at the end
    if (d != "") {
        if (_chdir(d + "/") == 0) d = pwd()
        (void) _chdir(w)
    }
    return(pathjoin(d, b))
}

// 1 when out is a link to the file in, or in is a link to out.  Two names with
// the same bytes are told apart by writing out again as a separate file, so
// that a later write to out cannot change in.
real scalar _avl_linked(string scalar out, string scalar in)
{
    real scalar   fh, gone
    string scalar s

    if (!fileexists(out) | !fileexists(in)) return(0)
    s = _avl_bytes(out, .)
    if (s == "") return(0)
    if (s != _avl_bytes(in, strlen(s))) return(0)
    if (_unlink(out)) return(0)
    gone = !fileexists(in)
    fh = fopen(out, "w")
    fwrite(fh, s)
    fclose(fh)
    return(gone)
}

// all bytes of a file; "" if its size is not want, or is over 1 GB
string scalar _avl_bytes(string scalar f, real scalar want)
{
    real scalar   fh, n
    string scalar s

    fh = _fopen(f, "r")
    if (fh < 0) return("")
    fseek(fh, 0, 1)
    n = ftell(fh)
    fseek(fh, 0, -1)
    s = (n > 0 & n <= 1e9 & (want >= . | n == want) ? fread(fh, n) : "")
    fclose(fh)
    return(s)
}

// stop when the value of an option contains a character that Stata would expand
void _avl_plain(string scalar opts)
{
    string rowvector o
    string scalar    s
    real scalar      i

    o = tokens(opts)
    for (i = 1; i <= cols(o); i++) {
        s = st_local(o[i])
        if (strpos(s, char(96)) | regexm(s, "[" + char(36) + "]([A-Za-z_]|" + char(123) + ")")) {
            errprintf("%s() may not contain a backtick or a dollar sign followed by a letter\n", o[i])
            exit(198)
        }
    }
}

// read crosswalk row i: locals vname and vlab (cleaned), lablen (characters in
// vlab), and swapped (1 if a character of the label was replaced)
void _avl_cells(real scalar i, string scalar vcol, string scalar lcol)
{
    string scalar v, t, raw
    real scalar   j, ch, lines

    v = strtrim(st_sdata(i, vcol))
    for (j=1; j<=5; j++) {
        ch = (96, 34, 36, 10, 13)[j]
        v  = subinstr(v, char(ch), "?")
    }
    raw   = st_sdata(i, lcol)
    lines = strpos(raw, char(10)) | strpos(raw, char(13))
    t     = strtrim(subinstr(subinstr(raw, char(96), char(39)), char(34), uchar(8221)))
    t     = strtrim(subinstr(t, char(9), " "))
    if (lines) {
        t = subinstr(subinstr(t, char(13) + char(10), " "), char(13), " ")
        t = strtrim(stritrim(subinstr(t, char(10), " ")))
    }
    // a cell with only blanks of any kind counts as empty
    if (ustrtrim(t) == "") t = ""
    st_local("vname",   v)
    st_local("vlab",    t)
    st_local("lablen",  strofreal(ustrlen(t)))
    st_local("swapped", strofreal(lines | strpos(raw, char(96)) | strpos(raw, char(34)) | strpos(raw, char(9))))
}

// $ -> \$ for a line that -do- will read; backslashes just before a $
// become `=char(92)'.  An apostrophe at the start becomes `=char(39)', because
// next to the opening quote it would end the quoted text, and a // or /* after
// it would then start a comment
string scalar _avl_escape(string scalar s)
{
    string scalar out, c, bs
    real scalar   i, n

    bs  = char(92)
    out = ""
    n   = 0
    for (i=1; i<=strlen(s); i++) {
        c = substr(s, i, 1)
        if (c == char(36)) out = substr(out, 1, strlen(out) - n) + n*(char(96) + "=char(92)" + char(39)) + bs
        n = (c == bs ? n + 1 : 0)
        out = out + c
    }
    if (substr(out, 1, 1) == char(39)) out = char(96) + "=char(39)" + char(39) + substr(out, 2, .)
    return(out)
}
end
