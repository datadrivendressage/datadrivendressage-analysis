/******************************************************************************
  DATA DRIVEN DRESSAGE: BREAKING DOWN USEF'S MER NUMBERS (REPLICATION FILE)
  One do-file for the whole series on the proposed Minimum Eligibility
  Requirement (MER):
    Part 0  Build the data (once, from the raw files)
    Part 1  Why are my numbers different from USEF's?      sections 1A-1E
    Part 2  Experience expires: the eight-year lookback    sections 2A-2C
    Part 3  Who had the MER before they moved up?          sections 3A-3C
    Part 4  What score do you need before you move up?     sections 4A-4D
    Part 5  Is the first test the roughest?                sections 5A-5D
    Part 6  The MER, your median and other signs           sections 6A-6F
  The freestyle posts have their own do-file.

  ABOUT THIS CODE
      All analyses are independent and not affiliated with or endorsed by USDF
      or USEF. Results are reported only in aggregate. The do-file is shared so
      readers can see exactly how each number was calculated. File paths are
      placeholders, and the raw data files are not included. The data are still
      being collected and cleaned, so numbers may change slightly over time.

  HOW TO RUN
      Set global root (and outroot, if different) below and run the file.
      It runs on its own from the raw files. Stata 16 or newer.
      The numbers are printed under a line that starts with "RESULT".
      "Expect" lines are the numbers this code gives on the raw files.

  FOLDERS
      In raw:
        shows/   source1_YYYY.csv (2013-2025)
                 source1_2026.csv
                 source2_2019_2026.csv
                 source3_2016.csv, ... through ... source3_2026.csv
                 (a 2015 file may be there too; it is skipped, see $FIRSTYR)
        medalists/   medalist score files (*.csv)
        judges/  judges.xlsx
        sample/  sample_riders.csv, sample_scores.csv (private)
        score sheets/          (Part 6 only)
                 sheets_2019.csv ... _2022.csv
                 sheets_2023.csv ... sheets_2026.csv
      In outroot:
        output/usefmer/   this do-file's own folder: data/ figures/ logs/
                          (data/ holds rider-level files: keep those private)

  DEFINITIONS
    Levels    2 Second, 3 Third, 4 Fourth, 5 PSG, 6 I-1, 7 I-2, 8 Grand Prix
              (1 = Training or First). Freestyles never count.
    Test      "Test of choice" classes: the test actually ridden, if listed.
              Before Dec 1, 2014, Second Level Tests 3 and 4 were today's 2 and 3.
    The MER for level L   scores of 63%+ on Test 2 or 3 (the regular FEI test at
              PSG and up), all at ONE level, L-1 or higher: two scores if at least
              one is from a class with 2+ judges, or three from three different
              judges. Judges are told apart by last name.
    Window    the last eight competition years: Dec 1, 2018 to Nov 30, 2026
    Groups    judges and medalists (medals since Dec 2018): complete records
              random sample: riders who moved up in 2024-26, looked up one by one
              show data: everyone in the show results (some shows are missing)
******************************************************************************/

clear all
set more off
version 16

* >>> CHANGE THIS LINE to your own folder <<<
global root    "."
global raw     "$root/raw"
global ss      "$raw/score sheets"
global outroot "."                             // <-- where outputs and logs go
global post    "usefmer"
global outdir  "$outroot/output/$post"
global data    "$outdir/data"
global figs    "$outdir/figures"
global logs    "$outdir/logs"
foreach d in "$outroot" "$outroot/output" "$outdir" "$data" "$figs" "$logs" {
    capture mkdir "`d'"
}
global CHARTS  1                               // 0 = numbers only, no charts
global FIRSTYR 2016                            // first year used from the yearly results files
global REPS    500                             // resamples for the 95% ranges in Part 6
set seed 20261228

capture log close
log using "$logs/usef_mer_series.log", replace text

* stop now, not halfway through, if a raw file is missing
foreach f in "sample/sample_riders.csv" "sample/sample_scores.csv" ///
    "score sheets/sheets_2019.csv" "score sheets/sheets_2020.csv" ///
    "score sheets/sheets_2021.csv" "score sheets/sheets_2022.csv" ///
    "score sheets/sheets_2023.csv" "score sheets/sheets_2024.csv" ///
    "score sheets/sheets_2025.csv" "score sheets/sheets_2026.csv" {
    capture confirm file "$raw/`f'"
    if _rc {
        display as error "raw/`f' not found."
        exit 601
    }
}

global W0  = mdy(12, 1, 2018)                  // window: first and last day
global W1  = mdy(11, 30, 2026)
global D26 = mdy(12, 1, 2025)                  // start of the 2026 competition year
global J0  = mdy(7, 1, 2018)                   // the same window, stopped in June 2026
global J1  = mdy(6, 30, 2026)
global M0  = mdy(1, 1, 2024)                   // recent move-ups start here
* What USEF's FAQ says (Third, Fourth, PSG)
global U3 = 72.06
global U4 = 76.13
global U5 = 71.31

/******************************************************************************
  PROGRAMS
******************************************************************************/
* normname: lower case, single spaces
capture program drop normname
program define normname
    args newvar oldvar
    quietly gen `newvar' = ustrlower(ustrtrim(ustrregexra(`oldvar', "\s+", " ")))
end

* lastnames: from several judge columns to one text like ",smith,jones,"
* Names come in many forms: "Jane Smith", "Smith (S)", "Smith 's'", "Smith, R, KY", "Smith USEF-S".
* Everything after a comma, bracket or slash goes, then rating letters, states and countries at the end.
capture program drop lastnames
program define lastnames
    gettoken newvar 0 : 0
    local tail "usef|fei|dshb|usdf|usa|can|gbr|ger|ned|swe|den|fra|bel|por|esp|aus|aut|sui|ita|mex|nzl|[a-z]"
    local tail "`tail'|a[lkrz]|c[aot]|d[ec]|fl|ga|hi|i[adln]|k[sy]|la|m[adeinost]|n[cdehjmvy]|o[hkr]|pa|ri|s[cd]|t[nx]|ut|v[at]|w[aivy]"
    quietly gen `newvar' = ","
    foreach v of varlist `0' {
        tempvar t
        quietly {
            gen `t' = ustrregexra(ustrlower(`v'), "[,(/&].*$", "")
            replace `t' = ustrregexra(`t', "(?<=[a-z])'(?=[a-z])", "")            // O'Connor is one word
            replace `t' = ustrtrim(ustrregexra(`t', "[^a-z]+", " "))
            replace `t' = ustrregexra(`t', "( (`tail'))+$", "")
            replace `newvar' = `newvar' + word(`t', -1) + "," if `t' != ""
            drop `t'
        }
    }
end

* panelsolo: panel = 1 if two or more different judges; solo = the judge's name if only one
capture program drop panelsolo
program define panelsolo
    args jl
    quietly {
        gen solo = ""
        replace solo = ustrregexs(1) if ustrregexm(`jl', "^,([a-z]+),")
        tempvar rest
        gen `rest' = subinstr(subinstr(`jl', ",", ",,", .), "," + solo + ",", "", .)
        gen byte panel = ustrregexm(`rest', "[a-z]")
        replace solo = "" if panel
        drop `rest'
    }
end

* readtitle: level, test number and freestyle flag from a class or test title.
* Reads each different title once and merges the answer back.
capture program drop readtitle
program define readtitle
    args x s
    tempfile t
    quietly {
        preserve
        keep `x'
        duplicates drop
        local n 0
        gen byte words = 0
        gen double lv`s' = .
        foreach w in training first second third fourth {
            local ++n
            gen byte has`n' = ustrregexm(`x', "\b`w'\b")
            replace words = words + has`n'
        }
        replace lv`s' = 1 if words == 1 & (has1 | has2)
        replace lv`s' = 2 if words == 1 & has3
        replace lv`s' = 3 if words == 1 & has4
        replace lv`s' = 4 if words == 1 & has5
        gen byte fs`s' = ustrregexm(`x', "freestyle|musical|\bkur\b|pas de|quadrille")
        gen byte skip  = ustrregexm(`x', "equitation|materiale|in-hand|eventing|young horse")
        gen byte youth = ustrregexm(`x', "young|junior|\bjr\b.*team|children|pony|developing|brentina|para\b|para-|u ?25|16-25|equitation|year[- ]old|[4-7] ?yo")
        replace lv`s' = . if skip
        gen double tn`s' = .
        replace tn`s' = real(ustrregexs(1)) if words == 1 & ustrregexm(`x', "(?:test|\bt)\s*#?\s*([1-5])\b")
        replace tn`s' = real(ustrregexs(1)) if words == 1 & missing(tn`s') & ustrregexm(`x', "level\s*[,\-]?\s*([1-5])\b")
        replace tn`s' = real(ustrregexs(1)) if words == 1 & missing(tn`s') & ustrregexm(`x', "(?:second|third|fourth)\s*[,\-]?\s*([1-5])\b")
        * FEI levels
        gen byte ok  = words == 0 & !skip & !youth
        gen byte psg = ustrregexm(`x', "prix st|\bpsg\b")
        replace lv`s' = 5 if ok & psg & !ustrregexm(`x', "grand prix|intermed")
        replace ok = 0 if psg
        replace lv`s' = 7 if ok & ustrregexm(`x', "inter\w* (ii|2)\b")
        replace lv`s' = 6 if ok & missing(lv`s') & ustrregexm(`x', "inter\w* (i|1)\b")
        replace lv`s' = 8 if ok & missing(lv`s') & strpos(`x', "grand prix")
        keep `x' lv`s' tn`s' fs`s'
        save `t'
        restore
        merge m:1 `x' using `t', keep(match) nogen
    }
end

* firstlast: first + last word of a name ("Last, First" is turned around, Jr/Dr etc. dropped)
capture program drop firstlast
program define firstlast
    args newvar oldvar
    tempvar a b c n
    quietly {
        gen `a' = ustrlower(`oldvar')
        gen `n' = length(`a') - length(subinstr(`a', ",", "", .))
        gen `b' = substr(`a', strpos(`a', ",") + 1, .) if `n' == 1            // after the comma
        gen `c' = substr(`a', 1, strpos(`a', ",") - 1) if `n' == 1            // before the comma
        replace `a' = `b' + " " + `c' if `n' == 1
        replace `a' = `c' if `n' == 1 & ustrregexm(`b', "^\s*(jr|sr|ii|iii)\.?\s*$")
        replace `a' = " " + ustrtrim(ustrregexra(`a', "[^a-z' \-]+", " ")) + " "
        replace `a' = ustrtrim(ustrregexra(`a', " +(jr|sr|ii|iii|dr|mr|mrs|ms)(?= )", " "))
        gen `newvar' = cond(wordcount(`a') >= 2, word(`a', 1) + " " + word(`a', -1), "")
        drop `a' `b' `c' `n'
    }
end

* tally: from qualifying scores in memory (one row per score, with panel and solo)
* to one row per group: pan = panel scores, one = different single judges,
* k = scores, mer = 1 if they meet the MER's judge rule
capture program drop tally
program define tally
    quietly {
        bysort `0' panel solo: gen byte newj = _n == 1 & !panel & solo != ""
        gen byte k = 1
        collapse (sum) pan = panel one = newj k, by(`0')
        gen byte mer = (pan >= 1 & pan + one >= 2) | pan + one >= 3
    }
end

* eightback: the same day eight years earlier
capture program drop eightback
program define eightback
    args newvar day
    quietly {
        gen double `newvar' = mdy(month(`day'), day(`day'), year(`day') - 8)
        replace `newvar' = mdy(2, 28, year(`day') - 8) if missing(`newvar') & !missing(`day')
    }
end

* showres: print one line of percentages for Third, Fourth, PSG (and more)
capture program drop showres
program define showres
    gettoken lab 0 : 0
    local line ""
    foreach x in `0' {
        local line "`line'  `=strtrim(string(`x', "%6.1f"))'"
    }
    display as text "RESULT  `lab': " as result "`line'"
end

/******************************************************************************
  PART 0   BUILD THE DATA
******************************************************************************/

/*----------------------------------------------------------------------------
  0A  Show results: one row per scored test
----------------------------------------------------------------------------*/
tempfile s1 s2 s3
* ---- first source
local files ""
forvalues y = 2013/2026 {
    local files `"`files' "source1_`y'.csv""'
}
local first 1
foreach f of local files {
    quietly import delimited using `"$raw/shows/`f'"', clear varnames(1) case(lower) ///
        stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
    forvalues i = 1/7 {
        capture confirm variable judge`i'_name
        if _rc quietly gen judge`i'_name = ""
        rename judge`i'_name j`i'
    }
    capture confirm variable class_day
    if _rc quietly gen class_day = show_start
    keep show_id show_start class_day location class_name rider horse total_pct j1 j2 j3 j4 j5 j6 j7
    if !`first' quietly append using `s1'
    quietly save `s1', replace
    local first 0
}
quietly {
    gen src   = "b"
    gen show  = "b" + show_id + "_" + show_start
    gen state = substr(location, -2, 2)
    gen double d0 = date(substr(show_start, 1, 10), "YMD")
    gen double d1 = date(substr(class_day, 1, 10), "YMD")
    gen double pct = real(subinstr(total_pct, "%", "", .))
    gen test = ""
    keep src show state d0 d1 class_name test rider horse pct j1 j2 j3 j4 j5 j6 j7
    save `s1', replace
}
* ---- second source
quietly import delimited using "$raw/shows/source2_2019_2026.csv", clear ///
    varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
quietly {
    gen src   = "c"
    gen show  = "c" + show_id + "_" + year
    gen state = show_state
    gen double d0 = date(substr(class_date, 1, 10), "MDY")
    gen double d1 = d0
    gen double pct = real(total)
    rename (judge_b judge_c judge_e judge_h judge_m) (j1 j2 j3 j4 j5)
    gen j6 = ""
    gen j7 = ""
    gen test = ""
    keep src show state d0 d1 class_name test rider horse pct j1 j2 j3 j4 j5 j6 j7
    save `s2', replace
}
* ---- third source, one file per year (only the years from $FIRSTYR on)
local first 1
forvalues y = $FIRSTYR/2026 {
    quietly import delimited using "$raw/shows/source3_`y'.csv", clear ///
        varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
    keep show_id state show_start date total class_name test rider horse judge_e judge_h judge_c judge_m judge_b
    if !`first' quietly append using `s3'
    quietly save `s3', replace
    local first 0
}
quietly {
    gen src   = "a"
    gen show  = "a" + show_id
    gen double d0 = date(substr(show_start, 1, 10), "YMD")
    gen double d1 = date(substr(date, 1, 10), "YMD")
    gen double pct = real(total)
    rename (judge_e judge_h judge_c judge_m judge_b) (j1 j2 j3 j4 j5)
    gen j6 = ""
    gen j7 = ""
    keep src show state d0 d1 class_name test rider horse pct j1 j2 j3 j4 j5 j6 j7
    append using `s1'
    append using `s2'
}
* ---- together
quietly {
    normname rk rider
    normname hk horse
    normname cx class_name
    normname tx test
    gen double dt = cond(d1 >= mdy(1, 1, 2012) & !missing(d1), d1, d0)    // a few class days are blank or say 1900
    format dt %td
    keep if inrange(dt, mdy(1, 1, 2012), $W1) & rk != "" & inrange(pct, 30, 90)
    lastnames jl j1 j2 j3 j4 j5 j6 j7
    panelsolo jl
    drop j1 j2 j3 j4 j5 j6 j7 jl rider horse class_name test d0 d1
    readtitle cx 1
    readtitle tx 2
    gen byte fs = fs1 | fs2
    gen double lvn = cond(!missing(lv2), lv2, lv1)
    gen double tn  = cond(!missing(lv2), tn2, tn1)
    replace tn = cond(tn == 2, 9, cond(tn == 3, 2, cond(tn == 4, 3, tn))) if lvn == 2 & dt < mdy(12, 1, 2014)
    gen byte mertest = !fs & ((inrange(lvn, 2, 4) & inlist(tn, 2, 3)) | inrange(lvn, 5, 8))
    drop lv1 lv2 tn1 tn2 fs1 fs2 tx
    * the same ride listed twice: keep one, with the panel if there is one
    gen byte notpanel = !panel
    bysort rk dt lvn tn pct hk fs (notpanel solo show cx): keep if _n == 1
    drop notpanel
    * several tests on one day: ordered by test number and horse, never by score
    sort rk dt lvn tn hk show cx, stable
    gen long seq = _n
    compress
    save "$data/shows.dta", replace
}
quietly count
display as text "RESULT  scored tests in the show data: " as result r(N)
* Expect: 828562

/*----------------------------------------------------------------------------
  0B  Complete records: judges, medalists, and the random sample
----------------------------------------------------------------------------*/
* tidyrecs: from rid datestr competition level test judges score (all text) to one row per test
capture program drop tidyrecs
program define tidyrecs
    quietly {
        gen double dt = date(word(datestr, 1), "MDY")
        format dt %td
        drop if missing(dt) | dt > $W1
        gen double pct = real(score)
        gen double lvn = .
        local k 2
        foreach L in "Second" "Third" "Fourth" "Prix St Georges" "Intermediate I" "Intermediate II" "Grand Prix" {
            replace lvn = `k' if level == "`L'"
            local ++k
        }
        replace lvn = 5 if level == "Prix St. Georges"
        replace test = strtrim(test)
        gen byte fs = strpos(lower(test), "freestyle") > 0
        gen byte mertest = !fs & cond(lvn >= 5, test == "Regular", inlist(test, "2", "3"))
        replace mertest = !fs & inlist(test, "3", "4") if lvn == 2 & dt < mdy(12, 1, 2014)
        replace mertest = 0 if missing(lvn)
        split judges, parse(",") generate(jn)
        lastnames jl jn*
        panelsolo jl
        gen show = string(dt) + "_" + competition              // a show = its first day and its name
        * the same ride listed twice (two files): keep the first copy
        bysort rid dt level test pct (seq): gen byte dup = _n > 1 & !missing(pct)
        drop if dup
        keep rid dt lvn pct mertest fs panel solo show competition
    }
end

* ---- medalists: every score, only for medals earned since Dec 1, 2018
local mfiles : dir "$raw/medalists" files "*.csv"
local mfiles : list sort mfiles
tempfile med names jud lic
local first 1
foreach f of local mfiles {
    quietly import delimited using `"$raw/medalists/`f'"', clear ///
        varnames(1) case(lower) stringcols(_all) encoding("utf-8") bindquote(strict) maxquotedrows(unlimited)
    quietly ds
    local v1 : word 1 of `r(varlist)'
    rename `v1' medalgroup                       // first column (may carry a byte-order mark)
    foreach a in goldawarddate silverawarddate bronzeawarddate {
        capture confirm variable `a'
        if _rc quietly gen `a' = ""
    }
    keep medalgroup rider riderid date competition level test judges score goldawarddate silverawarddate bronzeawarddate
    if !`first' quietly append using `med'
    quietly save `med', replace
    local first 0
}
quietly {
    gen double aw = date(cond(medalgroup == "Gold", goldawarddate, cond(medalgroup == "Silver", silverawarddate, bronzeawarddate)), "MDY")
    drop if aw < $W0                             // a few old gold medals come in with a later file
    drop aw goldawarddate silverawarddate bronzeawarddate
    rename (riderid date) (rid datestr)
    gen byte file = 0
    save `med', replace
}
* ---- judges' own rides
quietly import excel using "$raw/judges/judges.xlsx", sheet("MERs by Judge") ///
    cellrange(A4) clear allstring
quietly {
    keep A B
    rename (A B) (rider license)
    drop if rider == ""
    save `lic'
}
quietly import excel using "$raw/judges/judges.xlsx", sheet("Scores") ///
    cellrange(A2) clear allstring
quietly {
    keep A B C D E G H J
    rename (A B C D E G H J) (rider datestr competition level test judges score rid)
    drop if rid == ""
    gen byte file = 1
    save `jud'
    * who is in which group: one row per rider (names stay in temporary files)
    merge m:1 rider using `lic', keep(master match) nogen
    gen byte isjudge = 1
    gen byte sjudge = license == "S"
    append using `med'
    foreach g in Gold Silver Bronze {
        gen byte is`g' = medalgroup == "`g'"
    }
    replace isjudge = 0 if missing(isjudge)
    replace sjudge = 0 if missing(sjudge)
    * one name per rider: as the medalist files write it, if they are in there
    gen double pri = cond(file == 0, 1000000000, 0) + _n
    bysort rid (pri): gen nm = rider[_N]
    collapse (max) isjudge sjudge isGold isSilver isBronze, by(rid nm)
    firstlast k nm
    drop nm
    save `names'
    drop k
    save "$data/groups.dta", replace
    use `med', clear
    append using `jud'
    gen long line = _n
    sort file line
    gen long seq = _n
}
tidyrecs
quietly save "$data/records.dta", replace
use "$data/groups.dta", clear
display as text "RESULT  riders by group"
foreach v in isjudge sjudge isGold isSilver isBronze {
    quietly count if `v'
    display as text "   `v': " as result r(N)
}
* Expect: isjudge 196, sjudge 84, isGold 701, isSilver 1712, isBronze 2743

* ---- random sample: riders seen moving up in 2024-26, 70 drawn per level (Grand Prix: all),
*      their complete records looked up one by one
capture confirm file "$raw/sample/sample_scores.csv"
if _rc {
    display as error "raw/sample is missing: Parts 1 to 3 need it."
    exit 601
}
quietly {
    import delimited using "$raw/sample/sample_riders.csv", clear ///
        varnames(1) case(lower) stringcols(_all) encoding("utf-8")
    keep if rid != ""
    gen byte L = real(listlevel)
    keep rid L
    duplicates drop
    save "$data/sample_list.dta", replace
    import delimited using "$raw/sample/sample_scores.csv", clear ///
        varnames(1) case(lower) stringcols(_all) encoding("utf-8") bindquote(strict) maxquotedrows(unlimited)
    drop listlevel                               // a rider can be drawn at two levels
    gen long seq = _n
}
tidyrecs
quietly save "$data/sample_records.dta", replace

/******************************************************************************
  PART 1   WHY ARE MY NUMBERS DIFFERENT FROM USEF'S?
******************************************************************************/

/*----------------------------------------------------------------------------
  1A  The riders in my number: judges, medalists, and the random sample
      The sample stands for all riders who moved up in 2024-26 and are not in
      the judge or medalist files. When the names were drawn there were 539 of
      them at Third, 261 at Fourth and 215 at PSG (a fixed fact of the draw).
      Weight = that number / sampled riders whose records were found.
----------------------------------------------------------------------------*/
global POOL3 = 539
global POOL4 = 261
global POOL5 = 215
tempfile inrecs pop ids
quietly {
    use "$data/records.dta", clear
    keep rid
    duplicates drop
    save `inrecs'
    forvalues L = 3/5 {
        use "$data/sample_records.dta", clear
        keep if lvn == `L' & !missing(pct) & !fs
        keep rid
        duplicates drop
        gen byte L = `L'
        merge 1:1 rid L using "$data/sample_list.dta", keep(match) nogen
        count
        global N`L' = r(N)
        global WT`L' = ${POOL`L'} / r(N)
    }
    * one row per rider and level: weight 1 on file; sampled riders already on file are not added twice
    forvalues L = 3/5 {
        use `inrecs', clear
        gen byte L = `L'
        gen double w = 1
        tempfile p`L'
        save `p`L''
        use "$data/sample_list.dta", clear
        keep if L == `L'
        merge 1:1 rid using `inrecs', keep(master) nogen
        gen double w = ${WT`L'}
        append using `p`L''
        save `p`L'', replace
    }
    use `p3', clear
    append using `p4'
    append using `p5'
    save `pop'
    * all their tests
    use "$data/sample_records.dta", clear
    merge m:1 rid using `inrecs', keep(master) nogen
    append using "$data/records.dta"
    save "$data/part1_tests.dta", replace
}
display as text "RESULT  sampled riders found: " as result "$N3  $N4  $N5"
* Expect: 65, 66, 68

/*----------------------------------------------------------------------------
  1B  Who has the MER today? Four judge rules, two sets of tests, two windows
      top_JTR = the highest level where the rider has the scores (0 = none)
        J 0 = Dec 2018 to Nov 2026, 1 = stopped in June 2026
        T 0 = Tests 2 and 3, 1 = Test 1 too
        R 1 = the rule as written   2 = two 63s with a panel, or any three
          3 = one 63 from a panel, or any two   4 = any two 63s
----------------------------------------------------------------------------*/
* toplevels: from tests in memory (rid dt lvn pct mertest fs panel solo) to one row per rider
capture program drop toplevels
program define toplevels
    args from to anytest stub
    quietly {
        keep if inrange(dt, `from', `to') & pct >= 63 & !missing(pct) & !fs & !missing(lvn)
        if !`anytest' keep if mertest
        tally rid lvn
        gen double `stub'1 = cond(mer, lvn, 0)
        gen double `stub'2 = cond((pan >= 1 & k >= 2) | k >= 3, lvn, 0)
        gen double `stub'3 = cond(pan >= 1 | k >= 2, lvn, 0)
        gen double `stub'4 = cond(k >= 2, lvn, 0)
        collapse (max) `stub'1 `stub'2 `stub'3 `stub'4, by(rid)
    }
end
tempfile tops
local first 1
forvalues J = 0/1 {
    forvalues T = 0/1 {
        use "$data/part1_tests.dta", clear
        if `J' == 0 toplevels $W0 $W1 `T' top_`J'`T'
        else toplevels $J0 $J1 `T' top_`J'`T'
        if !`first' quietly merge 1:1 rid using `tops', nogen
        quietly save `tops', replace
        local first 0
    }
}

/*----------------------------------------------------------------------------
  1C  Twelve ways to choose who is counted, and the 96 ways (12 x 2 x 4)
      The numbers in the post:
        my number            group 2, Tests 2 and 3, rule as written
        2+ shows in 2026     group 10 (they had to be members)
        2+ shows by June     group 11, both windows stopped in June 2026
        Test 1 too / any two 63s   group 2 (and 10) with that one change
----------------------------------------------------------------------------*/
* shows in each period (any class, scored or not)
tempfile nshows
quietly {
    use "$data/part1_tests.dta", clear
    keep if dt >= mdy(7, 1, 2025)
    gen byte p26  = dt >= $D26
    gen byte pjun = dt >= $D26 & dt <= $J1
    gen byte p12  = dt <= $J1
    collapse (max) p26 pjun p12, by(rid competition)
    collapse (sum) n26 = p26 njun = pjun n12 = p12, by(rid)
    save `nshows'
}
tempname pf
quietly postfile `pf' byte(L group anytest rule) double(riders wriders pct) using "$data/ways.dta", replace
forvalues L = 3/5 {
    quietly {
        use "$data/part1_tests.dta", clear
        keep if lvn == `L' & !fs & !missing(pct)
        gen byte in8   = dt >= $W0
        gen byte t23   = in8 & mertest
        gen byte d23   = dt >= mdy(12, 1, 2023)
        gen byte l26   = dt >= $D26
        gen byte jn8   = inrange(dt, $J0, $J1)
        gen byte g1 = 1
        collapse (max) g1 t23 d23 l26 jn8 (sum) in8, by(rid)
        merge 1:1 rid using `nshows', keep(master match) nogen
        foreach v in n26 njun n12 {
            replace `v' = 0 if missing(`v')
        }
        gen byte g2 = in8 >= 1
        gen byte g3 = in8 >= 2
        gen byte g4 = in8 >= 3
        gen byte g5 = in8 >= 5
        gen byte g6 = t23
        gen byte g7 = d23
        gen byte g8 = l26
        gen byte g9  = in8 >= 1 & n26 >= 1
        gen byte g10 = in8 >= 1 & n26 >= 2
        gen byte g11 = jn8 & njun >= 2
        gen byte g12 = jn8 & n12 >= 2
        gen byte g13 = jn8                       // not one of the 12: my number, stopped in June
        merge 1:1 rid using `tops', keep(master match) nogen
        gen byte L = `L'
        merge 1:1 rid L using `pop', keep(match) nogen
        forvalues g = 1/13 {
            local J = `g' >= 11
            forvalues T = 0/1 {
                forvalues R = 1/4 {
                    gen byte ok = top_`J'`T'`R' >= `L' - 1 & !missing(top_`J'`T'`R')
                    gen double wok = w * ok
                    summarize w if g`g'
                    local a = r(sum)
                    local n = r(N)
                    summarize wok if g`g'
                    post `pf' (`L') (`g') (`T') (`R') (`n') (`a') (100 * r(sum) / `a')
                    drop ok wok
                }
            }
        }
    }
}
postclose `pf'
quietly use "$data/ways.dta", clear
* one line of the post = one group, test set and rule
capture program drop wayline
program define wayline
    args lab g t r
    local out ""
    forvalues L = 3/5 {
        quietly summarize pct if L == `L' & group == `g' & anytest == `t' & rule == `r'
        local out "`out' `r(mean)'"
    }
    showres "`lab'" `out'
end
wayline "my number"                           2 0 1
wayline "2+ shows in 2026"                   10 0 1
wayline "2+ shows by June 2026"              11 0 1
wayline "Test 1 too"                          2 1 1
wayline "any two 63s"                         2 0 4
wayline "2+ shows in 2026 and Test 1 too"    10 1 1
wayline "2+ shows in 2026 and any two 63s"   10 0 4
wayline "everyone who ever showed the level"  1 0 1
wayline "my number, stopped in June 2026"    13 0 1
* Expect (Third Fourth PSG):
*   my number:   53.4  59.5  56.1
*   2+ shows in 2026:   65.0  70.6  65.1
*   2+ shows by June 2026:   66.6  73.5  67.8
*   Test 1 too:   64.7  68.0  63.3
*   any two 63s:   65.9  72.0  69.1
*   2+ shows in 2026 and Test 1 too:   75.8  78.7  72.7
*   2+ shows in 2026 and any two 63s:   75.7  80.4  75.9
*   everyone who ever showed the level:   51.5  56.9  53.4
*   my number, stopped in June 2026:   53.1  60.1  55.9
quietly {
    drop if group == 13
    gen double usef = cond(L == 3, $U3, cond(L == 4, $U4, $U5))
    gen double gap = abs(pct - usef)
    drop riders wriders usef
    bysort group anytest rule: egen double maxgap = max(gap)
    drop gap
    reshape wide pct, i(group anytest rule) j(L)
    save "$data/ways96.dta", replace
    count
    local all = r(N)
    count if maxgap <= 3
}
display as text "RESULT  ways of counting: " as result `all' as text ", within 3 points of USEF at all three levels: " as result r(N)
* Expect: 96, 8

/*----------------------------------------------------------------------------
  1D  Everyone in the show data (the gray x), corrected for missing shows
----------------------------------------------------------------------------*/
* ---- one name per person: first + last name, joined when two spellings share a horse
tempfile shw spells pairs edges lab people
quietly {
    use "$data/shows.dta", clear
    keep rk
    duplicates drop
    firstlast k rk
    replace k = "" if ustrregexm(rk, "[0-9]|&|/|\btba\b|\btbd\b|unknown")
    drop if k == ""
    tempfile keys
    save `keys'
    use "$data/shows.dta", clear
    merge m:1 rk using `keys', keep(match) nogen
    save `shw'
    preserve
    collapse (min) lo = dt (max) hi = dt, by(k)
    gen f = word(k, 1)
    gen l = word(k, 2)
    save `spells'
    restore
    keep if hk != ""
    keep hk k
    duplicates drop
    bysort hk: gen nk = _N                       // names on this horse
    merge m:1 k using `spells', keep(match) nogen
    save `pairs'
    * pairs with the same last name, then pairs with the same first name
    foreach c in l f {
        use `pairs', clear
        rename (k lo hi nk) (k2 lo2 hi2 nk2)
        if "`c'" == "l" rename f f2
        else rename l l2
        tempfile other
        save `other', replace
        use `pairs', clear
        joinby hk `c' using `other'
        keep if k < k2
        if "`c'" == "l" gen l2 = l
        else gen f2 = f
        tempfile j`c'
        save `j`c'', replace
    }
    append using `jl'
    * one letter apart: x and y agree up to letter i, and the rest agrees after a swap, a drop or an insert
    foreach c in f l {
        gen same`c' = 0
        gen longest = max(length(`c'), length(`c'2))
        summarize longest
        forvalues i = 1/`r(max)' {
            replace same`c' = `i' if same`c' == `i' - 1 & substr(`c', `i', 1) == substr(`c'2, `i', 1) & `i' <= min(length(`c'), length(`c'2))
        }
        gen r1 = substr(`c', same`c' + 1, .)
        gen r2 = substr(`c'2, same`c' + 1, .)
        gen byte near`c' = `c' == `c'2 | (abs(length(`c') - length(`c'2)) <= 1 & ///
            (substr(r1, 2, .) == substr(r2, 2, .) | r1 == substr(r2, 2, .) | substr(r1, 2, .) == r2))
        drop longest r1 r2 same`c'
    }
    gen byte t = 0
    * first name spelled two ways (one letter, or one is the start of the other)
    replace t = 1 if l == l2 & (nearf | (length(f) >= 3 & length(f2) >= 3 & (strpos(f, f2) == 1 | strpos(f2, f) == 1)))
    * last name spelled two ways
    replace t = 1 if f == f2 & nearl & length(l) > 3
    * hyphenated last name
    replace t = 1 if f == f2 & length(f) > 2 & (strpos("-" + l2 + "-", "-" + l + "-") > 0 | strpos("-" + l + "-", "-" + l2 + "-") > 0)
    * name change: few names on the horse, and one name stops about when the other starts
    replace t = 1 if f == f2 & length(f) > 2 & nk <= 4 & (hi <= lo2 + 60 | hi2 <= lo + 60)
    keep if t
    keep k k2
    duplicates drop
    save `edges'
    * chains: every name gets the smallest label it is connected to
    use `spells', clear
    keep k
    sort k
    gen long person = _n
    save `lab'
    use `edges', clear
    rename (k k2) (k2 k)
    append using `edges'
    save `edges', replace                        // both directions
    local moved 1
    while `moved' > 0 {
        use `edges', clear
        rename (k k2) (k0 k)
        merge m:1 k using `lab', keep(match) nogen
        collapse (min) p2 = person, by(k0)
        rename k0 k
        merge 1:1 k using `lab', keep(using match) nogen
        count if p2 < person
        local moved = r(N)
        replace person = p2 if p2 < person
        drop p2
        save `lab', replace
    }
    use `shw', clear
    merge m:1 k using `lab', keep(match) nogen
    * a name riding in two states on one day is two people: left out
    preserve
    keep if length(state) == 2 & src != "c"
    keep person dt state
    duplicates drop
    bysort person dt: keep if _N > 1
    keep person
    duplicates drop
    tempfile two
    save `two'
    restore
    merge m:1 person using `two', keep(master) nogen
    save `shw', replace
}
* ---- which of them have complete records? same name, one candidate, and shared scores
quietly {
    use `shw', clear
    keep person k
    duplicates drop
    joinby k using `names'
    keep person rid
    duplicates drop
    bysort person: keep if _N == 1
    save `people'
    use "$data/records.dta", clear
    keep if !missing(lvn, pct)
    gen long p100 = round(100 * pct)
    keep rid lvn p100
    duplicates drop
    gen byte hit = 1
    tempfile rs
    save `rs'
    use `shw', clear
    merge m:1 person using `people', keep(match) nogen
    keep if lvn >= 2 & !missing(lvn)
    gen long p100 = round(100 * pct)
    merge m:1 rid lvn p100 using `rs', keep(master match) nogen
    replace hit = 0 if missing(hit)
    collapse (sum) hit (count) got = pct, by(person rid)
    keep if hit >= 1 & hit >= .3 * got
    keep person rid
    save `people', replace
}
* ---- the MER from the show data alone, and from the complete record
quietly {
    tempfile ts nr
    use `shw', clear
    drop k
    rename person rid
    toplevels $W0 $W1 0 s
    keep rid s1
    rename (rid s1) (person stop)
    save `ts'
    use `shw', clear
    keep if dt >= $D26
    keep person show
    duplicates drop
    bysort person: gen long n26 = _N             // shows since Dec 1, 2025
    bysort person: keep if _n == 1
    keep person n26
    save `nr'
}
* Correction: among riders with complete records, how often do the shows miss an MER they have, and
* how often do the shows give one the record does not? Everyone else gets the same rates.
tempname pe
quietly postfile `pe' byte(need L) double(riders raw fixed) using "$data/everyone.dta", replace
foreach need in 0 2 {
    forvalues L = 3/5 {
        quietly {
            use `shw', clear
            keep if lvn == `L' & !fs & dt >= $W0
            keep person
            duplicates drop
            merge 1:1 person using `nr', keep(master match) nogen
            replace n26 = 0 if missing(n26)
            keep if n26 >= `need'
            merge 1:1 person using `ts', keep(master match) nogen
            gen byte s = stop >= `L' - 1 & !missing(stop)
            merge 1:1 person using `people', keep(master match)
            gen byte onfile = _merge == 3
            drop _merge
            merge m:1 rid using `tops', keep(master match) nogen
            gen byte full = top_001 >= `L' - 1 & !missing(top_001) if onfile
            count
            local a = r(N)
            count if s
            local raw = 100 * r(N) / `a'
            count if onfile & full
            local true = r(N)
            count if onfile & s
            local ps = r(N)
            count if onfile & s & !full
            local lose = r(N) / `ps'
            count if onfile & !s
            local ns = r(N)
            count if onfile & !s & full
            local miss = r(N) / `ns'
            count if !onfile
            local o = r(N)
            count if !onfile & s
            local p = r(N) / `o'
            post `pe' (`need') (`L') (`a') (`raw') (100 * (`true' + `o' * (`p' * (1 - `lose') + (1 - `p') * `miss')) / `a')
        }
    }
}
postclose `pe'
use "$data/everyone.dta", clear
foreach need in 0 2 {
    foreach v in raw fixed {
        local out ""
        forvalues L = 3/5 {
            quietly summarize `v' if need == `need' & L == `L'
            local out "`out' `r(mean)'"
        }
        showres "everyone in the show data, `need'+ shows in 2026, `v'" `out'
    }
}
* Expect (Third Fourth PSG):
*   everyone in the show data, 0+ shows in 2026, raw:   45.9  51.2  53.6
*   everyone in the show data, 0+ shows in 2026, fixed:   52.0  57.4  59.5
*   everyone in the show data, 2+ shows in 2026, raw:   63.7  66.9  66.4
*   everyone in the show data, 2+ shows in 2026, fixed:   69.3  72.1  71.2
* ---- 2+ shows in 2026 at ANY level: share with the MER for Third (not corrected)
quietly {
    use `nr', clear
    keep if n26 >= 2
    merge 1:1 person using `ts', keep(master match) nogen
    gen byte s = stop >= 2 & !missing(stop)
    summarize s
}
showres "2+ shows in 2026, any level, MER for Third" `=100 * r(mean)'
* Expect: 39.3
* ---- average scores on the tests that count
use "$data/shows.dta", clear
local out ""
forvalues L = 3/5 {
    quietly summarize pct if lvn == `L' & mertest & dt >= $W0
    local out "`out' `=strtrim(string(r(mean), "%6.2f"))'"
}
display as text "RESULT  average score on the tests that count: " as result "`out'"
* Expect: 63.03 63.13 62.82

/*----------------------------------------------------------------------------
  1E  Charts
----------------------------------------------------------------------------*/
* plain Stata versions of the charts in the posts (a chart that fails never stops the file)
global BG    "246 243 235"
global INK   "31 42 36"
global GREY  "108 111 105"
global GREEN "47 84 70"
global RUST  "179 94 58"
global OPT graphregion(color("$BG")) plotregion(color("$BG")) xsize(12) ysize(8)
capture program drop savechart
program define savechart
    args name
    quietly graph export "$figs/`name'.png", replace width(2000)
end
if $CHARTS {
    use "$data/ways.dta", clear
    quietly keep if group == 2 & anytest == 0 & rule == 1
    quietly keep L pct
    quietly merge 1:m L using "$data/everyone.dta", keep(match) nogen
    quietly keep if need == 0
    gen double usef = cond(L == 3, $U3, cond(L == 4, $U4, $U5))
    gen y = -L
    capture noisily twoway (rspike pct usef y, horizontal lcolor("$GREY%40"))              ///
        (scatter y pct, mcolor("$GREEN") msize(large))                                     ///
        (scatter y usef, mcolor("$RUST") msize(large))                                     ///
        (scatter y fixed, mcolor("$GREY") msymbol(X) msize(large)),                        ///
        ylabel(-3 "Third" -4 "Fourth" -5 "PSG", angle(0) nogrid) yscale(range(-5.5 -2.5))  ///
        xlabel(0(20)100) xtitle("Share of riders who qualify (%)") ytitle("Level")         ///
        legend(order(2 "My number" 3 "USEF" 4 "Everyone in the show data") rows(1) pos(6) region(color("$BG")))        ///
        title("USEF says 7 in 10 qualify. I get a little over half.", color("$INK") pos(11) span) $OPT
    capture noisily savechart part1_1_my_number
    use "$data/ways96.dta", clear
    sort maxgap
    gen rank = _n
    capture noisily twoway (scatter maxgap rank if maxgap > 3, mcolor("$GREY%60"))         ///
        (scatter maxgap rank if maxgap <= 3, mcolor("$RUST")), yline(3, lcolor("$INK"))    ///
        ytitle("Largest distance from USEF (percentage points)") xtitle("96 ways of counting, closest first") ///
        title("Several ways of counting land close to USEF", color("$INK") pos(11) span) legend(off) $OPT
    capture noisily savechart part1_3_ways
    use "$data/ways.dta", clear
    quietly {
        gen byte bar = .
        replace bar = 1 if group == 2  & anytest == 0 & rule == 1
        replace bar = 3 if group == 10 & anytest == 0 & rule == 1
        replace bar = 4 if group == 11 & anytest == 0 & rule == 1
        replace bar = 5 if group == 2  & anytest == 1 & rule == 1
        replace bar = 6 if group == 2  & anytest == 0 & rule == 4
        replace bar = 7 if group == 10 & anytest == 1 & rule == 1
        replace bar = 8 if group == 10 & anytest == 0 & rule == 4
        keep if !missing(bar)
        keep L bar pct
        tempfile bars
        save `bars'
        use "$data/everyone.dta", clear
        keep if need == 2
        gen byte bar = 2
        rename fixed pct
        keep L bar pct
        append using `bars'
        label define bar 1 "My number" 2 "Everyone, 2+ shows" 3 "2+ shows in 2026" 4 "2+ shows by June" ///
            5 "Test 1 too" 6 "Any two 63s" 7 "2+ shows, Test 1 too" 8 "2+ shows, any two 63s"
        label values bar bar
        label define L 3 "Third" 4 "Fourth" 5 "PSG"
        label values L L
        gen double usef = cond(L == 3, $U3, cond(L == 4, $U4, $U5))
    }
    capture noisily graph hbar (mean) pct usef, over(bar) by(L, rows(1) note("") graphregion(color("$BG")) ///
        title("Who I count and which scores I count both matter", color("$INK")))          ///
        bar(1, color("$GREEN")) bar(2, color("$RUST")) legend(order(1 "My number" 2 "USEF")) ///
        ytitle("Share of riders who qualify (%)") blabel(bar, format(%3.0f)) yscale(range(0 95))
    capture noisily savechart part1_2_every_group
}

/******************************************************************************
  PART 2   EXPERIENCE EXPIRES
******************************************************************************/

/*----------------------------------------------------------------------------
  2A  The MER today (last eight years) and ever (no limit), by group
      Who is counted: everyone in the group who ever showed the level.
      Still showing = at least one test at Second or higher since Dec 1, 2023.
----------------------------------------------------------------------------*/
* todayever: from a tests file to one row per rider: top level today (top81), ever (topall1), active
capture program drop todayever
program define todayever
    args tests saving
    tempfile a b
    quietly {
        use "`tests'", clear
        toplevels $W0 $W1 0 top8
        keep rid top81
        save `a'
        use "`tests'", clear
        toplevels -50000 $W1 0 topall
        keep rid topall1
        merge 1:1 rid using `a', nogen
        save `a', replace
        use "`tests'", clear
        keep if !missing(lvn, pct) & !fs
        gen byte active = dt >= mdy(12, 1, 2023)
        foreach L in 3 4 5 8 {
            gen byte rode`L' = lvn == `L'
        }
        collapse (max) active rode3 rode4 rode5 rode8, by(rid)
        merge 1:1 rid using `a', keep(master match) nogen
        replace top81 = 0 if missing(top81)
        replace topall1 = 0 if missing(topall1)
        save "`saving'", replace
    }
end
tempfile te1 te2
todayever "$data/records.dta" "`te1'"
todayever "$data/sample_records.dta" "`te2'"
tempname p2
quietly postfile `p2' str20 group byte(L who) double(riders today ever) using "$data/part2.dta", replace
* who: 0 everyone, 1 showed in the last three years, 2 did not
foreach g in sjudge isjudge isGold isSilver isBronze sample {
    foreach L in 3 4 5 8 {
        quietly {
            if "`g'" == "sample" {
                use "$data/sample_list.dta", clear
                keep if L == `L'
                merge 1:1 rid using `te2', keep(match) nogen
            }
            else {
                use "$data/groups.dta", clear
                keep if `g'
                merge 1:1 rid using `te1', keep(match) nogen
            }
            keep if rode`L'
            gen byte today = 100 * (top81 >= `L' - 1)
            gen byte ever  = 100 * (topall1 >= `L' - 1)
            forvalues w = 0/2 {
                summarize today if `w' == 0 | active == (`w' == 1)
                local n = r(N)
                local t = r(mean)
                summarize ever if `w' == 0 | active == (`w' == 1)
                if `n' > 0 post `p2' ("`g'") (`L') (`w') (`n') (`t') (r(mean))
            }
        }
    }
}
postclose `p2'
use "$data/part2.dta", clear
format today ever %5.1f
display as text "RESULT  the MER today and ever, by group (L = level; who 0 = everyone)"
list group L riders today ever if who == 0, noobs sepby(group)
* Expect: today / ever, Third Fourth PSG Grand Prix
*   sjudge   42.7 / 93.3   39.2 / 89.9   35.9 / 88.5   18.1 / 50.0
*   isjudge   56.7 / 90.4   54.1 / 89.5   49.7 / 87.8   29.3 / 52.9
*   isGold   85.2 / 96.1   84.0 / 95.5   80.1 / 91.3   51.2 / 52.9
*   isSilver   66.6 / 77.6   62.0 / 71.0   50.4 / 53.5   21.2 / 21.9
*   isBronze   36.6 / 41.4   36.1 / 38.9   20.7 / 21.8   33.3 / 33.3
*   sample   35.4 / 36.9   53.0 / 54.5   54.4 / 58.8   55.8 / 62.8
* In the post every judge is counted as having had the MER for Third, Fourth and PSG at some point
* (a license takes five 65s, and the oldest records are cut off). So "ever" is 100% there for judges.

/*----------------------------------------------------------------------------
  2B  Showed in the last three years (who = 1) or not (who = 2)
----------------------------------------------------------------------------*/
display as text "RESULT  the MER today, by whether they still show"
list group L who riders today if who > 0 & riders >= 20, noobs sepby(group L)
* Expect: today, showed in the last three years / did not, Third Fourth PSG Grand Prix (. = under 20 riders)
*   sjudge   89.3 / 14.9   82.8 / 14.0   75.9 / 12.2   37.9 / 4.7
*   isjudge   91.1 / 21.6   87.8 / 20.9   81.1 / 18.7   46.7 / 9.2
*   isGold   91.2 / 58.1   89.9 / 57.9   85.1 / 58.1   54.2 / 38.0
*   isSilver   76.1 / 40.0   70.8 / 37.3   58.3 / 28.6   22.6 / .
*   isBronze   43.4 / 23.6   41.7 / 20.8   23.3 / 11.9   . / .
*   sample   35.4 / .   53.0 / .   54.4 / .   55.8 / .

/*----------------------------------------------------------------------------
  2C  Charts
----------------------------------------------------------------------------*/
if $CHARTS {
    use "$data/part2.dta", clear
    quietly {
        gen double y = .
        local k 0
        foreach g in sjudge isjudge isGold isSilver isBronze sample {
            local ++k
            replace y = -`k' if group == "`g'"
        }
        replace ever = 100 if inlist(group, "sjudge", "isjudge") & L < 8 & who == 0
        label define L2 3 "Third" 4 "Fourth" 5 "PSG" 8 "Grand Prix"
        label values L L2
        keep if riders >= 20
    }
    local yl ylabel(-1 "S judges" -2 "All judges" -3 "Gold medalists" -4 "Silver medalists" -5 "Bronze medalists" -6 "Recently moved up", angle(0) nogrid)
    capture noisily twoway (rspike today ever y if who == 0, horizontal lcolor("$GREY%40")) ///
        (scatter y ever if who == 0, mcolor("$GREY"))                                      ///
        (scatter y today if who == 0, mcolor("$GREEN")), by(L, rows(1) note("") graphregion(color("$BG")) ///
        title("Some riders' scores expired. Others never had the MER.", color("$INK")))    ///
        `yl' ytitle("Group") xtitle("Share of riders with the MER (%)") xlabel(0(25)100)    ///
        legend(order(2 "Ever had it" 3 "Has it today") rows(1))
    capture noisily savechart part2_1_ever_and_today
    capture noisily twoway (scatter y today if who == 2, mcolor("$RUST"))                  ///
        (scatter y today if who == 1, mcolor("$GREEN")), by(L, rows(1) note("") graphregion(color("$BG")) ///
        title("Riders who keep showing are far more likely to have it", color("$INK")))    ///
        `yl' ytitle("Group") xtitle("Share of riders with the MER today (%)") xlabel(0(25)100) ///
        legend(order(1 "Hasn't shown in the last 3 years" 2 "Showed in the last 3 years") rows(1))
    capture noisily savechart part2_2_still_showing
}

/******************************************************************************
  PART 3   WHO HAD THE MER BEFORE THEY MOVED UP?
******************************************************************************/

/*----------------------------------------------------------------------------
  3A  One row per rider and move up
      Riders whose first test at the level was in Jan 2024 to Nov 2026, who rode
      the level below first (I-1 or I-2 for Grand Prix), nothing higher first,
      and had been to four or more shows by then. For the complete records: the
      whole climb is on file (first test at Second Level in 2000 or later).
        mer     had the MER from the level just below, scores of the 8 years before
        two60   two scores of 60%+ there, any test, two different judges among them
        every   had the MER at each step from Third up
        mer_i, two60_i, every_i   Grand Prix only: at I-1 OR at I-2
----------------------------------------------------------------------------*/
* beforeup: riders with the scores at level `b' in the eight years before day `up'
capture program drop beforeup
program define beforeup
    args tests firsts up b new saving
    quietly {
        use "`tests'", clear
        keep if lvn == `b' & !missing(pct) & !fs & pct >= 60
        merge m:1 rid using "`firsts'", keep(match) keepusing(`up') nogen
        eightback d8 `up'
        keep if dt < `up' & dt >= d8 & !missing(`up')
        tempfile all t60
        save `all'
        tally rid
        gen byte two`new' = k >= 2 & (pan >= 1 | one >= 2)
        keep rid two`new'
        save `t60'
        use `all', clear
        keep if mertest & pct >= 63
        tally rid
        gen byte mer`new' = mer
        keep rid mer`new'
        merge 1:1 rid using `t60', nogen
        replace mer`new' = 0 if missing(mer`new')
        save "`saving'", replace
    }
end
* moveups: tests file (rid dt lvn pct mertest fs panel solo show) to one row per rider and move
capture program drop moveups
program define moveups
    args tests group records
    tempfile firsts steps one out
    quietly {
        use "`tests'", clear
        keep if !missing(lvn, pct) & !fs
        collapse (min) f = dt, by(rid lvn)
        reshape wide f, i(rid) j(lvn)
        capture confirm variable f1
        if _rc gen double f1 = .
        gen double fi = min(f6, f7)              // first Intermediate test
        save `firsts'
        save `steps'
        forvalues k = 3/8 {
            local b = `k' - 1
            beforeup "`tests'" "`firsts'" f`k' `b' `k' "`one'"
            merge 1:1 rid using `steps', keep(using match) nogen
            save `steps', replace
        }
        beforeup "`tests'" "`firsts'" f8 6 8i "`one'"
        merge 1:1 rid using `steps', keep(using match) nogen
        save `steps', replace
        beforeup "`tests'" "`firsts'" fi 5 fi "`one'"
        merge 1:1 rid using `steps', keep(using match) nogen
        foreach v of varlist mer* two* {
            replace `v' = 0 if missing(`v')
        }
        save `steps', replace
        foreach L in 3 4 5 8 {
            * shows up to and including that day (any class, scored or not)
            use "`tests'", clear
            merge m:1 rid using `firsts', keep(match) keepusing(f`L') nogen
            keep if dt <= f`L' & !missing(f`L')
            keep rid show
            duplicates drop
            gen byte nshow = 1
            collapse (sum) nshow, by(rid)
            merge 1:1 rid using `steps', keep(match) nogen
            keep if inrange(f`L', $M0, $W1) & nshow >= 4
            if `L' == 8 keep if fi < f8
            else {
                local b = `L' - 1
                keep if f`b' < f`L'
                local a = `L' + 1
                forvalues h = `a'/8 {
                    drop if f`h' < f`L'
                }
            }
            if `records' keep if f2 >= mdy(1, 1, 2000) & !missing(f2)
            gen byte mer   = mer`L'
            gen byte two60 = two`L'
            gen byte every = mer3
            if `L' >= 4 replace every = every & mer4
            if `L' >= 5 replace every = every & mer5
            gen byte mer_i   = .
            gen byte two60_i = .
            gen byte every_i = .
            if `L' == 8 {
                replace mer_i   = mer8 | mer8i
                replace two60_i = two8 | two8i
                replace every_i = every & merfi & mer_i
                replace every   = every & mer6 & mer7 & mer8
            }
            gen byte L = `L'
            gen str20 group = "`group'"
            keep rid group L mer two60 every mer_i two60_i every_i
            if `L' > 3 append using `out'
            save `out', replace
        }
    }
end
tempfile g1 g2
moveups "$data/records.dta" "On file" 1
quietly save `g1'
moveups "$data/sample_records.dta" "Random sample" 1
quietly merge 1:1 rid L using "$data/sample_list.dta", keep(match) nogen      // only the level they were drawn for
quietly save `g2'
quietly {
    use "$data/shows.dta", clear
    rename rk rid
    keep rid dt lvn pct mertest fs panel solo show
    tempfile sh
    save `sh'
}
moveups "`sh'" "Show data" 0
quietly {
    append using `g1'
    append using `g2'
    foreach v in mer two60 every mer_i two60_i every_i {
        replace `v' = 100 * `v'
    }
    collapse (count) riders = mer (mean) mer two60 every mer_i two60_i every_i, by(group L)
    save "$data/part3.dta", replace
}

/*----------------------------------------------------------------------------
  3B  The numbers in the post
----------------------------------------------------------------------------*/
format mer two60 every mer_i two60_i every_i %5.1f
display as text "RESULT  before moving up (%): the MER, two 60s from two judges, the MER at every step"
list group L riders mer two60 every, noobs sepby(group)
* Expect:
*   MER / two 60s / MER at every step, for Third  Fourth  PSG  Grand Prix
*   On file   23.2 / 88.0 / 23.2   29.0 / 94.9 / 11.4   25.4 / 89.8 / 6.5   16.1 / 37.5 / 0.4
*   Random sample  22.2 / 85.2 / 22.2   20.5 / 66.7 / 2.6   29.0 / 87.1 / 6.5   28.6 / 54.3 / 0.0
*   Show data   19.6 / 83.3 / 19.6   28.4 / 87.4 / 9.7   25.1 / 84.8 / 5.3   19.9 / 41.1 / 0.9
display as text "RESULT  Grand Prix, counting Intermediate I or II"
list group riders mer_i two60_i every_i if L == 8, noobs
* Expect:
*   On file   60.9 / 90.3 / 0.8
*   Random sample  62.9 / 97.1 / 2.9
*   Show data   56.4 / 86.6 / 1.6

/*----------------------------------------------------------------------------
  3C  Charts
----------------------------------------------------------------------------*/
if $CHARTS {
    quietly {
        expand 2 if L == 8, generate(extra)
        replace L = 9 if extra
        foreach v in mer two60 every {
            replace `v' = `v'_i if extra
        }
        gen double y = -L
        replace y = -6 if L == 8
        replace y = -7 if L == 9
        replace group = "Judges and medalists" if group == "On file"
    }
    local yl ylabel(-3 "Third" -4 "Fourth" -5 "PSG" -6 "Grand Prix" -7 "GP, any Intermediate", angle(0) nogrid)
    capture noisily twoway (scatter y every, mcolor("212 160 60")) (scatter y mer, mcolor("$RUST")), ///
        by(group, rows(1) note("") graphregion(color("$BG"))                                ///
        title("From Third to PSG, few had the MER before moving up", color("$INK")))       ///
        `yl' ytitle("Moving up to") xtitle("Share of riders (%)") xlabel(0(25)100, format(%3.0f))          ///
        legend(order(1 "MER at every level on the way" 2 "MER from the level just below") rows(1))
    capture noisily savechart part3_1_mer_before
    capture noisily twoway (scatter y mer, mcolor("$RUST")) (scatter y two60, mcolor("$GREEN")), ///
        by(group, rows(1) note("") graphregion(color("$BG"))                                ///
        title("Far more had two 60s than the MER before moving up", color("$INK")))        ///
        `yl' ytitle("Moving up to") xtitle("Share of riders (%)") xlabel(0(25)100, format(%3.0f))          ///
        legend(order(1 "The MER" 2 "Two 60s from two judges") rows(1))
    capture noisily savechart part3_2_two_60s
}

/******************************************************************************
  PART 4   WHAT SCORE DO YOU NEED BEFORE YOU MOVE UP?
******************************************************************************/

/*----------------------------------------------------------------------------
  4A  One row per rider and move up to Third, Fourth or PSG, 2019 to 2026
      The move = the first test ever at the new level, with an earlier test at
      the level below and nothing higher on or before that day (any horse).
        old3   average of the last three tests at the old level
        new3   average of the first three at the new level (or fewer)
        mer    had the MER from the old level, scores of the 8 years before
----------------------------------------------------------------------------*/
tempfile tests mv link
quietly {
    use "$data/shows.dta", clear
    keep if !fs & !missing(lvn)
    drop if ustrregexm(rk, "[0-9]|&|/|\btba\b|\btbd\b|unknown")
    keep rk dt lvn pct mertest panel solo seq
    save `tests'
    forvalues L = 2/4 {
        local U = `L' + 1
        use `tests', clear
        gen double du = dt if lvn == `U'
        gen double dh = dt if lvn > `U'
        bysort rk: egen double t0 = min(du)
        bysort rk: egen double th = min(dh)
        keep if inrange(t0, mdy(1, 1, 2019), $W1) & (missing(th) | th > t0)
        gen byte old = lvn == `L' & dt < t0
        gen byte new = lvn == `U'
        keep if old | new
        bysort rk: egen n_old = total(old)
        keep if n_old > 0
        gen long back = -seq
        bysort rk old (back): gen r = _n         // 1 = last test at the old level
        bysort rk new (seq): gen q = _n          // 1 = first test at the new level
        gen double a = pct if old & r <= 3
        gen double b = pct if new & q <= 3
        gen double c = pct if new & q == 1
        collapse (mean) old3 = a new3 = b first = c (median) old3med = a new3med = b (max) n_old t0, by(rk)
        gen byte L = `L'
        if `L' > 2 append using `mv'
        save `mv', replace
    }
    eightback d8 t0
    egen long rider = group(rk)
    gen long move = _n
    save `mv', replace
    * who had the MER from the old level
    use `tests', clear
    keep if mertest & inrange(lvn, 2, 4) & pct >= 63
    rename lvn L
    joinby rk L using `mv'
    keep if dt < t0 & dt >= d8
    keep move panel solo
    tally move
    keep move mer
    merge 1:1 move using `mv', keep(using match) nogen
    replace mer = 0 if missing(mer)
    preserve
    keep if n_old >= 3
    keep rk L move t0 mer
    save `link'                                  // which rider each move belongs to, for Part 6
    restore
    drop rk
    save `mv', replace                           // no names from here on
}
quietly count
local all = r(N)
quietly keep if n_old >= 3
quietly save "$data/moves.dta", replace
quietly count
display as text "RESULT  move-ups to Third, Fourth, PSG: " as result `all' as text ", with 3+ tests at the old level: " as result r(N)
* Expect: 9333, 6862

/*----------------------------------------------------------------------------
  4B  Quantile regressions: new average on old average
      The line with 9 in 10 riders above it is the 0.1 quantile, and so on.
      Score needed = where that line crosses 55 or 60.
----------------------------------------------------------------------------*/
capture program drop qline
program define qline
    args y x q lab
    quietly qreg `y' `x', quantile(`q')
    local a = _b[_cons]
    local b = _b[`x']
    display as text "RESULT  `lab', quantile `q': slope " as result %5.2f `b' as text "  at 63: " as result %5.1f `a' + 63 * `b' ///
        as text "  at 60: " as result %5.1f `a' + 60 * `b' ///
        as text "  needed for 55: " as result %5.1f (55 - `a') / `b' as text "  needed for 60: " as result %5.1f (60 - `a') / `b'
    global QA = `a'
    global QB = `b'
end
foreach q in .5 .2 .1 {
    qline new3 old3 `q' "average of first three"
    global a`=round(100 * `q')' = $QA
    global b`=round(100 * `q')' = $QB
}
* Expect:
*   average of first three, quantile .5: slope  0.66  at 63:  61.1  at 60:  59.1  needed for 55:  53.7  needed for 60:  61.3
*   average of first three, quantile .2: slope  0.71  at 63:  58.5  at 60:  56.4  needed for 55:  58.1  needed for 60:  65.1
*   average of first three, quantile .1: slope  0.74  at 63:  57.0  at 60:  54.8  needed for 55:  60.3  needed for 60:  67.1
* checks in the caveats: only the first test; medians instead of averages
qline first old3 .1 "first test only"
qline new3med old3med .1 "medians"
* Expect:
*   first test only, quantile .1: slope  0.72  at 63:  55.7  at 60:  53.6  needed for 55:  62.0  needed for 60:  68.9
*   medians, quantile .1: slope  0.67  at 63:  56.7  at 60:  54.7  needed for 55:  60.5  needed for 60:  67.9

/*----------------------------------------------------------------------------
  4C  Around a 63% (and a 60%) average: how many end up under 55 and under 60?
----------------------------------------------------------------------------*/
quietly {
    gen byte u55 = 100 * (new3 < 55)
    gen byte u60 = 100 * (new3 < 60)
}
foreach c in 60 63 {
    foreach v in u55 u60 {
        quietly summarize `v' if inrange(old3, `c' - .5, `c' + .5)
        display as text "RESULT  average within half a point of `c', `v': " as result %5.1f r(mean) as text "%  (riders: " as result r(N) as text ")"
    }
}
* Expect: 60, u55  10.6;  60, u60  63.7;  63, u55   2.9;  63, u60  36.0
* Is there a jump at 63? Straight lines on both sides, riders within 3 points.
quietly {
    preserve
    gen double x = old3 - 63
    keep if abs(x) < 3
    gen byte over = x >= 0
    gen double xover = x * over
    regress new3 over x xover, vce(cluster rider)
}
display as text "RESULT  jump at 63: " as result %5.2f _b[over] as text "  se " as result %5.2f _se[over]
restore
* Expect: 0.03  se  0.17

/*----------------------------------------------------------------------------
  4D  Chart
----------------------------------------------------------------------------*/
if $CHARTS {
    local r = round($a10 + 63 * $b10)
    capture noisily twoway (function y = $a50 + $b50 * x, range(55 69) lcolor("$GREEN") lwidth(thick)) ///
        (function y = $a20 + $b20 * x, range(55 69) lcolor("$GREY") lwidth(thick))         ///
        (function y = $a10 + $b10 * x, range(55 69) lcolor("$RUST") lwidth(thick)),        ///
        xline(63, lcolor("$INK") lpattern(dash)) yline(55 60, lcolor("$GREY%40"))          ///
        xlabel(55(2)69) ylabel(50(5)65, angle(0) nogrid)                                   ///
        legend(order(1 "Half of riders score above this" 2 "8 in 10 do" 3 "9 in 10 do") rows(1) pos(6) region(color("$BG"))) ///
        title("After a 63% average, 9 in 10 riders average `r'% or better", color("$INK") pos(11) span) ///
        xtitle("Average of the last three tests at the lower level (%)") ytitle("Average at the new, higher level (%)") $OPT
    capture noisily savechart part4_1_lines
}

/******************************************************************************
  PART 5   IS THE FIRST TEST AT A NEW LEVEL THE ROUGHEST?
******************************************************************************/

/*----------------------------------------------------------------------------
  5A  Riders new to a level (Third to Grand Prix), first test there 2021-2026
      New = first test I can see at the level on any horse, after riding the
      level below (I-1 or I-2 for Grand Prix), nothing higher on or before it.
----------------------------------------------------------------------------*/
tempfile newr
quietly {
    forvalues L = 3/8 {
        use `tests', clear
        gen double du = dt if lvn == `L'
        gen double dh = dt if lvn > `L'
        gen double dl = dt if lvn == `L' - 1
        if `L' == 8 replace dl = dt if lvn == 6
        bysort rk: egen double t0 = min(du)
        bysort rk: egen double th = min(dh)
        bysort rk: egen double tl = min(dl)
        keep if lvn == `L' & year(t0) >= 2021 & tl < t0 & (missing(th) | th > t0)
        bysort rk (seq): gen k = _n              // 1 = first test at the level
        keep rk lvn dt pct k
        if `L' > 3 append using `newr'
        save `newr', replace
    }
    use `tests', clear
    keep if inrange(lvn, 3, 8) & year(dt) >= 2021
    gen byte who = 3                             // everyone at the level
    append using `newr'
    replace who = 1 if missing(who) & k == 1     // first test
    replace who = 2 if missing(who) & k >= 11    // after ten tests
    drop if missing(who)
    gen byte b1 = 100 * (pct < 55)
    gen byte b2 = 100 * (pct >= 55 & pct < 60)
    gen byte b3 = 100 * (pct >= 60 & pct < 63)
    gen byte b4 = 100 * (pct >= 63)
    keep lvn who pct b1 b2 b3 b4
    save "$data/part5_tests.dta", replace
}

/*----------------------------------------------------------------------------
  5B  Share of tests in each score band
----------------------------------------------------------------------------*/
display as text "RESULT  % of tests under 55, 55-60, 60-63, 63+  (who 1 = first test, 2 = after ten tests, 3 = everyone)"
preserve
collapse (count) tests = pct (mean) b1 b2 b3 b4, by(who)
format b1 b2 b3 b4 %5.1f
list, noobs
* Expect:
*   who 1: 9419 tests, 10.3  30.4  28.6  30.7
*   who 2: 9996 tests, 6.3  25.3  27.8  40.6
*   who 3: 148062 tests, 5.3  20.4  24.5  49.8
restore, preserve
quietly keep if who != 2
collapse (count) tests = pct (mean) b1 b4 (median) med = pct, by(who lvn)
format b1 b4 med %5.1f
list, noobs sepby(who)
* Expect:
*   under 55 / 63+ / median, for Third  Fourth  PSG  I-1  I-2  Grand Prix
*   who 1: 11.4 / 27.1 / 60.5   7.8 / 34.5 / 61.3   13.0 / 23.2 / 60.3   4.7 / 42.5 / 62.1   9.5 / 37.7 / 61.9   16.1 / 28.0 / 60.2
*   who 3: 6.0 / 46.6 / 62.6   4.4 / 50.3 / 63.0   6.1 / 47.8 / 62.7   2.1 / 60.1 / 64.0   3.6 / 56.1 / 63.7   6.5 / 52.0 / 63.3
restore

/*----------------------------------------------------------------------------
  5C  Does a rough start stay rough? Next five tests on the first one
      Riders with at least six tests at the level.
----------------------------------------------------------------------------*/
quietly {
    use `newr', clear
    gen double a = pct if k == 1
    gen double b = pct if inrange(k, 2, 6)
    collapse (mean) first = a next5 = b (max) n = k, by(rk lvn)
    drop rk
    save "$data/part5_next5.dta", replace
}
preserve
quietly keep if n >= 6
quietly count
display as text "RESULT  riders x level with six or more tests: " as result r(N)
* Expect: 3914
capture program drop fline
program define fline
    args q lab
    quietly qreg next5 first, quantile(`q')
    global QA = _b[_cons]
    global QB = _b[first]
    display as text "RESULT  `lab', quantile `q': slope " as result %5.2f $QB as text "  after a first test of 55: " as result %5.1f $QA + 55 * $QB ///
        as text ", 60: " as result %5.1f $QA + 60 * $QB as text ", 63: " as result %5.1f $QA + 63 * $QB
end
fline .5 "next five tests"
global c50 = $QA
global d50 = $QB
display as text "RESULT  the typical rider scores the same as on the first test at: " as result %5.1f $c50 / (1 - $d50)
fline .1 "next five tests"
global c10 = $QA
global d10 = $QB
* Expect:
*   next five tests, quantile .5: slope  0.52  after a first test of 55:  58.4, 60:  61.0, 63:  62.6
*   the typical rider scores the same as on the first test at:  62.1
*   next five tests, quantile .1: slope  0.54  after a first test of 55:  54.9, 60:  57.6, 63:  59.3
quietly {
    gen byte better = 100 * (next5 > first)
    gen byte u60    = 100 * (next5 < 60)
    summarize better
    local b = r(mean)
    summarize u60 if first < 55
}
display as text "RESULT  averaged higher over the next five: " as result %5.1f `b' as text "%.  After a first test under 55, still under 60: " as result %5.1f r(mean) "%"
* Expect: 57.5%, 82.5%
restore
* check in the caveats: riders with two or more tests
preserve
quietly keep if n >= 2
fline .5 "two or more tests"
fline .1 "two or more tests"
restore
* Expect: quantile .5: slope  0.55  after a first test of 55:  58.2, 60:  61.0, 63:  62.6;  quantile .1: slope  0.60  after a first test of 55:  54.2, 60:  57.2, 63:  59.0

/*----------------------------------------------------------------------------
  5D  Charts
----------------------------------------------------------------------------*/
if $CHARTS {
    capture noisily twoway (function y = x, range(50 70) lcolor("$INK"))                   ///
        (function y = $c50 + $d50 * x, range(50 70) lcolor("$GREEN") lwidth(thick))        ///
        (function y = $c10 + $d10 * x, range(50 70) lcolor("$RUST") lwidth(thick)),        ///
        xline(55, lcolor("$GREY") lpattern(dash)) xlabel(50(5)70) ylabel(50(5)70, angle(0) nogrid) ///
        legend(order(1 "Same as the first test" 2 "Half of riders average above this" 3 "9 in 10 do") rows(1) pos(6) region(color("$BG"))) ///
        title("A low first test usually isn't the new normal", color("$INK") pos(11) span) ///
        xtitle("Score on the first test at the new level (%)") ytitle("Average of the next five tests (%)") $OPT
    capture noisily savechart part5_3_next_five
    use "$data/part5_tests.dta", clear
    quietly {
        gen double x = min(max(pct, 46), 77.99)  // the end bars hold everything beyond them
        label define who 1 "New: first test" 2 "New: 11th test or later" 3 "Everyone at the level"
        label values who who
        label define lv 3 "Third" 4 "Fourth" 5 "PSG" 6 "Intermediate I" 7 "Intermediate II" 8 "Grand Prix"
        label values lvn lv
    }
    capture noisily histogram x, percent start(46) width(1) fcolor("$GREEN") lcolor("$BG") ///
        by(who, cols(1) note("") graphregion(color("$BG")) title("The first test at a new level is the roughest one", color("$INK"))) ///
        xline(55 60 63, lcolor("$GREY%60")) xtitle("Score on the test (%)") ytitle("Share of tests (%)")
    capture noisily savechart part5_1_first_test
    capture noisily twoway (histogram x if who == 1, percent start(46) width(1) fcolor("$RUST%60") lcolor("$BG")) ///
        (histogram x if who == 3, percent start(46) width(1) fcolor(none) lcolor("$INK")),  ///
        by(lvn, cols(2) note("") graphregion(color("$BG")) title("First tests score lower than usual at every level", color("$INK"))) ///
        xtitle("Score on the test (%)") ytitle("Share of tests (%)")                       ///
        legend(order(1 "First test, riders new to the level" 2 "Every test at the level") rows(1))
    capture noisily savechart part5_2_by_level
}

/******************************************************************************
  PART 6   THE MER IS A GOOD SIGN, BUT YOUR MEDIAN IS BETTER
******************************************************************************/

/*----------------------------------------------------------------------------
  6A  One row per rider and move up: the same riders as Part 4
        new    median of the first three tests at the new level (or fewer)
        good   a good start: new is 60% or higher (0 / 100, to read as percent)
        bad    a bad start: new is under 55% (0 / 100)
      From the old level, before the move:
        med    median of the last five tests (three or four, if that is all)
        med3   median of the last three tests
        low5   worst of the last five tests       best   best score at the level
        n_old  number of tests at the level       mer    had the MER
----------------------------------------------------------------------------*/
tempfile old5
quietly {
    use "$data/shows.dta", clear
    keep if !fs & !missing(lvn)
    keep rk dt lvn pct seq
    joinby rk using `link'
    keep if (lvn == L & dt < t0) | lvn == L + 1
    gen byte old = lvn == L
    gen long back = -seq
    bysort move old (back): gen r = _n           // 1 = last test at the old level
    bysort move old (seq): gen q = _n            // 1 = first test at the new level
    preserve
    keep if old & r <= 5
    keep move rk L dt pct
    save `old5'
    restore
    gen double x5  = pct if old & r <= 5
    gen double x3  = pct if old & r <= 3
    gen double y3  = pct if !old & q <= 3
    gen double top = pct if old
    collapse (median) med = x5 med3 = x3 new = y3 (min) low5 = x5 (max) best = top, by(move)
    merge 1:1 move using "$data/moves.dta", keep(match) nogen
    gen double good = 100 * (new >= 60)
    gen double bad  = 100 * (new < 55)
    save "$data/part6_moves.dta", replace
}
quietly count
display as text "RESULT  riders x moves: " as result r(N)
* Expect: 6862

/*----------------------------------------------------------------------------
  6B  Score sheets: the marks for each movement and for the rider
      One source only, 2019 to 2026. A sheet goes with a test when the rider,
      the level and the score (to one decimal) match, and the show started at
      most a week before. Marks are averaged over the judges.
        kind   what the line is about, for the measures in 6C
        nk     the harder movements a rider shows at each level
----------------------------------------------------------------------------*/
capture program drop readsheets
program define readsheets
    args y saving
    local f = cond(`y' < 2023, "sheets_`y'.csv", "sheets_`y'.csv")
    quietly {
        import delimited using "$ss/`f'", clear varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
        if `y' < 2023 {
            rename (ride_control_id ride_total_pct) (control_id official_total)
            forvalues j = 1/7 {
                capture confirm variable judge`j'_score
                if _rc gen judge`j'_score = ""
                rename judge`j'_score judge`j'
            }
            gen line = movement
        }
        else gen line = cond(collective_name != "", collective_name, description)
        keep level show_id show_start class_id class_name control_id rider official_total line judge1 judge2 judge3 judge4 judge5 judge6 judge7
        keep if inlist(level, "2nd", "3rd", "4th", "PSG", "Int", "GP")
        drop if ustrregexm(ustrlower(class_name), "freestyle|musical|\bkur\b")
        gen double total = 0
        gen byte n = 0
        forvalues j = 1/7 {
            gen double m = real(judge`j')
            replace total = total + m if !missing(m)
            replace n = n + 1 if !missing(m)
            drop m judge`j'
        }
        keep if n > 0
        gen double mark = total / n
        gen ride = "`y'_" + show_id + "_" + class_id + "_" + control_id
        normname rk rider
        normname x line
        gen double ds = date(substr(show_start, 1, 10), "YMD")
        gen double p10 = round(10 * real(subinstr(official_total, "%", "", .)))
        gen byte lv = 2 * (level == "2nd") + 3 * (level == "3rd") + 4 * (level == "4th") + 5 * (level == "PSG") + 6 * (level == "Int") + 8 * (level == "GP")
        keep ride rk lv ds p10 mark x
        * ---- what the line is about (the first match counts)
        gen kind = ""
        replace kind = "submission" if ustrregexm(x, "^submission")
        replace kind = "aids" if kind == "" & ustrregexm(x, "^rider's (use|correct)")
        replace kind = "seat" if kind == "" & ustrregexm(x, "^rider's position")
        replace kind = "gaits" if kind == "" & ustrregexm(x, "^gaits")
        replace kind = "-" if kind == "" & ustrregexm(x, "^errors|gaits|impulsion|submission|rider|harmony|choreo|music|rhythm|interpre|degree")
        gen byte nat = lv <= 4
        replace kind = "simple changes"       if kind == "" & lv == 2 & ustrregexm(x, "simple change")
        replace kind = "series changes"       if kind == "" & inlist(lv, 3, 4) & ustrregexm(x, "chang") & ustrregexm(x, "every|three (?:single )?flying|3 flying")
        replace kind = "flying changes"       if kind == "" & inlist(lv, 3, 4) & ustrregexm(x, "change of lead|flying change") & !ustrregexm(x, "no change")
        replace kind = "canter pirouettes"    if kind == "" & lv == 4 & ustrregexm(x, "working (?:half-)?pirouette")
        replace kind = "turns on the haunches" if kind == "" & nat & ustrregexm(x, "turn on haunch|pirouette|piroutte")
        replace kind = "half-passes"          if kind == "" & nat & ustrregexm(x, "half.?pass")
        replace kind = "travers"              if kind == "" & nat & ustrregexm(x, "travers")
        replace kind = "renvers"              if kind == "" & nat & ustrregexm(x, "renvers")
        replace kind = "shoulder-in"          if kind == "" & nat & ustrregexm(x, "shoulder")
        replace kind = "counter canter"       if kind == "" & nat & ustrregexm(x, "counter canter")
        replace kind = "extended trot"        if kind == "" & nat & ustrregexm(x, "extended trot")
        replace kind = "extended canter"      if kind == "" & nat & ustrregexm(x, "extended canter")
        replace kind = "medium trot"          if kind == "" & nat & ustrregexm(x, "medium trot")
        replace kind = "medium canter"        if kind == "" & nat & ustrregexm(x, "medium canter")
        replace kind = "extended walk"        if kind == "" & nat & ustrregexm(x, "extended walk")
        replace kind = "collected walk"       if kind == "" & nat & ustrregexm(x, "collected walk")
        replace kind = "rein back"            if kind == "" & nat & ustrregexm(x, "rein.?back")
        replace kind = "halts"                if kind == "" & nat & ustrregexm(x, "halt")
        replace kind = "" if kind == "-"
        * ---- the harder movements, Third Level and up
        gen nk = ""
        replace nk = "single changes"    if lv == 3 & ustrregexm(x, "change of lead|flying cha") & !ustrregexm(x, "no change")
        replace nk = "series changes"    if inlist(lv, 4, 5) & ustrregexm(x, "every") & ustrregexm(x, "chang")
        replace nk = "canter pirouettes" if nk == "" & lv == 4 & ustrregexm(x, "working (?:half-)?pirouette")
        replace nk = "canter pirouettes" if nk == "" & lv == 5 & ustrregexm(x, "pirouette") & ustrregexm(x, "m&x|h&x|h & x|m & x|proceed to x")
        replace nk = "canter pirouettes" if nk == "" & lv == 6 & ustrregexm(x, "pirouette")
        replace nk = "two-tempis"        if nk == "" & lv >= 6 & ustrregexm(x, "every 2nd|every second")
        replace nk = "one-tempis"        if nk == "" & lv >= 6 & ustrregexm(x, "every stride")
        replace nk = "piaffe"            if nk == "" & lv >= 6 & ustrregexm(x, "piaffe") & !ustrregexm(x, "transition")
        replace nk = "passage"           if nk == "" & lv >= 6 & ustrregexm(x, "passage") & !ustrregexm(x, "piaffe|half-pass")
        keep if kind != "" | nk != ""
        keep ride rk lv ds p10 mark kind nk
        save "`saving'", replace
    }
end
tempfile sheets one rides
forvalues y = 2019/2026 {
    readsheets `y' "`one'"
    if `y' > 2019 quietly append using `sheets'
    quietly save `sheets', replace
}
quietly {
    compress
    save "$data/part6_sheets.dta", replace
    keep ride rk lv ds p10
    bysort ride: keep if _n == 1
    save `rides'
}
* findsheet: tests in memory (rk lv dt pct and id) to pairs of id and ride, one to one
capture program drop findsheet
program define findsheet
    args rides
    quietly {
        gen double p10 = round(10 * pct)
        joinby rk lv p10 using "`rides'"
        gen double gap = dt - ds
        keep if inrange(gap, -3, 7)
        replace gap = abs(gap)
        bysort id (gap ride): keep if _n == 1
        bysort ride (gap id): keep if _n == 1
        drop p10 ds gap
    }
end

/*----------------------------------------------------------------------------
  6C  Marks on the sheets of the last five tests at the old level
        submission   average submission mark
        ridermark    average of the marks for the seat and the use of the aids
        gaits        average gaits mark
        newmoves, hard  each kind of movement is put on the same scale within the
                     level first (mean 0, sd 1), then averaged
          newmoves  the movements that are new at the old level. Second: simple
                    changes, turns on the haunches, shoulder-in, travers, counter
                    canter, rein back, medium trot and canter. Third: flying changes,
                    half-passes, renvers, extended walk, trot and canter. Fourth:
                    changes in a series, canter pirouettes, collected walk
          hard      the hardest of those. Second: simple changes and turns on the
                    haunches; Third: flying changes and half-passes; Fourth: changes
                    in a series and canter pirouettes
      Kept: riders with all of these marks, so every measure sees the same riders.
----------------------------------------------------------------------------*/
tempfile five coll
quietly {
    use `old5', clear
    gen double lv = L
    gen long id = _n
    findsheet `rides'
    keep move L ride
    save `five'
    * the collective marks
    joinby ride using "$data/part6_sheets.dta"
    keep if inlist(kind, "submission", "aids", "seat", "gaits")
    collapse (mean) mark, by(move ride kind)
    foreach k in submission aids seat gaits {
        gen double m_`k' = mark if kind == "`k'"
    }
    collapse (mean) submission = m_submission aids = m_aids seat = m_seat gaits = m_gaits, by(move)
    gen double ridermark = (aids + seat) / 2
    keep if !missing(submission, ridermark, gaits)
    keep move submission ridermark gaits
    save `coll'
    * the movements
    use `five', clear
    joinby ride using "$data/part6_sheets.dta"
    keep if kind != "" & !inlist(kind, "submission", "aids", "seat", "gaits")
    collapse (mean) mark, by(move L kind)
    bysort L kind: egen double mn = mean(mark)
    bysort L kind: egen double sd = sd(mark)
    gen double z = (mark - mn) / sd
    gen byte ishard = (L == 2 & inlist(kind, "simple changes", "turns on the haunches")) | ///
        (L == 3 & inlist(kind, "flying changes", "half-passes")) | (L == 4 & inlist(kind, "series changes", "canter pirouettes"))
    gen byte isnew = ishard | (L == 2 & inlist(kind, "shoulder-in", "travers", "medium trot", "medium canter", "counter canter", "rein back")) | ///
        (L == 3 & inlist(kind, "renvers", "extended trot", "extended canter", "extended walk")) | (L == 4 & kind == "collected walk")
    gen double zn = z if isnew
    gen double zh = z if ishard
    collapse (mean) hard = zh newmoves = zn (count) nh = zh, by(move)
    keep if nh == 2
    drop nh
    merge 1:1 move using `coll', keep(match) nogen
    merge 1:1 move using "$data/part6_moves.dta", keep(match) nogen
    foreach v in ridermark submission gaits hard newmoves {
        replace `v' = round(`v', .00000001)      // so equal marks count as ties
    }
    save "$data/part6_measured.dta", replace
}
quietly count
local n = r(N)
quietly count if mer
local m = r(N)
quietly count if bad == 100
local b = r(N)
display as text "RESULT  moves up with score sheets: " as result `n' as text ", had the MER: " as result `m' as text ", did not: " as result `n' - `m' as text ", bad starts: " as result `b'
quietly summarize bad if !mer
display as text "RESULT  riders without the MER who did not have a bad start: " as result %5.1f 100 - r(mean) as text "%"
* Expect:
*   moves up with score sheets: 2024, had the MER: 730, did not: 1294, bad starts: 137
*   riders without the MER who did not have a bad start: 91.0%

/*----------------------------------------------------------------------------
  6D  Eleven measures, all picking the same number of riders
      Within each level, each measure picks its top riders, as many as had the
      MER there. Riders who tie for the last places share them (weight w).
        good starts   share of the riders picked who had a good start
        bad starts    share of all bad starts among the riders NOT picked (flagged)
      Ranges: whole riders drawn again, $REPS times (this takes a few minutes).
      A measure is clearly better than the MER when the range of the DIFFERENCE
      is above zero, even if the two ranges overlap.
----------------------------------------------------------------------------*/
global WAYS "med med3 ridermark low5 newmoves best submission hard mer gaits n_old"
capture program drop tenways
program define tenways
    quietly {
        bysort L: egen double spots = total(mer)
        gen double wbad = 0
        gen double w = 0
        summarize bad
        local nb = r(mean)
        local i 0
        foreach v in $WAYS {
            local ++i
            gen double neg = -`v'
            bysort L neg: gen long tie = _N
            bysort L (neg): gen long place = _n
            bysort L neg: egen long lead = min(place)
            replace w = min(1, max(0, (spots - lead + 1) / tie))
            replace wbad = w * bad
            gen double wgood = w * good
            summarize wgood
            local g = r(mean)
            summarize w
            global G`i' = `g' / r(mean)
            summarize wbad
            global B`i' = 100 * (1 - r(mean) / `nb')
            drop neg tie place lead wgood
        }
        drop spots w wbad
    }
end
* picking at random: every rider at a level has the same chance
preserve
quietly {
    bysort L: egen double w = mean(mer)
    gen double wgood = w * good
    gen double wbad  = w * bad
    summarize wgood
    local g = r(mean)
    summarize w
    global RG = `g' / r(mean)
    summarize wbad
    local g = r(mean)
    summarize bad
    global RB = 100 * (1 - `g' / r(mean))
}
restore
display as text "RESULT  picked at random: good start " as result %5.1f $RG as text "%, bad starts flagged " as result %5.1f $RB as text "%"
* Expect: 61.9, 64.1
tenways
forvalues i = 1/11 {
    local g`i' = ${G`i'}
    local b`i' = ${B`i'}
}
tempname pd
quietly {
    postfile `pd' double(g1 g2 g3 g4 g5 g6 g7 g8 g9 g10 g11 b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11) using "$data/part6_draws.dta", replace
    preserve
    keep rider L good bad $WAYS
    tempfile few
    save `few'
    forvalues i = 1/$REPS {
        use `few', clear
        bsample, cluster(rider)
        tenways
        post `pd' ($G1) ($G2) ($G3) ($G4) ($G5) ($G6) ($G7) ($G8) ($G9) ($G10) ($G11) ($B1) ($B2) ($B3) ($B4) ($B5) ($B6) ($B7) ($B8) ($B9) ($B10) ($B11)
    }
    postclose `pd'
    restore
}
use "$data/part6_draws.dta", clear
tempname pm
quietly postfile `pm' str30 lab double(order good glo ghi gd gdlo gdhi bad blo bhi bd bdlo bdhi) using "$data/part6_measures.dta", replace
local i 0
foreach n in "Median, last five tests" "Median, last three tests" "Rider marks" "Worst of last five tests" "New movements" "Best score" "Submission mark" "Hardest movements" "The MER" "Gaits mark" "Number of tests" {
    local ++i
    foreach k in g b {
        quietly {
            _pctile `k'`i', percentiles(2.5 97.5)
            local `k'lo = r(r1)
            local `k'hi = r(r2)
            gen double gap = `k'`i' - `k'9       // 9 = the MER
            _pctile gap, percentiles(2.5 97.5)
            local `k'dlo = r(r1)
            local `k'dhi = r(r2)
            drop gap
        }
        local `k'd = ``k'`i'' - ``k'9'
    }
    quietly post `pm' ("`n'") (`i') (`g`i'') (`glo') (`ghi') (`gd') (`gdlo') (`gdhi') (`b`i'') (`blo') (`bhi') (`bd') (`bdlo') (`bdhi')
    display as text "RESULT  `n': good start " as result %5.1f `g`i'' as text "%, bad starts flagged " as result %5.1f `b`i'' as text "%"
    display as text "   range " as result %5.1f `glo' as text " to " as result %5.1f `ghi' as text ", minus the MER " as result %5.1f `gd' as text " (" as result %5.1f `gdlo' as text " to " as result %5.1f `gdhi' ///
        as text ");  range " as result %5.1f `blo' as text " to " as result %5.1f `bhi' as text ", minus the MER " as result %5.1f `bd' as text " (" as result %5.1f `bdlo' as text " to " as result %5.1f `bdhi' as text ")"
}
postclose `pm'
* Expect (the ranges can move by a few tenths with new draws):
*   Median, last five tests: good start 85.1 (82.0 to 87.5, minus the MER 4.1 to 9.4)
*   bad starts flagged 92.0 (87.2 to 96.4, minus the MER 1.4 to 12.3)
*   Median, last three tests: good start 83.4 (80.5 to 86.2, minus the MER 2.6 to 8.1)
*   bad starts flagged 92.0 (87.2 to 96.4, minus the MER 1.1 to 12.1)
*   Rider marks: good start 82.3 (79.3 to 85.2, minus the MER 1.1 to 7.1)
*   bad starts flagged 89.8 (84.1 to 94.4, minus the MER -1.8 to 10.5)
*   Worst of last five tests: good start 82.2 (79.2 to 85.4, minus the MER 1.1 to 7.2)
*   bad starts flagged 89.7 (84.0 to 94.5, minus the MER -1.8 to 9.6)
*   New movements: good start 82.2 (79.4 to 85.3, minus the MER 1.4 to 7.1)
*   bad starts flagged 92.0 (87.6 to 96.8, minus the MER 1.5 to 13.1)
*   Best score: good start 81.9 (79.0 to 84.6, minus the MER 1.1 to 6.5)
*   bad starts flagged 86.9 (81.0 to 92.4, minus the MER -4.2 to 7.3)
*   Submission mark: good start 79.6 (76.4 to 82.6, minus the MER -1.7 to 4.5)
*   bad starts flagged 90.6 (85.5 to 95.1, minus the MER -0.9 to 11.3)
*   Hardest movements: good start 78.4 (75.2 to 81.3, minus the MER -3.0 to 3.2)
*   bad starts flagged 86.9 (81.0 to 92.5, minus the MER -4.3 to 7.8)
*   The MER: good start 78.1 (74.9 to 81.2)
*   bad starts flagged 85.4 (79.3 to 91.0)
*   Gaits mark: good start 75.6 (72.5 to 78.5, minus the MER -5.5 to 0.5)
*   bad starts flagged 83.1 (77.1 to 88.6, minus the MER -9.6 to 4.8)
*   Number of tests: good start 60.0 (56.1 to 63.6, minus the MER -21.6 to -14.8)
*   bad starts flagged 57.1 (49.0 to 65.4, minus the MER -37.1 to -19.1)

* the cutoffs: the lowest value that made it into the picks, at each level, and
* the 730th highest value when all levels are put together
use "$data/part6_measured.dta", clear
quietly count if mer
local all = r(N)
foreach v in med med3 ridermark low5 best {
    preserve
    quietly gen double neg = -`v'
    sort neg
    local c = `v'[`all']
    restore
    forvalues L = 2/4 {
        preserve
        quietly {
            keep if L == `L'
            count if mer
            local k = r(N)
            gen double neg = -`v'
            sort neg
            local c`L' = `v'[`k']
        }
        restore
    }
    display as text "RESULT  cutoff, `v': all levels together " as result %6.2f `c' as text "; moving up from Second " as result %6.2f `c2' as text ", Third " as result %6.2f `c3' as text ", Fourth " as result %6.2f `c4'
}
* Expect:
*   cutoff, med: all levels together 63.69; moving up from Second 63.93, Third 63.62, Fourth 63.33
*   cutoff, med3: all levels together 63.89; moving up from Second 63.96, Third 63.88, Fourth 63.75
*   cutoff, ridermark: all levels together 6.65; moving up from Second 6.67, Third 6.62, Fourth 6.66
*   cutoff, low5: all levels together 60.62; moving up from Second 60.95, Third 60.54, Fourth 60.13
*   cutoff, best: all levels together 67.19; moving up from Second 67.38, Third 67.11, Fourth 66.92

/*----------------------------------------------------------------------------
  6E  Harder movements at a new level: share of marks under 5
      Riders new to Third, Fourth, PSG, I-1, and I-2 or Grand Prix since 2019,
      with three or more tests at the level below, first three tests at the new
      level, with and without the MER from the level just below (I-1 for both
      I-2 and Grand Prix), scores of the eight years before the move.
----------------------------------------------------------------------------*/
tempfile base mover merset start newm
quietly {
    use "$data/shows.dta", clear
    keep if !fs & !missing(lvn)
    drop if ustrregexm(rk, "[0-9]|&|/|\btba\b|\btbd\b|unknown")
    keep rk dt lvn pct seq mertest panel solo
    gen byte u = min(lvn, 7)                     // 7 = I-2 or Grand Prix
    save `base'
    forvalues U = 3/7 {
        use `base', clear
        gen double du = dt if u == `U'
        gen double dh = dt if u > `U'
        bysort rk: egen double t0 = min(du)
        bysort rk: egen double th = min(dh)
        keep if t0 >= mdy(1, 1, 2019) & !missing(t0) & (missing(th) | th > t0)
        gen byte old = u == `U' - 1 & dt < t0
        if `U' == 7 replace old = inlist(u, 5, 6) & dt < t0
        gen byte new = u == `U'
        keep if old | new
        bysort rk: egen n_old = total(old)
        keep if n_old >= 3
        save `start', replace
        * who had the MER
        eightback d8 t0
        keep if u == `U' - 1 & mertest & pct >= 63 & dt < t0 & dt >= d8
        keep rk panel solo
        tally rk
        keep rk mer
        save `merset', replace
        use `start', clear
        merge m:1 rk using `merset', keep(master match) nogen
        replace mer = 0 if missing(mer)
        gen long back = -seq
        bysort rk old (back): gen r = _n
        bysort rk new (seq): gen q = _n
        gen double x5 = pct if old & r <= 5
        bysort rk: egen double med = median(x5)
        keep if new & q <= 3
        keep rk dt lvn pct med mer
        gen byte U = `U'
        if `U' > 3 append using `mover'
        save `mover', replace
    }
    egen long rider = group(rk)
    gen double lv = cond(lvn == 7, 6, lvn)       // the sheets call I-1 and I-2 both "Int"
    gen long id = _n
    findsheet `rides'
    keep ride U med mer rider
    joinby ride using "$data/part6_sheets.dta"
    keep if nk != ""
    gen double low = 100 * (mark < 5)
    save `newm'
}
tempname pn
quietly postfile `pn' str30 lab double(order nomer hasmer lo hi) using "$data/part6_new.dta", replace
local i 0
foreach w in "3|single changes|Flying changes, Third" "4|canter pirouettes|Canter pirouettes, Fourth" "7|piaffe|Piaffe, I-2 and Grand Prix" "7|passage|Passage, I-2 and Grand Prix" ///
    "4|series changes|Changes in a series, Fourth" "5|series changes|Changes in a series, PSG" "5|canter pirouettes|Canter pirouettes, PSG" ///
    "6|two-tempis|Two-tempis, I-1" "6|canter pirouettes|Canter pirouettes, I-1" "7|one-tempis|One-tempis, I-2 and Grand Prix" {
    local ++i
    local U = substr("`w'", 1, 1)
    local z = substr("`w'", 3, .)
    local k = substr("`z'", 1, strpos("`z'", "|") - 1)
    local n = substr("`z'", strpos("`z'", "|") + 1, .)
    quietly {
        preserve
        keep if U == `U' & nk == "`k'"
        regress low mer, vce(cluster rider)
        local a = _b[_cons]
        local b = _b[_cons] + _b[mer]
        local l = -_b[mer] - 1.96 * _se[mer]
        local h = -_b[mer] + 1.96 * _se[mer]
        restore
        post `pn' ("`n'") (`i') (`a') (`b') (`l') (`h')
    }
    display as text "RESULT  `n': without the MER " as result %3.0f `a' as text "%, with the MER " as result %3.0f `b' as text "%  (difference " as result %4.1f `l' as text " to " as result %4.1f `h' as text ")"
}
postclose `pn'
* Expect:
*   Flying changes, Third: without the MER 42%, with the MER 45% (difference -7.5 to 1.4)
*   Canter pirouettes, Fourth: without the MER 21%, with the MER 16% (difference -2.0 to 11.8)
*   Piaffe, I-2 and Grand Prix: without the MER 20%, with the MER 17% (difference -2.7 to 8.9)
*   Passage, I-2 and Grand Prix: without the MER 9%, with the MER 4% (difference 1.3 to 7.4)
*   Changes in a series, Fourth: without the MER 43%, with the MER 33% (difference 1.5 to 18.4)
*   Changes in a series, PSG: without the MER 57%, with the MER 40% (difference 11.0 to 23.2)
*   Canter pirouettes, PSG: without the MER 28%, with the MER 20% (difference 3.6 to 12.2)
*   Two-tempis, I-1: without the MER 47%, with the MER 32% (difference 6.8 to 22.4)
*   Canter pirouettes, I-1: without the MER 27%, with the MER 18% (difference 4.1 to 14.1)
*   One-tempis, I-2 and Grand Prix: without the MER 64%, with the MER 55% (difference -0.5 to 18.3)
* the median has the same blind spot
quietly {
    summarize low if U == 3 & nk == "single changes" & med >= 62
    local a = r(mean)
    summarize low if U == 3 & nk == "single changes" & med < 62
}
display as text "RESULT  flying changes under 5 at Third: median of 62 or higher " as result %5.1f `a' as text "%, everyone else " as result %5.1f r(mean) as text "%"
* Expect: 41.1, 44.0

/*----------------------------------------------------------------------------
  6F  Charts
----------------------------------------------------------------------------*/
if $CHARTS {
    use "$data/part6_measures.dta", clear
    quietly {
        gen y = -order
        local yl ""
        forvalues i = 1/11 {
            local t = lab[`i']
            local yl `"`yl' -`i' "`t'""'
        }
        local mg = good[9]
        local mb = bad[9]
        * 1 clearly better than the MER, -1 clearly worse, 0 not clearly different, 2 the MER
        gen byte gs = cond(order == 9, 2, cond(gdlo > 0, 1, cond(gdhi < 0, -1, 0)))
        gen byte bs = cond(order == 9, 2, cond(bdlo > 0, 1, cond(bdhi < 0, -1, 0)))
        gen str5 gt = string(good, "%3.0f") + "%"
        gen str5 bt = string(bad, "%3.0f") + "%"
    }
    capture noisily twoway (rspike glo ghi y if gs == 1, horizontal lcolor("$GREEN") lwidth(thick)) (rspike glo ghi y if gs == 0, horizontal lcolor("$GREY") lwidth(thick)) ///
        (rspike glo ghi y if gs == -1, horizontal lcolor("$RUST") lwidth(thick)) (rspike glo ghi y if gs == 2, horizontal lcolor("$INK") lwidth(thick)) ///
        (scatter y good if gs == 1, mcolor("$GREEN") msize(large) mlabel(gt) mlabposition(12) mlabcolor("$GREEN")) (scatter y good if gs == 0, mcolor("$GREY") msize(large) mlabel(gt) mlabposition(12) mlabcolor("$GREY")) ///
        (scatter y good if gs == -1, mcolor("$RUST") msize(large) mlabel(gt) mlabposition(12) mlabcolor("$RUST")) (scatter y good if gs == 2, mcolor("$INK") msize(large) mlabel(gt) mlabposition(12) mlabcolor("$INK")), ///
        xline(`mg', lcolor("$INK") lpattern(dash)) xline($RG, lcolor("$GREY") lpattern(dot)) ylabel(`yl', angle(0) nogrid) ytitle("") xlabel(50(10)100) legend(off) ///
        title("Good start: 60% or higher", size(medium) color("$INK")) xtitle("Share of riders picked who had a good start (%)") name(p6g, replace) graphregion(color("$BG"))
    capture noisily twoway (rspike blo bhi y if bs == 1, horizontal lcolor("$GREEN") lwidth(thick)) (rspike blo bhi y if bs == 0, horizontal lcolor("$GREY") lwidth(thick)) ///
        (rspike blo bhi y if bs == -1, horizontal lcolor("$RUST") lwidth(thick)) (rspike blo bhi y if bs == 2, horizontal lcolor("$INK") lwidth(thick)) ///
        (scatter y bad if bs == 1, mcolor("$GREEN") msize(large) mlabel(bt) mlabposition(12) mlabcolor("$GREEN")) (scatter y bad if bs == 0, mcolor("$GREY") msize(large) mlabel(bt) mlabposition(12) mlabcolor("$GREY")) ///
        (scatter y bad if bs == -1, mcolor("$RUST") msize(large) mlabel(bt) mlabposition(12) mlabcolor("$RUST")) (scatter y bad if bs == 2, mcolor("$INK") msize(large) mlabel(bt) mlabposition(12) mlabcolor("$INK")), ///
        xline(`mb', lcolor("$INK") lpattern(dash)) xline($RB, lcolor("$GREY") lpattern(dot)) ylabel(`yl', angle(0) nogrid) ytitle("") xlabel(50(10)100) legend(off) ///
        title("Bad start: under 55%", size(medium) color("$INK")) xtitle("Share of bad starts flagged (%)") name(p6b, replace) graphregion(color("$BG"))
    capture noisily graph combine p6g p6b, cols(2) graphregion(color("$BG")) xsize(16) ysize(9) ///
        title("Your median beats the MER for good and bad starts", color("$INK") pos(11) span) ///
        note("Green: the 95% range of the gap with the MER (dashed line) is above zero. Gray: it includes zero. Rust: below zero. Dotted line: picked at random." "New movements: new at the old level. Hardest movements: the hardest of those, such as flying changes at Third.", size(small) span)
    capture noisily savechart part6_1_good_and_bad_starts
    use "$data/part6_new.dta", clear
    quietly {
        gen double y = -order - (order > 4)
        local yl ""
        forvalues i = 1/10 {
            local t = lab[`i']
            local v = y[`i']
            local yl `"`yl' `v' "`t'""'
        }
    }
    capture noisily twoway (rspike hasmer nomer y, horizontal lcolor("$GREY%50") lwidth(thick)) ///
        (scatter y nomer, mcolor("$RUST") msize(large)) (scatter y hasmer, mcolor("$GREEN") msize(large)), ///
        ylabel(`yl', angle(0) nogrid) ytitle("") xlabel(0(20)80)                           ///
        legend(order(2 "Didn't have the MER" 3 "Had the MER") rows(1) pos(6) region(color("$BG"))) ///
        title("The MER says little about brand new movements", color("$INK") pos(11) span) ///
        xtitle("Share of marks under 5 on the first three tests (%)") note("Top four: brand new at the level. The rest: a harder version of something shown before.", size(small) span) $OPT
    capture noisily savechart part6_2_new_movements
}

capture graph drop _all
log close
