/******************************************************************************
  DATA DRIVEN DRESSAGE: THE FREESTYLE BAR (REPLICATION FILE)
  One do-file for the whole series, numbers and graphs:
    Part 0  Build the data (once, from the raw files)
    Part 1  The rule barely changed freestyle scores       sections 1A-1D
    Part 2  Riders didn't stop doing freestyles            sections 2A-2C
    Part 3  The rule held back riders just under it        sections 3A-3B
    Part 4  Riders and levels                              sections 4A-4C
    Part 5  FEI freestyles: the US and Europe              sections 5A-5D
    Part 6  The FEI's 65% bar in 2023                      sections 6A-6E
    Part 7  Look up your own group (interactive page)      sections 7A-7E
  The posts on USEF's MER numbers have their own do-file.

  ABOUT THIS CODE
      All analyses are independent and not affiliated with or endorsed by the
      FEI, USDF or USEF. Results are reported only in aggregate. The do-file is
      shared so readers can see exactly how each number was calculated. File
      paths are placeholders, and the raw data files are not included. The data
      are still being collected and cleaned, so numbers may change slightly.

  THE RULES
      Training to Fourth Level: since December 1, 2018 a pair needs a 63% on the
      highest test of the level, or on any test of a higher level, to ride a
      freestyle (60% before). FEI levels at US national shows: 63% from
      December 1, 2018 to November 30, 2019 only. FEI at CDI4* and CDI5*: 65%
      in the Grand Prix to ride the Special or the freestyle, in 2023 only.

  HOW TO RUN
      Set global root (and outroot, if different) below and run the file.
      It runs on its own from the raw files. Stata 16 or newer.
      The numbers are printed on lines that start with "RESULT".
      "Expect" lines are the numbers this code gives on the raw files.
      A star after a number: ** the 95% range leaves out zero, * the 90% range does.
      The ranges of the low scores (1C, 5B, 6D, 6E, 7D) come from resampling riders,
      which is the slow step (hours): set global REPS to 0 to skip it (then those
      ranges and stars are missing).

  FOLDERS
      In raw:
        shows/   sourceB_YYYY.csv (2014-2026)
                 sourceA_2015.csv, ... through ... sourceA_2026.csv
        international/   international results (Parts 5 and 6)
                 classes.csv, shows.csv, rides.csv, show_calendar.csv
      In outroot:
        output/freestylebar/   this do-file's own folder: data/ figures/ logs/

  DEFINITIONS
    Year      rule years run from December to November: December 2018 = 2019
    Pair      one horse and one rider; it counts once in each year
    Levels    0 Training, 1 First, 2 Second, 3 Third, 4 Fourth, 5 PSG,
              6 Intermediate I, 7 Intermediate II, 8 Grand Prix
    Level of a freestyle   from the test or class name; if it isn't listed, the
              highest level the pair rode at that show, or else that year
    Shows     two sets of show results that cover the years before and after the
              rule (src "B" and "A"). A set that starts in 2019 is not used.
    Left out  championship freestyles (they have their own qualifying process)
    Event studies   change since 2018 compared to the other group. 2018 is left
              out by hand, and the file stops if any other year drops out.
    Ranges    95%: estimate +/- 1.96 standard errors, clustered by rider
******************************************************************************/

clear all
set more off
version 16

* >>> CHANGE THIS LINE to your own folder <<<
global root    "."
global raw     "$root/raw"
global intl    "$raw/international"             // international results
global outroot "."                             // <-- where outputs and logs go
global post    "freestylebar"
global outdir  "$outroot/output/$post"
global data    "$outdir/data"
global figs    "$outdir/figures"
global logs    "$outdir/logs"
foreach d in "$outroot" "$outroot/output" "$outdir" "$data" "$figs" "$logs" {
    capture mkdir "`d'"
}
global CHARTS 1                                // 0 = numbers only, no graphs
global REPS   100                              // resamples for the ranges in 1C, 5B, 6D, 6E and 7D
set seed 20261228

capture log close
log using "$logs/freestyle_bar_series.log", replace text

* stop now, not halfway through, and list every raw file that is missing
local missing 0
foreach f in "rides.csv" "classes.csv" ///
    "shows.csv" "show_calendar.csv" {
    capture confirm file "$intl/`f'"
    if _rc {
        display as error "not found: raw/international/`f'"
        local missing 1
    }
}
capture confirm file "$raw/shows/sourceB_2026.csv"
if _rc {
    display as error "not found: raw/shows/sourceB_2026.csv"
    local missing 1
}
forvalues y = 2014/2025 {
    capture confirm file "$raw/shows/sourceB_`y'.csv"
    if _rc {
        display as error "not found: raw/shows/sourceB_`y'.csv"
        local missing 1
    }
}
forvalues y = 2015/2026 {
    capture confirm file "$raw/shows/sourceA_`y'.csv"
    if _rc {
        display as error "not found: raw/shows/sourceA_`y'.csv"
        local missing 1
    }
}
if `missing' exit 601

/******************************************************************************
  PROGRAMS
******************************************************************************/
* normname: lower case, single spaces
capture program drop normname
program define normname
    args newvar oldvar
    quietly gen `newvar' = ustrlower(ustrtrim(ustrregexra(`oldvar', "\s+", " ")))
end

* readtitle: level (lv) and test number (tn) from a class or test title.
* Reads each different title once and merges the answer back.
capture program drop readtitle
program define readtitle
    args x s
    tempfile t
    quietly {
        preserve
        keep `x'
        duplicates drop
        gen w = ""
        gen double tn`s' = .
        gen byte hit = ustrregexm(`x', "\b(training|first|second|third|fourth)(?: level)?,?\s*(?:-\s*)?(?:test\s*)?([0-9])\b")
        replace w = ustrregexs(1) if ustrregexm(`x', "\b(training|first|second|third|fourth)(?: level)?,?\s*(?:-\s*)?(?:test\s*)?([0-9])\b")
        replace tn`s' = real(ustrregexs(2)) if ustrregexm(`x', "\b(training|first|second|third|fourth)(?: level)?,?\s*(?:-\s*)?(?:test\s*)?([0-9])\b")
        replace w = ustrregexs(1) if !hit & ustrregexm(`x', "(training|first|second|third|fourth) level")
        gen double lv`s' = .
        local k 0
        foreach L in training first second third fourth {
            replace lv`s' = `k' if w == "`L'"
            local ++k
        }
        * FEI levels (youth, para and young horse classes stay out)
        gen byte ok = missing(lv`s') & !ustrregexm(`x', "young rider|junior|children|pony rider|developing|brentina|para|u25|16-25|young horse|intermediate (?:a|b)\b|intermediate i[ -]?[ab]\b|\b[4-7] ?y(?:ea)?r")
        replace lv`s' = 5 if ok & ustrregexm(`x', "prix st|\bpsg\b") & strpos(`x', "special") == 0
        replace lv`s' = 7 if ok & missing(lv`s') & ustrregexm(`x', "intermediate (?:ii|2)\b|inter(?:mediaire)? ii\b")
        replace lv`s' = 6 if ok & missing(lv`s') & ustrregexm(`x', "intermediate (?:i|1)\b|intermediaire (?:i|1)\b|inter(?:mediaire)? i\b")
        replace lv`s' = 8 if ok & missing(lv`s') & strpos(`x', "grand prix") > 0
        keep `x' lv`s' tn`s'
        save `t'
        restore
        merge m:1 `x' using `t', keep(match) nogen
    }
end

* mkev: one 0/1 variable per year for the group `treat', with the base year left out.
*   ev2015 = 1 for that group in 2015, and so on. The list of names is in $EV.
capture program drop mkev
program define mkev
    args treat first last base
    capture drop ev*
    global EV ""
    global BASE `base'
    forvalues y = `first'/`last' {
        if `y' != `base' {
            quietly gen byte ev`y' = `treat' & cy == `y'
            global EV "$EV ev`y'"
        }
    }
end

* mkafter: the same, but one number for all years after the rule together
capture program drop mkafter
program define mkafter
    args treat
    capture drop ev*
    quietly gen byte evafter = `treat' & cy >= 2019
    global EV "evafter"
    global BASE 0
end

* lowscore: the score 9 in 10 rides beat in each group, in between two scores where the
*   10% point falls between them (Stata's own p10 takes one of the two, which matters in small groups)
capture program drop lowscore
program define lowscore
    args newvar groups
    bysort `groups' (pct): gen double `newvar' = pct[1 + floor(.1 * (_N - 1))]
    by `groups': replace `newvar' = `newvar' + (.1 * (_N - 1) - floor(.1 * (_N - 1))) * (pct[2 + floor(.1 * (_N - 1))] - `newvar') if _N > 1
end

* cleanname: names without accents or punctuation, to find the same pair in two sets of results
capture program drop cleanname
program define cleanname
    args newvar oldvar
    quietly {
        gen `newvar' = ustrlower(ustrto(ustrnormalize(`oldvar', "nfkd"), "ascii", 2))
        replace `newvar' = ustrregexra(`newvar', "[^a-z ]", " ")
        replace `newvar' = ustrtrim(ustrregexra(`newvar', " +", " "))
    }
end

* keepone: print one estimate with its 95% range and stars, and save it
*   pct = 1 turns a coefficient in logs into a percent change
*   ** clear at the 5% level, * clear at the 10% level only
capture program drop keepone
program define keepone
    args tag lab y b s pct
    local z = abs(`b' / `s')
    local star = cond(missing(`z'), "", cond(`z' >= 1.96, "**", cond(`z' >= 1.645, "*", "")))
    local lo = `b' - 1.96 * `s'
    local hi = `b' + 1.96 * `s'
    if `pct' {
        foreach v in b lo hi {
            local `v' = 100 * (exp(``v'') - 1)
        }
    }
    post est ("`tag'") ("`lab'") (`y') (`b') (`lo') (`hi') ("`star'")
    local when = cond(`y' > 0, ", " + string(`y', "%4.0f"), cond(strpos("`lab'", " v 20") > 0, "", ", after v before"))
    display as text "RESULT `tag' `lab'`when': " as result %6.2f `b' " (" %6.2f `lo' " to " %6.2f `hi' ")`star'"
end

* postev: save every event study number from the last regression.
*   Stops if a year other than the base year was dropped.
capture program drop postev
program define postev
    args tag lab pct
    foreach v of global EV {
        if missing(_se[`v']) | _se[`v'] == 0 {
            display as error "`v' was dropped from the event study."
            exit 459
        }
        local y 0
        if "`v'" != "evafter" local y = real(substr("`v'", 3, .))
        local b = _b[`v']
        local s = _se[`v']
        keepone "`tag'" "`lab'" `y' `b' `s' `pct'
    }
    if $BASE > 0 post est ("`tag'") ("`lab'") ($BASE) (0) (0) (0) ("")
end

* lowend: quantile regression event study for quantile q (0.1 = the score 9 in 10 beat).
*   fe1 and fe2 are the two sets of groups (level x type x source, and source x year).
*   Riders are resampled $REPS times for the ranges.
*   To save time, scores far from the quantile are moved to the edge of a window around
*   it. A quantile regression only uses which side of the line a score is on, so the
*   answer is exactly the same as long as the lines stay inside the window. The file
*   checks that every time. The window is 8 points each way, or win (last argument):
*   small groups move around more, so they need a wider one.
capture program drop lowend
program define lowend
*   Small groups (Parts 5, 6 and 7) use .1001, not .1: with 90 rides, any score between the
*   9th and the 10th lowest is a correct 10% point, and .1001 always gives the 10th.
    args tag lab q fe1 fe2 win
    local two = "`win'" != "" & "`fe2'" == "cy"           // two groups by year (Part 6)
    if "`win'" == "" local win 8
    local p = 100 * `q'
    tempfile rides draws
    quietly {
        preserve
        keep pct rid `fe1' `fe2' $EV
        egen long pat = group(`fe1' `fe2')
        bysort `fe1': egen double mid = pctile(pct), p(`p')
        gen double lo = mid - `win'
        gen double hi = mid + `win'
        gen double y = max(lo, min(hi, pct))
        drop mid pct
        gen long w = 1
        save `rides'
        capture postclose boot
        postfile boot int r str10 v double b using `draws', replace
    }
    forvalues r = 0/$REPS {
        if `r' > 0 & mod(`r', 25) == 0 display as text "   `lab': resample `r' of $REPS"
        quietly {
            use `rides', clear
            if `r' > 0 bsample, cluster(rid) weight(w)
            collapse (sum) w, by(pat y lo hi `fe1' `fe2' $EV)
            drop if w == 0
            qreg y $EV i.`fe1' i.`fe2' [fweight = w], quantile(`q')
            predict double fit, xb
            count if fit <= lo + .001 | fit >= hi - .001
        }
        if r(N) > 0 {
            display as error "A line left the window (`lab'): make the window in lowend wider."
            exit 459
        }
        foreach v of global EV {
            * a resample can miss every ride of a small group in some year: leave that year out of it
            local b = _b[`v']
            if _b[`v'] == 0 & _se[`v'] == 0 local b .
            if `two' {
                quietly summarize `fe2' if `v' == 1
                if r(N) == 0 local b .
                else {
                    local k = r(min)
                    quietly count if `fe2' == `k' & `v' == 0
                    if r(N) == 0 local b .
                }
            }
            post boot (`r') ("`v'") (`b')
        }
    }
    postclose boot
    foreach v of global EV {
        quietly use `draws', clear
        quietly summarize b if v == "`v'" & r == 0
        local b = r(mean)
        if missing(`b') {
            display as error "`v' was dropped from the event study."
            exit 459
        }
        quietly summarize b if v == "`v'" & r > 0
        local s = r(sd)
        if $REPS < 2 local s .
        local y 0
        if "`v'" != "evafter" local y = real(substr("`v'", 3, .))
        keepone "`tag'" "`lab'" `y' `b' `s' 0
    }
    if $BASE > 0 post est ("`tag'") ("`lab'") ($BASE) (0) (0) (0) ("")
    restore
end

/******************************************************************************
  PART 0   BUILD THE DATA
******************************************************************************/

/*----------------------------------------------------------------------------
  0A  US show results: one row per scored ride, tests and freestyles
----------------------------------------------------------------------------*/
tempfile s1 s2
* ---- first source, one file per year
local first 1
forvalues y = 2014/2026 {
    local f "sourceB_`y'.csv"
    quietly import delimited using "$raw/shows/`f'", clear varnames(1) case(lower) ///
        stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
    forvalues i = 1/7 {
        capture confirm variable judge`i'_name
        if _rc quietly gen judge`i'_name = ""
        rename judge`i'_name j`i'
    }
    capture confirm variable class_day
    if _rc quietly gen class_day = show_start
    keep show_id show_start class_day class_name rider horse total_pct j1 j2 j3 j4 j5 j6 j7
    if !`first' quietly append using `s1'
    quietly save `s1', replace
    local first 0
}
quietly {
    gen src  = "B"
    gen show = "B" + show_id + "_" + show_start
    gen double d0 = date(substr(show_start, 1, 10), "YMD")
    gen double d1 = date(substr(class_day, 1, 10), "YMD")
    gen double pct = real(subinstr(total_pct, "%", "", .))
    gen test = ""
    gen division = ""
    keep src show d0 d1 class_name test division rider horse pct j1 j2 j3 j4 j5 j6 j7
    save `s1', replace
}
* ---- second source, one file per year
local first 1
forvalues y = 2015/2026 {
    quietly import delimited using "$raw/shows/sourceA_`y'.csv", clear ///
        varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
    keep show_id show_start date total class_name test division rider horse judge_e judge_h judge_c judge_m judge_b
    if !`first' quietly append using `s2'
    quietly save `s2', replace
    local first 0
}
quietly {
    gen src  = "A"
    gen show = "A" + show_id
    gen double d0 = date(substr(show_start, 1, 10), "YMD")
    gen double d1 = date(substr(date, 1, 10), "YMD")
    gen double pct = real(total)
    rename (judge_e judge_h judge_c judge_m judge_b) (j1 j2 j3 j4 j5)
    gen j6 = ""
    gen j7 = ""
    keep src show d0 d1 class_name test division rider horse pct j1 j2 j3 j4 j5 j6 j7
    append using `s1'
}
* ---- together: names, dates, number of judges
quietly {
    normname rk rider
    normname hk horse
    normname cx class_name
    normname tx test
    gen double dt = cond(d1 >= mdy(1, 1, 2012) & !missing(d1), d1, d0)    // a few class days are blank or say 1900
    format dt %td
    keep if !missing(dt) & rk != "" & inrange(pct, 30, 90)
    gen byte nj = 0
    gen judge1 = ""
    forvalues i = 1/7 {
        replace judge1 = ustrlower(ustrtrim(j`i')) if judge1 == "" & ustrtrim(j`i') != ""
        replace nj = nj + 1 if ustrtrim(j`i') != ""
    }
    drop j1 j2 j3 j4 j5 j6 j7 rider horse class_name test d0 d1
}
* ---- level, test number, freestyle or not
quietly {
    local n 0
    foreach w in one two three four {
        local ++n
        replace cx = ustrregexra(cx, "\btest `w'\b", "test `n'")
    }
    readtitle cx 1
    readtitle tx 2
    local FS "freestyle|musical|\bkur\b|\bmfs\b"
    local NO "pas de|quadrille|no freestyle|non.freestyle|no fs|team|equitation|para\b|grade (?:i|v|1|2|3|4|5)|u25|16-25|for (?:the )?(?:freestyle|kur)"
    gen byte ridden = !missing(lv2)                       // the test actually ridden is listed
    gen byte fst = ustrregexm(tx, "`FS'")
    gen byte fs  = cond(tx != "" & (ridden | fst), fst & !ustrregexm(tx, "`NO'"), ustrregexm(cx, "`FS'") & !ustrregexm(cx, "`NO'"))
    gen byte bad = ustrregexm(cx, "pas de|quadrille|team|equitation|para\b|u25") | ustrregexm(tx, "pas de|quadrille|para\b|place holder")
    gen byte champ = fs & ustrregexm(cx, "championship|finals|\bchamp\b")
    gen double lvn = cond(ridden, lv2, lv1)
    gen double tn  = cond(ridden, tn2, tn1)
    gen byte feiname = ustrregexm(cx, "\bfei\b|\bcdi") | ustrregexm(tx, "\bfei\b")
    * a freestyle class name that lists a range ("first - fourth") gives no level
    replace lvn = . if fs & !ridden & ustrregexm(cx, "(?:tr|train\w*|1st|first|1).{0,10}(?:-|through|thru|to|/).{0,4}(?:4th|fourth|4|fei|gp)|test of choice|\btoc\b|of choice")
    drop if bad
    keep if fs | !missing(lvn)
    gen int cy = year(dt) + (month(dt) == 12)             // rule year: December counts as the next year
    * youth and international classes, left out in Parts 5 and 7
    gen byte other = ustrregexm(cx, "cdi|junior|jr|young|yr\b|pony|children|y/r")
    * division: 1 junior or young rider, 2 amateur, 3 open
    gen dv = ustrlower(division)
    gen byte grp = 0
    replace grp = 3 if ustrregexm(dv, "open|prof|op")
    replace grp = 2 if ustrregexm(dv, "aa|amat")
    replace grp = 1 if ustrregexm(dv, "jr|junior|jy|young|youth")
    * the same ride listed twice: keep one, the row with the most judges
    gen double njr = -nj
    bysort rk dt fs pct hk lvn (tn njr judge1 show cx): keep if _n == 1
    sort rk dt fs lvn tn pct hk njr judge1 show cx, stable
    gen long seq = _n
    * level of a freestyle that isn't in the name: same show, or else same year
    gen byte filled = fs & missing(lvn)
    gen double lt = cond(fs, ., lvn)
    bysort show rk hk: egen double lshow = max(lt)
    bysort cy rk hk: egen double lyear = max(lt)
    replace lvn = cond(!missing(lshow), lshow, lyear) if filled
    gen byte nat = lvn <= 4 & !(fs & feiname & filled)    // Training to Fourth Level
    * numbers instead of names from here on
    egen long rid = group(rk)
    egen long pid = group(rk hk), missing
    egen long sh  = group(show)
    * regular tests at Intermediate I and up, for the earlier scores in 5D (names only in a temporary file)
    preserve
    keep if !fs & lvn >= 6 & !missing(lvn) & inrange(pct, 40, 90)
    cleanname rn rk
    cleanname hn hk
    keep rn hn dt lvn pct
    tempfile feitests
    save `feitests'
    restore
    keep if inrange(cy, 2015, 2026)
    keep src sh dt cy rid pid pct fs champ lvn tn nat other grp seq
    compress
    save "$data/rides.dta", replace
}
quietly count if fs & nat & !champ
display as text "RESULT 0A Training to Fourth freestyles: " as result r(N)
quietly count if !fs & nat
display as text "RESULT 0A Training to Fourth tests: " as result r(N)
* Expect:
*   Training to Fourth freestyles: 21109
*   Training to Fourth tests: 564737

/*----------------------------------------------------------------------------
  0B  One row per pair and year
      test3.dta    Training to Fourth pairs that rode a Test 3: the best score that
                   year on Test 3 of the highest level, and did they ride a freestyle
      allpairs.dta every Training to Fourth pair: did it ride a freestyle that year
----------------------------------------------------------------------------*/
quietly {
    use "$data/rides.dta", clear
    bysort pid cy: egen byte rn = max(fs & nat & !champ)
    keep if !fs
    tempfile tests
    save `tests'
    * division of a pair in a year = the most common one of its tests (ties: junior, amateur, open)
    keep if nat & grp > 0
    collapse (count) n = pct, by(pid cy grp)
    gen double nn = -n
    bysort pid cy (nn grp): keep if _n == 1
    keep pid cy grp
    tempfile div
    save `div'
    save "$data/division.dta", replace                   // used again in 7D
    * pairs on Test 3
    use `tests', clear
    keep if nat & tn == 3
    drop grp
    bysort pid cy: egen double top = max(lvn)
    keep if lvn == top
    bysort pid cy: egen double best = max(pct)
    bysort pid cy (seq): keep if _n == 1
    merge m:1 pid cy using `div', keep(master match) nogen
    gen double rode = 100 * rn
    gen byte band = 1 + (best >= 60) + (best >= 63) + (best >= 65) + (best >= 68)
    gen byte after = cy >= 2019
    keep pid rid cy src lvn best band rode after grp
    save "$data/test3.dta", replace
    * all pairs
    use `tests', clear
    keep if nat
    bysort pid cy: egen double top = max(lvn)
    bysort pid cy (seq): keep if _n == 1
    gen byte rode = rn
    keep pid rid cy src top rode
    save "$data/allpairs.dta", replace
}
use "$data/test3.dta", clear
quietly count
display as text "RESULT 0B pairs on Test 3 (pair x year): " as result r(N)
* Expect:
*   pairs on Test 3 (pair x year): 85054

/*----------------------------------------------------------------------------
  0C  International shows (Parts 5 and 6)
----------------------------------------------------------------------------*/
* ---- the country and star level of each show, from the FEI calendar
quietly import delimited using "$intl/show_calendar.csv", clear ///
    varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
quietly {
    keep if page_ids != ""
    gen stars = ""
    forvalues k = 1/5 {
        replace stars = stars + "`k'" if ustrregexm(events, "CDIO?`k'\*")
    }
    keep page_ids nf stars
    split page_ids, parse(";") generate(pp)
    drop page_ids
    gen long row = _n
    reshape long pp, i(row) j(k)
    gen long page = real(pp)
    drop if missing(page)
    keep page nf stars
    tempfile cal
    save `cal'
}
quietly import delimited using "$intl/classes.csv", clear ///
    varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
quietly {
    keep class_num class_name level
    tempfile cls
    save `cls'
}
quietly import delimited using "$intl/shows.csv", clear ///
    varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
quietly {
    keep page_id year post_date show_type us_show
    tempfile shw
    save `shw'
}
quietly import delimited using "$intl/rides.csv", clear ///
    varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
quietly {
    keep page_id class_num rider_id horse_id score rider horse
    merge m:1 class_num using `cls', keep(match) nogen
    merge m:1 page_id using `shw', keep(match) nogen
    gen long page = real(page_id)
    merge m:1 page using `cal', keep(master match) nogen
    gen double pct = real(score)
    keep if inrange(pct, 40, 100)
    gen int yr = real(year)
    gen double pd = date(substr(post_date, 1, 10), "YMD")
    gen int cy = year(pd) + (month(pd) == 12)
    gen nm = ustrlower(class_name)
    * a freestyle = the class NAME says Kur, freestyle or to music, and "for" doesn't come
    * before it ("Grand Prix for Kur" is the regular test that qualifies for the freestyle)
    gen before = ""
    gen byte fs = ustrregexm(nm, "^(.*?)(?:k[u\u00fc]r\b|freestyle|to music|musical|\bgp ?fs\b|\bmfs\b)")
    replace before = ustrregexs(1) if ustrregexm(nm, "^(.*?)(?:k[u\u00fc]r\b|freestyle|to music|musical|\bgp ?fs\b|\bmfs\b)")
    replace fs = 0 if ustrregexm(before, "\bfor\b")
    * a number for each pair by name (prk), the same one in the US results and here, and every
    * regular test at Intermediate I and up with its date: feitests.dta, for the earlier scores in 5D
    cleanname rn rider
    cleanname hn horse
    tempfile rides names
    save `rides'
    gen double lvn = cond(inlist(level, "grand_prix", "gp_special"), 8, cond(level == "inter_ii", 7, cond(level == "inter_i", 6, .)))
    keep if !fs & !missing(lvn)
    rename pd dt
    keep rn hn dt lvn pct
    append using `feitests'
    keep if rn != "" & hn != ""
    save `feitests', replace
    keep rn hn
    duplicates drop
    sort rn hn
    gen long prk = _n
    save `names'
    use `feitests', clear
    merge m:1 rn hn using `names', keep(match) nogen
    keep prk dt lvn pct
    save "$data/feitests.dta", replace
    use `rides', clear
    merge m:1 rn hn using `names', keep(master match) nogen
    drop rn hn rider horse
    rename pd dt
    keep if show_type == "cdi"
    egen long pid = group(rider_id horse_id), missing
    gen byte noid = rider_id == "" | horse_id == ""       // can't tell which pair this is
    egen long rid = group(rider_id)
    replace rid = 10000000 + _n if missing(rid)           // no rider id: a group of its own
    gen byte us = us_show == "1"
    gen byte eu = 0                                       // held in Europe
    foreach c in GER NED BEL FRA GBR DEN SWE NOR FIN ESP POR ITA AUT SUI POL CZE SVK HUN SLO CRO ROU BUL GRE LUX IRL EST LAT LTU RUS BLR UKR SRB LIE MON ISL TUR CYP MDA MLT BIH MKD {
        replace eu = 1 if nf == "`c'"
    }
    keep page class_num class_name nm level nf stars us eu pct yr cy dt fs pid rid noid prk
    save "$data/international.dta", replace
}
quietly count
display as text "RESULT 0C international rides: " as result r(N)
* Expect:
*   international rides: 241918

* every event study number goes into one file (tag = section)
capture postclose est
postfile est str4 tag str40 lab int y double(b lo hi) str2 star using "$data/estimates.dta", replace

/******************************************************************************
  PART 1   THE RULE BARELY CHANGED FREESTYLE SCORES
******************************************************************************/

/*----------------------------------------------------------------------------
  1A  Scores before and after the rule
----------------------------------------------------------------------------*/
use "$data/rides.dta", clear
quietly {
    keep if nat & !(fs & champ)
    gen byte after = cy >= 2019
    gen double under60 = 100 * (pct < 60)
    gen double under55 = 100 * (pct < 55)
    gen byte isa = src == "A"
    egen long cell = group(isa lvn fs)                    // level x freestyle or test x source
    egen long sy = group(isa cy)                          // source x year
    save "$data/scores.dta", replace
    collapse (p10) low = pct (mean) avg = pct under60 under55, by(fs after)
}
forvalues i = 1/4 {
    local w = cond(fs[`i'], "freestyles", "regular tests") + cond(after[`i'], ", after", ", before")
    display as text "RESULT 1A `w': 9 in 10 beat " as result %5.1f low[`i'] as text ", average " as result %5.1f avg[`i'] ///
        as text ", under 60% " as result %5.2f under60[`i'] as text ", under 55% " as result %5.2f under55[`i']
}
quietly {
    use "$data/scores.dta", clear
    collapse (p10) low = pct (mean) avg = pct, by(cy fs)
    save "$data/part1_trends.dta", replace
}
* Expect:
*   regular tests, before: 9 in 10 beat 57.5, average 63.8, under 60% 20.41, under 55% 4.15
*   regular tests, after: 9 in 10 beat 57.4, average 63.7, under 60% 20.80, under 55% 4.26
*   freestyles, before: 9 in 10 beat 61.8, average 67.5, under 60% 4.65, under 55% 0.81
*   freestyles, after: 9 in 10 beat 62.4, average 67.6, under 60% 3.62, under 55% 0.48

/*----------------------------------------------------------------------------
  1B  How many freestyles were already ridden by pairs with a recent 63%?
      Recent = in the 12 months before the freestyle, on Test 3 of the same level or
      on any test of a higher level. Pairs with no test in those months are left out.
      (Section 3 of Part 3 uses the same table.)
----------------------------------------------------------------------------*/
quietly {
    use "$data/rides.dta", clear
    keep if !fs
    keep pid dt lvn tn pct
    rename (dt lvn tn pct) (dtq lvq tnq pctq)
    tempfile q
    save `q'
    use "$data/rides.dta", clear
    keep if fs & nat & !champ
    keep pid dt cy lvn pct
    gen long id = _n
    joinby pid using `q'
    gen byte has63 = pctq >= 63 & dtq <= dt & dt - dtq < 365 & (lvq > lvn | (lvq == lvn & tnq == 3))
    gen byte seen  = dtq < dt & dt - dtq < 365
    collapse (max) has63 seen pct cy, by(id)
    keep if seen
    gen byte after = cy >= 2019
    gen double under60 = 100 * (pct < 60)
    gen byte one = 1
    collapse (sum) n = one (mean) avg = pct under60, by(after has63)
}
forvalues i = 1/4 {
    local w = cond(has63[`i'], "with a recent 63", "without a recent 63") + cond(after[`i'], ", after", ", before")
    display as text "RESULT 1B `w': " as result n[`i'] as text " freestyles, average " as result %5.1f avg[`i'] ///
        as text ", under 60% " as result %5.1f under60[`i']
}
display as text "RESULT 1B before the rule, share with a recent 63: " as result %5.1f 100 * n[2] / (n[1] + n[2])
* Expect:
*   without a recent 63, before: 1416 freestyles, average 65.2, under 60% 9.8
*   with a recent 63, before: 4271 freestyles, average 68.4, under 60% 2.6
*   without a recent 63, after: 2473 freestyles, average 65.8, under 60% 7.0
*   with a recent 63, after: 11016 freestyles, average 68.1, under 60% 2.6
*   before the rule, share with a recent 63: 75.1

/*----------------------------------------------------------------------------
  1C  Event study of the low end: the score 9 in 10 freestyles beat (quantile
      regression, 10th percentile), compared to regular tests. Then all years
      after the rule together, and the same for the middle and the top.
----------------------------------------------------------------------------*/
use "$data/scores.dta", clear
mkev fs 2015 2026 2018
lowend 1C "low end" .1 cell sy
mkafter fs
lowend 1C "low end, all years" .1 cell sy
lowend 1C "middle, all years" .5 cell sy
lowend 1C "top, all years" .9 cell sy
* Expect (the estimates; the ranges can move by about a tenth with other resamples):
*   low end, 2015: 0.24 (-0.50 to 0.98)
*   low end, 2016: 0.26 (-0.36 to 0.88)
*   low end, 2017: -0.44 (-1.00 to 0.11)
*   low end, 2019: 0.41 (-0.19 to 1.01)
*   low end, 2020: 0.12 (-0.56 to 0.80)
*   low end, 2021: 0.73 (0.09 to 1.36)**
*   low end, 2022: 0.90 (0.27 to 1.52)**
*   low end, 2023: 0.01 (-0.53 to 0.56)
*   low end, 2024: 0.55 (-0.06 to 1.17)*
*   low end, 2025: 1.12 (0.56 to 1.69)**
*   low end, 2026: 0.54 (-0.09 to 1.17)*
*   low end, all years, after v before: 0.50 (0.19 to 0.81)**
*   middle, all years, after v before: 0.29 (0.04 to 0.55)**
*   top, all years, after v before: -0.37 (-0.75 to 0.02)*

/*----------------------------------------------------------------------------
  1D  The same for the average score (appendix) and for freestyles under 60%
----------------------------------------------------------------------------*/
use "$data/scores.dta", clear
mkev fs 2015 2026 2018
quietly regress pct $EV i.cell i.sy, vce(cluster rid)
postev 1D "average" 0
mkafter fs
foreach o in pct under60 {
    quietly regress `o' $EV i.cell i.sy, vce(cluster rid)
    postev 1D "`o', all years" 0
}
foreach s in B A {
    quietly regress under60 $EV i.cell i.sy if src == "`s'", vce(cluster rid)
    postev 1D "under60, source `s'" 0
}
* Expect:
*   average, 2015: 0.02 (-0.44 to 0.48)
*   average, 2016: 0.18 (-0.29 to 0.65)
*   average, 2017: -0.26 (-0.67 to 0.14)
*   average, 2019: 0.08 (-0.32 to 0.49)
*   average, 2020: -0.18 (-0.67 to 0.30)
*   average, 2021: 0.67 (0.24 to 1.10)**
*   average, 2022: 0.42 (0.00 to 0.84)**
*   average, 2023: -0.46 (-0.89 to -0.04)**
*   average, 2024: 0.01 (-0.41 to 0.43)
*   average, 2025: 0.40 (-0.04 to 0.84)*
*   average, 2026: 0.10 (-0.37 to 0.57)
*   pct, all years, after v before: 0.16 (-0.09 to 0.40)
*   under60, all years, after v before: -0.65 (-1.51 to 0.21)
*   under60, source B, after v before: -3.28 (-5.19 to -1.37)**
*   under60, source A, after v before: 0.14 (-0.79 to 1.07)

/******************************************************************************
  PART 2   RIDERS DIDN'T STOP DOING FREESTYLES
******************************************************************************/

/*----------------------------------------------------------------------------
  2A  What happened: the number of rides each year, and the share of pairs that
      rode a freestyle
----------------------------------------------------------------------------*/
quietly {
    use "$data/scores.dta", clear
    collapse (count) n = pct, by(cy fs)
    bysort fs (cy): gen double rides = 100 * n / n[4]     // row 4 = 2018
    drop n
    save "$data/part2_trends.dta", replace
    reshape wide rides, i(cy) j(fs)
}
forvalues i = 1/12 {
    display as text "RESULT 2A " cy[`i'] ": rides compared to 2018 (100%): freestyles " as result %4.0f rides1[`i'] as text "%, regular tests " as result %4.0f rides0[`i'] as text "%"
}
quietly {
    use "$data/scores.dta", clear
    keep if fs
    collapse (count) n = pct, by(pid cy)
    collapse (mean) n, by(cy)
}
forvalues i = 1/12 {
    display as text "RESULT 2A " cy[`i'] ": freestyles a year for each pair that rode one " as result %5.2f n[`i']
}
quietly {
    use "$data/allpairs.dta", clear
    gen double share = 100 * rode
    collapse (mean) share, by(cy)
}
forvalues i = 1/12 {
    display as text "RESULT 2A " cy[`i'] ": share of pairs that rode a freestyle " as result %5.1f share[`i']
}
* Expect:
*   2015: rides compared to 2018 (100%): freestyles 71%, regular tests 92%
*   2016: rides compared to 2018 (100%): freestyles 78%, regular tests 94%
*   2017: rides compared to 2018 (100%): freestyles 89%, regular tests 98%
*   2018: rides compared to 2018 (100%): freestyles 100%, regular tests 100%
*   2019: rides compared to 2018 (100%): freestyles 88%, regular tests 96%
*   2020: rides compared to 2018 (100%): freestyles 57%, regular tests 51%
*   2021: rides compared to 2018 (100%): freestyles 90%, regular tests 98%
*   2022: rides compared to 2018 (100%): freestyles 102%, regular tests 95%
*   2023: rides compared to 2018 (100%): freestyles 115%, regular tests 90%
*   2024: rides compared to 2018 (100%): freestyles 101%, regular tests 80%
*   2025: rides compared to 2018 (100%): freestyles 100%, regular tests 76%
*   2026: rides compared to 2018 (100%): freestyles 102%, regular tests 70%
*   2015: freestyles a year for each pair that rode one 2.45
*   2016: freestyles a year for each pair that rode one 2.52
*   2017: freestyles a year for each pair that rode one 2.73
*   2018: freestyles a year for each pair that rode one 2.82
*   2019: freestyles a year for each pair that rode one 2.99
*   2020: freestyles a year for each pair that rode one 2.78
*   2021: freestyles a year for each pair that rode one 3.00
*   2022: freestyles a year for each pair that rode one 2.95
*   2023: freestyles a year for each pair that rode one 3.02
*   2024: freestyles a year for each pair that rode one 2.91
*   2025: freestyles a year for each pair that rode one 2.95
*   2026: freestyles a year for each pair that rode one 3.07
*   2015: share of pairs that rode a freestyle 4.4
*   2016: share of pairs that rode a freestyle 4.5
*   2017: share of pairs that rode a freestyle 4.8
*   2018: share of pairs that rode a freestyle 5.0
*   2019: share of pairs that rode a freestyle 4.5
*   2020: share of pairs that rode a freestyle 4.9
*   2021: share of pairs that rode a freestyle 4.5
*   2022: share of pairs that rode a freestyle 5.1
*   2023: share of pairs that rode a freestyle 6.0
*   2024: share of pairs that rode a freestyle 6.1
*   2025: share of pairs that rode a freestyle 6.3
*   2026: share of pairs that rode a freestyle 6.5

/*----------------------------------------------------------------------------
  2B  Event study by rides: freestyles compared to regular tests, percent change
      since 2018, at the same level in the same set of shows.
      (Logit: is this ride a freestyle, yes or no. The percent is the change in the
      number of freestyles for each regular test.)
----------------------------------------------------------------------------*/
use "$data/scores.dta", clear
quietly {
    gen byte one = 1
    egen long sl = group(isa lvn)
}
mkev one 2015 2026 2018
quietly logit fs $EV i.sl, vce(cluster rid)
postev 2B "freestyles v regular tests, percent" 1
* Expect:
*   freestyles v regular tests, percent, 2015: -19.57 (-29.27 to -8.53)**
*   freestyles v regular tests, percent, 2016: -16.21 (-25.67 to -5.54)**
*   freestyles v regular tests, percent, 2017: -9.72 (-18.99 to 0.61)*
*   freestyles v regular tests, percent, 2019: -10.85 (-19.96 to -0.72)**
*   freestyles v regular tests, percent, 2020: 8.32 (-5.53 to 24.20)
*   freestyles v regular tests, percent, 2021: -9.37 (-20.04 to 2.72)
*   freestyles v regular tests, percent, 2022: 5.49 (-6.60 to 19.15)
*   freestyles v regular tests, percent, 2023: 24.55 (10.54 to 40.33)**
*   freestyles v regular tests, percent, 2024: 25.20 (10.40 to 41.98)**
*   freestyles v regular tests, percent, 2025: 32.30 (16.84 to 49.80)**
*   freestyles v regular tests, percent, 2026: 42.57 (24.80 to 62.87)**

/*----------------------------------------------------------------------------
  2C  Event study by pairs: change since 2018 in the share of pairs that rode a
      freestyle, percentage points, at the same level in the same set of shows.
      No comparison group here, so this is before and after. Then each set of
      shows alone, 2019 compared to 2015 to 2018 (used in the caveats).
----------------------------------------------------------------------------*/
use "$data/allpairs.dta", clear
quietly {
    gen double share = 100 * rode
    gen byte one = 1
    gen byte isa = src == "A"
    egen long sl = group(isa top)
}
mkev one 2015 2026 2018
quietly regress share $EV i.sl, vce(cluster rid)
postev 2C "share of pairs riding a freestyle" 0
quietly {
    gen byte y19 = cy == 2019
    gen byte y20 = cy == 2020
    gen byte y21 = cy == 2021
    gen byte y22 = cy == 2022
    gen byte y23 = cy >= 2023
}
foreach s in A B {
    quietly regress share y19 y20 y21 y22 y23 i.sl if src == "`s'", vce(cluster rid)
    foreach v in y19 y23 {
        local b = _b[`v']
        local e = _se[`v']
        local w = cond("`v'" == "y19", "2019", "2023-26")
        keepone 2C "source `s', `w' v 2015-18" 0 `b' `e' 0
    }
}
* Expect:
*   share of pairs riding a freestyle, 2015: -0.30 (-0.86 to 0.26)
*   share of pairs riding a freestyle, 2016: -0.39 (-0.93 to 0.15)
*   share of pairs riding a freestyle, 2017: -0.15 (-0.65 to 0.36)
*   share of pairs riding a freestyle, 2019: -0.65 (-1.14 to -0.15)**
*   share of pairs riding a freestyle, 2020: -0.33 (-0.97 to 0.31)
*   share of pairs riding a freestyle, 2021: -0.71 (-1.26 to -0.15)**
*   share of pairs riding a freestyle, 2022: -0.03 (-0.61 to 0.54)
*   share of pairs riding a freestyle, 2023: 0.71 (0.10 to 1.33)**
*   share of pairs riding a freestyle, 2024: 0.72 (0.08 to 1.35)**
*   share of pairs riding a freestyle, 2025: 0.81 (0.15 to 1.47)**
*   share of pairs riding a freestyle, 2026: 1.03 (0.33 to 1.73)**
*   source A, 2019 v 2015-18: -0.61 (-1.10 to -0.13)**
*   source A, 2023-26 v 2015-18: 0.31 (-0.18 to 0.80)
*   source B, 2019 v 2015-18: 0.33 (-0.57 to 1.23)
*   source B, 2023-26 v 2015-18: 2.35 (1.64 to 3.06)**

/******************************************************************************
  PART 3   THE RULE HELD BACK RIDERS JUST UNDER IT
******************************************************************************/

/*----------------------------------------------------------------------------
  3A  Share that rode a freestyle, by the best score on Test 3 that year
----------------------------------------------------------------------------*/
quietly {
    use "$data/test3.dta", clear
    collapse (mean) rode, by(band after)
    save "$data/part3_bands.dta", replace
    reshape wide rode, i(band) j(after)
}
forvalues i = 1/5 {
    local w : word `i' of "under 60%" "60 to 63%" "63 to 65%" "65 to 68%" "68% or higher"
    display as text "RESULT 3A `w': before " as result %5.1f rode0[`i'] as text ", after " as result %5.1f rode1[`i']
}
global AFT = rode1[2]
* Expect:
*   under 60%: before 3.4, after 3.7
*   60 to 63%: before 5.8, after 5.2
*   63 to 65%: before 6.4, after 8.4
*   65 to 68%: before 6.5, after 8.9
*   68% or higher: before 6.7, after 8.5

/*----------------------------------------------------------------------------
  3B  Event study: just under the bar (60 to 63%) compared to 63% or higher
      Groups: band x level x source, and source x year
----------------------------------------------------------------------------*/
use "$data/test3.dta", clear
quietly {
    keep if best >= 60
    gen byte under = best < 63
    gen byte isa = src == "A"
    egen long cell = group(isa lvn band)
    egen long sy = group(isa cy)
    save "$data/part3_pairs.dta", replace
}
mkev under 2015 2026 2018
quietly regress rode $EV i.cell i.sy, vce(cluster rid)
postev 3B "just under 63" 0
mkafter under
quietly regress rode $EV i.cell i.sy, vce(cluster rid)
postev 3B "just under 63, all years" 0
global MISS = -100 * _b[evafter] / ($AFT - _b[evafter])
display as text "RESULT 3B freestyles you'd expect that didn't happen (%): " as result %5.0f $MISS
foreach s in B A {
    quietly regress rode $EV i.cell i.sy if src == "`s'", vce(cluster rid)
    postev 3B "just under 63, source `s'" 0
}
* a check: 63 to 65% compared to 65 to 68%, both above the bar
quietly {
    keep if inrange(band, 3, 4)
    replace under = band == 3
}
mkafter under
quietly regress rode $EV i.cell i.sy, vce(cluster rid)
postev 3B "check, both above 63" 0
quietly {
    use "$data/part3_pairs.dta", clear
    collapse (mean) rode, by(cy under)
    save "$data/part3_trends.dta", replace
}
* Expect:
*   just under 63, 2015: -0.71 (-2.68 to 1.25)
*   just under 63, 2016: -0.46 (-2.41 to 1.48)
*   just under 63, 2017: 0.28 (-1.71 to 2.26)
*   just under 63, 2019: -3.65 (-5.48 to -1.82)**
*   just under 63, 2020: -1.64 (-3.95 to 0.67)
*   just under 63, 2021: -2.58 (-4.46 to -0.69)**
*   just under 63, 2022: -3.94 (-5.86 to -2.01)**
*   just under 63, 2023: -2.46 (-4.60 to -0.33)**
*   just under 63, 2024: -2.27 (-4.45 to -0.10)**
*   just under 63, 2025: -3.12 (-5.31 to -0.94)**
*   just under 63, 2026: -3.36 (-5.62 to -1.10)**
*   just under 63, all years, after v before: -2.75 (-3.67 to -1.82)**
*   freestyles you'd expect that didn't happen (%): 35
*   just under 63, source B, after v before: -4.64 (-6.58 to -2.69)**
*   just under 63, source A, after v before: -2.13 (-3.17 to -1.09)**
*   check, both above 63, after v before: -0.50 (-1.62 to 0.62)

* Section 3 of the post (freestyles without a recent 63%) is in 1B above.

/******************************************************************************
  PART 4   RIDERS AND LEVELS
******************************************************************************/

/*----------------------------------------------------------------------------
  4A  Who is just under the bar?
----------------------------------------------------------------------------*/
capture postclose who
postfile who int x str12 g double(before after) using "$data/part4_who.dta", replace
local x 0
foreach g in Amateur Junior Open Training First Second Third Fourth {
    local ++x
    quietly {
        use "$data/test3.dta", clear
        if `x' <= 3 keep if grp == cond(`x' == 1, 2, cond(`x' == 2, 1, 3))
        else keep if lvn == `x' - 4
        gen double just = 100 * (band == 2)
        summarize just if !after
        local b = r(mean)
        summarize just if after
        local a = r(mean)
    }
    post who (`x') ("`g'") (`b') (`a')
    if `x' == 8 global JUST4 = strtrim(string(`a', "%3.0f"))
    display as text "RESULT 4A `g': just under the bar before " as result %5.1f `b' as text ", after " as result %5.1f `a'
}
postclose who
quietly {
    use "$data/test3.dta", clear
    count if !missing(grp)
    local k = 100 * r(N) / _N
    count if !missing(grp) & after & band == 2
    local n = r(N)
    count if grp == 2 & after & band == 2
    local a = 100 * r(N) / `n'
}
display as text "RESULT 4A division known (%): " as result %5.0f `k' as text "; amateurs' share of the pairs just under the bar, after (%): " as result %5.0f `a'
* Expect:
*   Amateur: just under the bar before 21.5, after 20.5
*   Junior: just under the bar before 19.4, after 18.4
*   Open: just under the bar before 11.8, after 10.8
*   Training: just under the bar before 15.5, after 15.2
*   First: just under the bar before 17.2, after 15.2
*   Second: just under the bar before 20.9, after 22.2
*   Third: just under the bar before 18.6, after 18.8
*   Fourth: just under the bar before 18.1, after 17.8
*   division known (%): 74; amateurs' share of the pairs just under the bar, after (%): 57

/*----------------------------------------------------------------------------
  4B  The Part 3 event study for each group, and all years together
----------------------------------------------------------------------------*/
local x 0
foreach g in Amateur Junior Open Training First Second Third Fourth {
    local ++x
    quietly {
        use "$data/part3_pairs.dta", clear
        if `x' <= 3 keep if grp == cond(`x' == 1, 2, cond(`x' == 2, 1, 3))
        else keep if lvn == `x' - 4
    }
    mkev under 2015 2026 2018
    quietly regress rode $EV i.cell i.sy, vce(cluster rid)
    postev 4B "`g'" 0
    mkafter under
    quietly regress rode $EV i.cell i.sy, vce(cluster rid)
    postev 4B "`g', all years" 0
    quietly summarize rode if under & after
    display as text "RESULT 4B `g', freestyles you'd expect that didn't happen (%): " as result %5.0f -100 * _b[evafter] / (r(mean) - _b[evafter])
    if `x' == 1 global MISSAA = strtrim(string(-100 * _b[evafter] / (r(mean) - _b[evafter]), "%3.0f"))
}
* Expect:
*   Amateur, 2015: -1.41 (-4.69 to 1.87)
*   Amateur, 2016: -0.94 (-4.28 to 2.40)
*   Amateur, 2017: 0.08 (-3.36 to 3.52)
*   Amateur, 2019: -5.80 (-8.88 to -2.72)**
*   Amateur, 2020: -1.59 (-5.70 to 2.52)
*   Amateur, 2021: -1.84 (-5.11 to 1.42)
*   Amateur, 2022: -4.25 (-7.53 to -0.97)**
*   Amateur, 2023: -2.09 (-6.03 to 1.84)
*   Amateur, 2024: -4.18 (-8.20 to -0.16)**
*   Amateur, 2025: -3.44 (-7.59 to 0.71)
*   Amateur, 2026: -1.74 (-6.16 to 2.69)
*   Amateur, all years, after v before: -2.74 (-4.24 to -1.24)**
*   Amateur, freestyles you'd expect that didn't happen (%): 32
*   Junior, 2015: 1.10 (-3.22 to 5.42)
*   Junior, 2016: 0.84 (-3.68 to 5.36)
*   Junior, 2017: 1.25 (-3.60 to 6.09)
*   Junior, 2019: 1.74 (-3.02 to 6.49)
*   Junior, 2020: -0.21 (-5.53 to 5.11)
*   Junior, 2021: -1.63 (-6.08 to 2.81)
*   Junior, 2022: -2.30 (-7.09 to 2.49)
*   Junior, 2023: 2.31 (-3.99 to 8.62)
*   Junior, 2024: -0.60 (-6.04 to 4.84)
*   Junior, 2025: -6.59 (-13.22 to 0.04)*
*   Junior, 2026: -1.62 (-9.60 to 6.36)
*   Junior, all years, after v before: -1.53 (-3.95 to 0.89)
*   Junior, freestyles you'd expect that didn't happen (%): 26
*   Open, 2015: 1.73 (-1.64 to 5.10)
*   Open, 2016: 0.05 (-3.13 to 3.24)
*   Open, 2017: 1.39 (-2.06 to 4.83)
*   Open, 2019: -1.47 (-4.54 to 1.60)
*   Open, 2020: -2.01 (-6.06 to 2.04)
*   Open, 2021: -1.59 (-4.88 to 1.70)
*   Open, 2022: -2.40 (-6.01 to 1.21)
*   Open, 2023: -0.86 (-5.01 to 3.28)
*   Open, 2024: -1.36 (-5.47 to 2.75)
*   Open, 2025: -2.60 (-7.63 to 2.42)
*   Open, 2026: 1.09 (-4.30 to 6.48)
*   Open, all years, after v before: -2.28 (-4.04 to -0.53)**
*   Open, freestyles you'd expect that didn't happen (%): 37
*   Training, 2015: -0.75 (-2.38 to 0.88)
*   Training, 2016: -1.52 (-2.91 to -0.13)**
*   Training, 2017: 0.51 (-1.32 to 2.34)
*   Training, 2019: 0.02 (-1.91 to 1.94)
*   Training, 2020: -0.50 (-2.27 to 1.28)
*   Training, 2021: -1.38 (-2.63 to -0.13)**
*   Training, 2022: -1.25 (-2.48 to -0.01)**
*   Training, 2023: -1.71 (-3.23 to -0.19)**
*   Training, 2024: -1.37 (-3.04 to 0.31)
*   Training, 2025: -1.30 (-2.91 to 0.31)
*   Training, 2026: -1.25 (-2.89 to 0.39)
*   Training, all years, after v before: -0.65 (-1.39 to 0.09)*
*   Training, freestyles you'd expect that didn't happen (%): 52
*   First, 2015: -1.27 (-4.62 to 2.08)
*   First, 2016: -0.12 (-3.39 to 3.16)
*   First, 2017: 0.23 (-3.11 to 3.57)
*   First, 2019: -4.08 (-7.26 to -0.90)**
*   First, 2020: -2.78 (-6.25 to 0.69)
*   First, 2021: -1.32 (-4.48 to 1.83)
*   First, 2022: -2.49 (-5.89 to 0.91)
*   First, 2023: -1.63 (-5.44 to 2.17)
*   First, 2024: 0.51 (-3.68 to 4.70)
*   First, 2025: -5.64 (-9.40 to -1.87)**
*   First, 2026: -5.21 (-8.78 to -1.64)**
*   First, all years, after v before: -2.47 (-4.00 to -0.95)**
*   First, freestyles you'd expect that didn't happen (%): 42
*   Second, 2015: 0.47 (-5.23 to 6.18)
*   Second, 2016: -2.19 (-7.86 to 3.48)
*   Second, 2017: -3.03 (-8.98 to 2.92)
*   Second, 2019: -5.57 (-11.00 to -0.14)**
*   Second, 2020: -3.09 (-9.85 to 3.67)
*   Second, 2021: -6.17 (-11.64 to -0.71)**
*   Second, 2022: -7.25 (-12.99 to -1.52)**
*   Second, 2023: -6.20 (-12.85 to 0.45)*
*   Second, 2024: -3.98 (-10.61 to 2.65)
*   Second, 2025: -5.41 (-11.95 to 1.13)
*   Second, 2026: -6.04 (-12.75 to 0.68)*
*   Second, all years, after v before: -4.38 (-6.95 to -1.82)**
*   Second, freestyles you'd expect that didn't happen (%): 35
*   Third, 2015: 2.07 (-3.34 to 7.48)
*   Third, 2016: 2.57 (-2.78 to 7.92)
*   Third, 2017: 4.50 (-0.78 to 9.78)*
*   Third, 2019: -1.81 (-6.62 to 2.99)
*   Third, 2020: 2.13 (-3.86 to 8.11)
*   Third, 2021: -0.16 (-5.30 to 4.97)
*   Third, 2022: -2.36 (-7.45 to 2.72)
*   Third, 2023: 0.43 (-4.86 to 5.72)
*   Third, 2024: -2.30 (-7.80 to 3.20)
*   Third, 2025: -0.38 (-6.30 to 5.55)
*   Third, 2026: 0.48 (-5.91 to 6.87)
*   Third, all years, after v before: -2.90 (-5.27 to -0.53)**
*   Third, freestyles you'd expect that didn't happen (%): 30
*   Fourth, 2015: -7.85 (-20.02 to 4.32)
*   Fourth, 2016: -0.62 (-13.38 to 12.14)
*   Fourth, 2017: -4.72 (-16.99 to 7.55)
*   Fourth, 2019: -15.68 (-26.37 to -4.98)**
*   Fourth, 2020: -9.79 (-22.94 to 3.36)
*   Fourth, 2021: -10.03 (-21.51 to 1.44)*
*   Fourth, 2022: -15.32 (-26.55 to -4.09)**
*   Fourth, 2023: -9.32 (-20.36 to 1.72)*
*   Fourth, 2024: -12.84 (-23.94 to -1.74)**
*   Fourth, 2025: -6.35 (-17.44 to 4.74)
*   Fourth, 2026: -9.74 (-21.38 to 1.89)
*   Fourth, all years, after v before: -8.13 (-13.48 to -2.79)**
*   Fourth, freestyles you'd expect that didn't happen (%): 41

/*----------------------------------------------------------------------------
  4C  Fourth Level in each set of shows (used in the caveats)
----------------------------------------------------------------------------*/
use "$data/part3_pairs.dta", clear
quietly keep if lvn == 4
mkafter under
foreach s in B A {
    quietly regress rode $EV i.cell i.sy if src == "`s'", vce(cluster rid)
    postev 4C "Fourth, source `s'" 0
}
* Expect:
*   Fourth, source B, after v before: -3.63 (-15.24 to 7.98)
*   Fourth, source A, after v before: -9.21 (-15.18 to -3.24)**

/******************************************************************************
  PART 5   FEI FREESTYLES: THE US AND EUROPE
  2019 = December 2018 to November 2019, the year of the 63% bar at US national
  shows. US international shows and Europe follow the FEI's rules, where the bar
  stayed at 60%. Stops in 2022, because the FEI changed its own rule in 2023.
  Intermediate I and Grand Prix.
******************************************************************************/

/*----------------------------------------------------------------------------
  5A  The freestyles and the pairs, three groups:
      g = 1 US national shows, 2 US international shows, 3 shows in Europe
----------------------------------------------------------------------------*/
quietly {
    * US national pairs whose highest level that year was Intermediate I or Grand Prix
    use "$data/rides.dta", clear
    keep if !other
    gen byte fr = fs & !nat & !champ
    bysort pid cy: egen byte rode = max(fr)
    bysort sh: egen byte offer = max(fr & inrange(cy, 2015, 2022))
    keep if !fs & lvn >= 6
    bysort pid cy: egen double top = max(lvn)
    keep if lvn == top & inlist(lvn, 6, 8)
    bysort pid cy: egen double best = max(pct)
    bysort pid cy: egen byte offered = max(offer)         // showed somewhere that held an FEI freestyle
    bysort pid cy (seq): keep if _n == 1
    keep pid rid cy src lvn rode best offered
    save "$data/fei_national_pairs.dta", replace
    use "$data/international.dta", clear
    gen byte gp = inlist(level, "grand_prix", "gp_special", "gp_freestyle")
    keep if gp | inlist(level, "inter_i", "small_tour_freestyle")
    drop if ustrregexm(nm, "16-25|u ?25|young|junior|pony|children|para\b|grade|amateur|\byr\b|\bjr\b")
    keep if inrange(cy, 2015, 2022)
    gen byte g = cond(us, 2, cond(eu, 3, 0))
    keep if g > 0
    replace rid = rid + 100000000                          // not the same numbers as the US show riders
    replace pid = pid + 100000000
    keep pid rid cy g gp fs pct noid page dt prk
    tempfile int
    save `int'
    save "$data/part5_international.dta", replace
    * freestyle scores
    use "$data/rides.dta", clear
    keep if fs & !nat & !champ & !other & inlist(lvn, 6, 8) & inrange(cy, 2015, 2022) & inrange(pct, 40, 100)
    gen byte g = 1
    gen byte gp = lvn == 8
    gen byte isa = src == "A"
    keep pid rid cy g gp isa pct
    append using `int', keep(pid rid cy g gp fs pct)
    drop if fs == 0
    replace isa = 0 if missing(isa)
    egen long cell = group(g isa gp)
    keep pid rid cy g cell pct
    save "$data/part5_scores.dta", replace
    * pairs: did the pair ride a freestyle that year
    use `int', clear
    drop if noid
    bysort pid cy g: egen byte rode = max(fs)
    keep if !fs
    bysort pid cy g: egen byte top = max(gp)
    bysort pid cy g (rid): keep if _n == 1
    replace gp = top
    keep pid rid cy g gp rode
    save `int', replace
    use "$data/fei_national_pairs.dta", clear
    keep if inrange(cy, 2015, 2022)
    gen byte g = 1
    gen byte gp = lvn == 8
    gen byte isa = src == "A"
    keep pid rid cy g gp isa rode
    append using `int'
    replace isa = 0 if missing(isa)
    egen long cell = group(g isa gp)
    save "$data/part5_pairs.dta", replace
}

/*----------------------------------------------------------------------------
  5B  Scores: the low end, the average, and under 60%, by year
----------------------------------------------------------------------------*/
quietly {
    use "$data/part5_scores.dta", clear
    gen double under60 = 100 * (pct < 60)
    lowscore low "g cy"
    collapse (mean) low avg = pct under60, by(g cy)
    save "$data/part5_score_trends.dta", replace
    sort g cy
}
forvalues i = 1/24 {
    local w : word `=g[`i']' of "US national" "US international" "Europe"
    display as text "RESULT 5B `w' " cy[`i'] ": 9 in 10 beat " as result %5.1f low[`i'] as text ", average " as result %5.1f avg[`i'] as text ", under 60% " as result %5.1f under60[`i']
}
* two comparisons: 1 = US national v Europe (US international left out), 2 = US national v US international
* Twice as many resamples here, because the groups are smaller.
global REPS = 2 * $REPS
forvalues c = 1/2 {
    local w = cond(`c' == 1, "US national v Europe", "US national v international")
    quietly {
        use "$data/part5_scores.dta", clear
        drop if g == cond(`c' == 1, 2, 3)
        gen byte treat = g == 1
    }
    mkev treat 2015 2022 2018
    lowend 5B "low end, `w'" .1001 cell cy
    quietly regress pct $EV i.cell i.cy, vce(cluster rid)
    postev 5B "average, `w'" 0
}
global REPS = $REPS / 2
* Expect (the ranges of the low end can move a little with other resamples):
*   US national 2015: 9 in 10 beat 62.6, average 68.4, under 60% 4.0
*   US national 2016: 9 in 10 beat 61.7, average 67.9, under 60% 4.4
*   US national 2017: 9 in 10 beat 62.0, average 67.4, under 60% 5.8
*   US national 2018: 9 in 10 beat 61.8, average 67.6, under 60% 4.8
*   US national 2019: 9 in 10 beat 62.6, average 67.7, under 60% 4.9
*   US national 2020: 9 in 10 beat 62.4, average 68.4, under 60% 3.6
*   US national 2021: 9 in 10 beat 62.1, average 67.7, under 60% 4.1
*   US national 2022: 9 in 10 beat 62.6, average 68.1, under 60% 3.6
*   US international 2015: 9 in 10 beat 66.2, average 70.2, under 60% 0.9
*   US international 2016: 9 in 10 beat 64.4, average 69.9, under 60% 0.4
*   US international 2017: 9 in 10 beat 65.2, average 69.9, under 60% 1.2
*   US international 2018: 9 in 10 beat 64.3, average 69.5, under 60% 1.5
*   US international 2019: 9 in 10 beat 66.1, average 71.2, under 60% 0.5
*   US international 2020: 9 in 10 beat 66.1, average 71.6, under 60% 0.0
*   US international 2021: 9 in 10 beat 64.9, average 70.9, under 60% 1.1
*   US international 2022: 9 in 10 beat 66.6, average 71.8, under 60% 0.0
*   Europe 2015: 9 in 10 beat 64.8, average 70.4, under 60% 1.1
*   Europe 2016: 9 in 10 beat 65.3, average 70.4, under 60% 0.7
*   Europe 2017: 9 in 10 beat 65.3, average 70.7, under 60% 0.7
*   Europe 2018: 9 in 10 beat 65.9, average 71.3, under 60% 0.6
*   Europe 2019: 9 in 10 beat 66.0, average 71.6, under 60% 0.6
*   Europe 2020: 9 in 10 beat 66.6, average 72.7, under 60% 0.6
*   Europe 2021: 9 in 10 beat 66.4, average 71.9, under 60% 0.8
*   Europe 2022: 9 in 10 beat 66.8, average 72.2, under 60% 0.4
*   low end, US national v Europe, 2015: 1.77 (0.48 to 3.06)**
*   low end, US national v Europe, 2016: 0.47 (-0.75 to 1.70)
*   low end, US national v Europe, 2017: 0.45 (-0.66 to 1.55)
*   low end, US national v Europe, 2019: 0.78 (-0.40 to 1.95)
*   low end, US national v Europe, 2020: -0.28 (-1.88 to 1.32)
*   low end, US national v Europe, 2021: -0.46 (-1.56 to 0.63)
*   low end, US national v Europe, 2022: -0.39 (-1.72 to 0.93)
*   average, US national v Europe, 2015: 1.55 (0.70 to 2.40)**
*   average, US national v Europe, 2016: 0.98 (0.20 to 1.76)**
*   average, US national v Europe, 2017: 0.25 (-0.48 to 0.99)
*   average, US national v Europe, 2019: -0.37 (-1.10 to 0.36)
*   average, US national v Europe, 2020: -0.82 (-1.74 to 0.10)*
*   average, US national v Europe, 2021: -0.61 (-1.40 to 0.17)
*   average, US national v Europe, 2022: -0.48 (-1.32 to 0.37)
*   low end, US national v international, 2015: -0.76 (-2.33 to 0.82)
*   low end, US national v international, 2016: -0.20 (-1.73 to 1.33)
*   low end, US national v international, 2017: -0.73 (-2.26 to 0.81)
*   low end, US national v international, 2019: -0.77 (-2.19 to 0.66)
*   low end, US national v international, 2020: -0.87 (-2.84 to 1.11)
*   low end, US national v international, 2021: -0.28 (-1.61 to 1.05)
*   low end, US national v international, 2022: -1.31 (-2.88 to 0.26)
*   average, US national v international, 2015: 0.08 (-1.04 to 1.21)
*   average, US national v international, 2016: 0.01 (-1.11 to 1.13)
*   average, US national v international, 2017: -0.66 (-1.59 to 0.28)
*   average, US national v international, 2019: -1.72 (-2.77 to -0.68)**
*   average, US national v international, 2020: -0.87 (-2.11 to 0.37)
*   average, US national v international, 2021: -1.11 (-2.42 to 0.20)*
*   average, US national v international, 2022: -1.44 (-2.68 to -0.20)**

/*----------------------------------------------------------------------------
  5C  Did riders stop? Share of pairs riding a freestyle, and percent change v Europe
----------------------------------------------------------------------------*/
quietly {
    use "$data/part5_pairs.dta", clear
    gen double share = 100 * rode
    collapse (mean) share, by(g cy)
    bysort g (cy): gen double since18 = 100 * (share / share[4] - 1)      // row 4 = 2018
    save "$data/part5_trends.dta", replace
    keep if inlist(cy, 2018, 2019)
    sort g cy
}
forvalues i = 1/6 {
    local w : word `=g[`i']' of "US national" "US international" "Europe"
    display as text "RESULT 5C `w' " cy[`i'] ": " as result %5.1f share[`i'] as text "% of pairs, change since 2018 " as result %5.0f since18[`i'] as text "%"
}
forvalues c = 1/3 {
    local w : word `c' of "US national v Europe" "US international v Europe" "US national v international"
    quietly {
        use "$data/part5_pairs.dta", clear
        drop if g == cond(`c' == 1, 2, cond(`c' == 2, 1, 3))   // the group that isn't in this comparison
        gen byte treat = cond(`c' == 2, g == 2, g == 1)
    }
    mkev treat 2015 2022 2018
    quietly poisson rode $EV i.cell i.cy, vce(cluster rid)
    postev 5C "`w', percent" 1
}
* Expect:
*   US national 2018: 20.7% of pairs, change since 2018 0%
*   US national 2019: 17.6% of pairs, change since 2018 -15%
*   US international 2018: 55.0% of pairs, change since 2018 0%
*   US international 2019: 44.2% of pairs, change since 2018 -20%
*   Europe 2018: 42.8% of pairs, change since 2018 0%
*   Europe 2019: 45.5% of pairs, change since 2018 6%
*   US national v Europe, percent, 2015: -6.42 (-21.43 to 11.46)
*   US national v Europe, percent, 2016: 1.35 (-14.13 to 19.63)
*   US national v Europe, percent, 2017: -4.80 (-18.71 to 11.50)
*   US national v Europe, percent, 2019: -19.91 (-31.98 to -5.69)**
*   US national v Europe, percent, 2020: -32.77 (-44.86 to -18.04)**
*   US national v Europe, percent, 2021: -18.65 (-31.55 to -3.32)**
*   US national v Europe, percent, 2022: -11.67 (-25.81 to 5.17)
*   US international v Europe, percent, 2015: -16.34 (-29.77 to -0.35)**
*   US international v Europe, percent, 2016: -22.93 (-36.39 to -6.63)**
*   US international v Europe, percent, 2017: -3.76 (-18.43 to 13.54)
*   US international v Europe, percent, 2019: -23.81 (-36.89 to -8.02)**
*   US international v Europe, percent, 2020: -36.68 (-48.96 to -21.44)**
*   US international v Europe, percent, 2021: -23.37 (-37.03 to -6.74)**
*   US international v Europe, percent, 2022: -22.62 (-35.95 to -6.51)**
*   US national v international, percent, 2015: 11.86 (-10.30 to 39.50)
*   US national v international, percent, 2016: 31.51 (4.76 to 65.09)**
*   US national v international, percent, 2017: -1.08 (-19.13 to 21.00)
*   US national v international, percent, 2019: 5.13 (-16.32 to 32.07)
*   US national v international, percent, 2020: 6.17 (-17.85 to 37.20)
*   US national v international, percent, 2021: 6.16 (-15.96 to 34.11)
*   US national v international, percent, 2022: 14.14 (-9.18 to 43.46)

/*----------------------------------------------------------------------------
  5D  The checks behind the caveats
----------------------------------------------------------------------------*/
* by level: share of pairs riding a freestyle
quietly {
    use "$data/part5_pairs.dta", clear
    keep if g < 3 & inlist(cy, 2018, 2019)
    gen double share = 100 * rode
    collapse (mean) share, by(g gp cy)
    sort g gp cy
}
forvalues i = 1/8 {
    display as text "RESULT 5D " cond(g[`i'] == 1, "US national", "US international") ", " cond(gp[`i'], "Grand Prix", "Intermediate I") " " cy[`i'] ": " as result %5.1f share[`i'] as text "% of pairs"
}
* only pairs that showed somewhere that held a freestyle at their level
quietly {
    use "$data/fei_national_pairs.dta", clear
    keep if offered & inlist(cy, 2018, 2019)
    gen double share = 100 * rode
    collapse (mean) share, by(cy)
    sort cy
}
forvalues i = 1/2 {
    display as text "RESULT 5D US national, only shows with a freestyle, " cy[`i'] ": " as result %5.1f share[`i'] as text "% of pairs"
}
quietly {
    use "$data/part5_international.dta", clear
    keep if g == 2 & !noid
    bysort page gp: egen byte offer = max(fs)
    bysort pid cy: egen byte rode = max(fs)
    keep if !fs & offer
    bysort pid cy: keep if _n == 1
    gen double share = 100 * rode
    collapse (mean) share, by(cy)
    sort cy
}
forvalues i = 4/5 {
    display as text "RESULT 5D US international, only shows with a freestyle, " cy[`i'] ": " as result %5.1f share[`i'] as text "% of pairs"
}
* US international shows: did pairs already have a 63%? (best earlier score at the same
* level or higher, anywhere, more than 10 days before the show's results)
quietly {
    use "$data/feitests.dta", clear
    rename (dt lvn pct) (dtq lvq pctq)
    tempfile q5
    save `q5'
    * the first freestyle of each pair each year
    use "$data/part5_international.dta", clear
    keep if g == 2 & fs & !missing(prk)
    gen byte lev = cond(gp, 8, 6)
    bysort prk cy (dt lev): keep if _n == 1
    keep prk cy dt lev
    joinby prk using `q5'
    keep if lvq >= lev & dt - dtq > 10 & !missing(dtq)
    collapse (max) bestq = pctq, by(prk cy)
    count if cy == 2018
    local n = r(N)
    count if cy == 2018 & bestq >= 63
}
display as text "RESULT 5D US international, pairs riding a freestyle in 2018 with an earlier score: " as result `n' as text ", with a 63%: " as result r(N)
quietly {
    * every pair: did the ones with an earlier 63% ride fewer freestyles, too?
    use "$data/part5_international.dta", clear
    keep if g == 2 & !noid
    bysort pid cy: egen byte rode = max(fs)
    keep if !fs
    bysort pid cy: egen byte top = max(gp)
    bysort pid cy (dt): keep if _n == 1
    gen byte lev = cond(top, 8, 6)
    keep if !missing(prk)
    keep pid rid cy prk dt lev top rode
    joinby prk using `q5'
    keep if lvq >= lev & dt - dtq > 10 & !missing(dtq)
    collapse (max) bestq = pctq, by(pid rid cy top rode)
    keep if bestq >= 63 & inlist(cy, 2018, 2019)
    gen double share = 100 * rode
    gen byte y19 = cy == 2019
    summarize share if !y19
    local b0 = r(mean)
    summarize share if y19
    local b1 = r(mean)
    regress share y19 top, vce(cluster rid)
}
display as text "RESULT 5D US international, pairs with an earlier 63%, rode a freestyle: 2018 " as result %5.1f `b0' as text ", 2019 " as result %5.1f `b1'
local b = _b[y19]
local s = _se[y19]
keepone 5D "earlier 63%, 2019 v 2018" 0 `b' `s' 0
* US national pairs just under 63% compared to 63% or higher, like Part 3
quietly {
    use "$data/fei_national_pairs.dta", clear
    keep if best >= 60 & inrange(cy, 2015, 2022)
    gen byte under = best < 63
    gen double share = 100 * rode
    gen byte isa = src == "A"
    egen long cell = group(isa lvn under)
    egen long sy = group(isa cy)
}
mkev under 2015 2022 2018
quietly regress share $EV i.cell i.sy, vce(cluster rid)
postev 5D "FEI just under 63" 0
quietly {
    gen byte one = 1
    collapse (mean) share (sum) n = one, by(under cy)
    keep if inlist(cy, 2018, 2019)
    sort under cy
}
forvalues i = 1/4 {
    display as text "RESULT 5D US national " cy[`i'] ", best score " cond(under[`i'], "60 to 63%", "63% or higher") ": " as result %5.1f share[`i'] as text "% of " as result n[`i'] as text " pairs"
}
* Expect:
*   US national, Intermediate I 2018: 18.2% of pairs
*   US national, Intermediate I 2019: 17.3% of pairs
*   US national, Grand Prix 2018: 24.3% of pairs
*   US national, Grand Prix 2019: 18.0% of pairs
*   US international, Intermediate I 2018: 50.7% of pairs
*   US international, Intermediate I 2019: 42.8% of pairs
*   US international, Grand Prix 2018: 59.7% of pairs
*   US international, Grand Prix 2019: 45.9% of pairs
*   US national, only shows with a freestyle, 2018: 22.5% of pairs
*   US national, only shows with a freestyle, 2019: 19.0% of pairs
*   US international, only shows with a freestyle, 2018: 55.7% of pairs
*   US international, only shows with a freestyle, 2019: 44.7% of pairs
*   US international, pairs riding a freestyle in 2018 with an earlier score: 134, with a 63%: 132
*   US international, pairs with an earlier 63%, rode a freestyle: 2018 62.2, 2019 52.8
*   earlier 63%, 2019 v 2018: -8.98 (-18.66 to 0.70)*
*   FEI just under 63, 2015: 1.41 (-6.45 to 9.27)
*   FEI just under 63, 2016: -0.39 (-7.88 to 7.10)
*   FEI just under 63, 2017: 3.40 (-4.15 to 10.96)
*   FEI just under 63, 2019: 0.23 (-6.35 to 6.81)
*   FEI just under 63, 2020: 5.07 (-2.29 to 12.43)
*   FEI just under 63, 2021: 2.60 (-4.78 to 9.97)
*   FEI just under 63, 2022: -1.76 (-9.07 to 5.55)
*   US national 2018, best score 63% or higher: 24.3% of 947 pairs
*   US national 2019, best score 63% or higher: 20.9% of 942 pairs
*   US national 2018, best score 60 to 63%: 13.6% of 257 pairs
*   US national 2019, best score 60 to 63%: 11.8% of 220 pairs

/******************************************************************************
  PART 6   THE FEI'S 65% BAR IN 2023
******************************************************************************/

/*----------------------------------------------------------------------------
  6A  Every Grand Prix start at a CDI3*, 4* or 5* that held a Special or a freestyle:
      did the same horse and rider go on to one of them at that show?
      big = 1 for CDI4* and 5* (65% bar in 2023), 0 for CDI3* (60% all along)
----------------------------------------------------------------------------*/
quietly {
    use "$data/international.dta", clear
    gen star = ""
    replace star = ustrregexs(1) if ustrregexm(class_name, "(?<![0-9])([1-5])\s*\*")
    * a show can list several levels (such as CDI3* and CDI1*): the Grand Prix classes are the 3*, 4* or 5* ones
    replace stars = subinstr(subinstr(stars, "1", "", .), "2", "", .)
    replace star = stars if star == "" & length(stars) == 1
    replace star = "W" if ustrregexm(nm, "cdi-?w|world cup")
    keep if inlist(level, "grand_prix", "gp_special", "gp_freestyle") & inlist(star, "3", "4", "5") & inrange(yr, 2014, 2026)
    drop if ustrregexm(nm, "16-25|u25|young|para|grade|pony|junior")
    gen byte test = !fs & level != "gp_special"           // 1 = the Grand Prix, 0 = Special or freestyle
    gen byte big = star != "3"
    gen str1 cls = cond(test, "g", cond(fs, "f", "s"))    // Grand Prix, freestyle, Special
    rename eu europe                                      // the show was held in Europe
    gen byte inus = nf == "USA"                           // the show was held in the US
    keep page star yr pid rid pct test big cls europe inus
    gen int cy = yr                                       // calendar year here: the 2023 rule ran with the year
    save "$data/part6_rides.dta", replace
    foreach k in f s {
        bysort page star: egen byte held_`k' = max(cls == "`k'")
        bysort page star pid: egen byte went_`k' = max(cls == "`k'")
    }
    bysort page star: egen byte held = max(1 - test)
    bysort page star pid: egen byte went = max(1 - test)
    keep if test & held
    gen double npct = -pct
    bysort page star pid (npct): keep if _n == 1           // one row per pair and show: the best Grand Prix score
    gen double goon = 100 * went
    gen byte band = 1 + (pct >= 60) + (pct >= 65) + (pct >= 70)      // under 60, 60 to 65, 65 to 70, 70 or higher
    save "$data/part6_starts.dta", replace
    keep if band == 2
    keep cy big rid goon europe inus held_f held_s went_f went_s
    save "$data/part6_pairs.dta", replace
    gen byte one = 1
    collapse (mean) goon (sum) n = one, by(cy big)
    save "$data/part6_trends.dta", replace
    keep if cy >= 2020
    sort big cy
}
forvalues i = 1/14 {
    local w = cond(big[`i'], "big shows", "CDI3*")
    display as text "RESULT 6A `w' " cy[`i'] ": " as result %5.1f goon[`i'] as text "% of " as result n[`i'] as text " pairs went on"
}
* the riders just above the bar at the same big shows, and how many starters are in the 60 to 65% group
quietly {
    use "$data/part6_starts.dta", clear
    keep if big & inlist(cy, 2022, 2023, 2024)
    gen double in6065 = 100 * (band == 2)
    gen double go6570 = goon if band == 3
    collapse (mean) in6065 go6570, by(cy)
    sort cy
}
forvalues i = 1/3 {
    display as text "RESULT 6A big shows " cy[`i'] ": 65 to 70% in the Grand Prix, " as result %5.1f go6570[`i'] as text "% went on; share of starters with a 60 to 65% " as result %5.1f in6065[`i'] as text "%"
}
* Expect:
*   CDI3* 2020: 66.1% of 115 pairs went on
*   CDI3* 2021: 64.5% of 138 pairs went on
*   CDI3* 2022: 70.3% of 229 pairs went on
*   CDI3* 2023: 72.7% of 319 pairs went on
*   CDI3* 2024: 64.7% of 385 pairs went on
*   CDI3* 2025: 71.9% of 295 pairs went on
*   CDI3* 2026: 73.3% of 348 pairs went on
*   big shows 2020: 74.1% of 27 pairs went on
*   big shows 2021: 45.5% of 44 pairs went on
*   big shows 2022: 69.8% of 43 pairs went on
*   big shows 2023: 9.8% of 41 pairs went on
*   big shows 2024: 55.6% of 54 pairs went on
*   big shows 2025: 75.6% of 41 pairs went on
*   big shows 2026: 72.3% of 47 pairs went on
*   big shows 2022: 65 to 70% in the Grand Prix, 78.0% went on; share of starters with a 60 to 65% 8.8%
*   big shows 2023: 65 to 70% in the Grand Prix, 83.5% went on; share of starters with a 60 to 65% 8.1%
*   big shows 2024: 65 to 70% in the Grand Prix, 76.7% went on; share of starters with a 60 to 65% 10.9%

/*----------------------------------------------------------------------------
  6B  Event study: big shows compared to CDI3*, change since 2022
----------------------------------------------------------------------------*/
use "$data/part6_pairs.dta", clear
mkev big 2014 2026 2022
quietly regress goon $EV big i.cy, vce(cluster rid)
postev 6B "big shows v CDI3*" 0
* Expect:
*   big shows v CDI3*, 2014: -18.55 (-38.73 to 1.62)*
*   big shows v CDI3*, 2015: -22.11 (-41.50 to -2.72)**
*   big shows v CDI3*, 2016: -1.79 (-21.36 to 17.77)
*   big shows v CDI3*, 2017: -18.06 (-39.06 to 2.94)*
*   big shows v CDI3*, 2018: -18.85 (-40.83 to 3.12)*
*   big shows v CDI3*, 2019: 0.63 (-19.56 to 20.82)
*   big shows v CDI3*, 2020: 8.53 (-16.57 to 33.62)
*   big shows v CDI3*, 2021: -18.50 (-42.21 to 5.21)
*   big shows v CDI3*, 2023: -62.43 (-80.74 to -44.12)**
*   big shows v CDI3*, 2024: -8.58 (-29.42 to 12.25)
*   big shows v CDI3*, 2025: 4.28 (-17.12 to 25.69)
*   big shows v CDI3*, 2026: -0.40 (-20.94 to 20.14)

/*----------------------------------------------------------------------------
  6C  The freestyle and the Special separately, only shows that held that class:
      all shows, shows in the US or Europe, only the US, only Europe. The US alone is
      too small to read (9 pairs at big shows in 2022 and 8 in 2023, fewer than 5 in
      some earlier years), so ignore its stars and its years before 2021.
----------------------------------------------------------------------------*/
foreach k in f s {
    local kn = cond("`k'" == "f", "freestyle", "Special")
    foreach a in "all shows" "US + Europe" "US" "Europe" {
        quietly {
            use "$data/part6_pairs.dta", clear
            keep if held_`k'
            if "`a'" == "US + Europe" keep if inus | europe
            if "`a'" == "US" keep if inus
            if "`a'" == "Europe" keep if europe
            gen double share = 100 * went_`k'
        }
        foreach y in 2022 2023 2024 {
            forvalues g = 0/1 {
                quietly summarize share if cy == `y' & big == `g'
                local w = cond(`g', "big shows", "CDI3*")
                display as text "RESULT 6C `kn', `a', `w' `y': " as result %5.1f r(mean) as text "% of " as result r(N) as text " pairs went on"
            }
        }
        mkev big 2014 2026 2022
        quietly regress share $EV big i.cy, vce(cluster rid)
        postev 6C "`kn', `a'" 0
    }
}
* Expect:
*   freestyle, all shows, CDI3* 2022: 46.3% of 214 pairs went on
*   freestyle, all shows, big shows 2022: 43.9% of 41 pairs went on
*   freestyle, all shows, CDI3* 2023: 42.7% of 260 pairs went on
*   freestyle, all shows, big shows 2023: 0.0% of 36 pairs went on
*   freestyle, all shows, CDI3* 2024: 50.0% of 274 pairs went on
*   freestyle, all shows, big shows 2024: 40.4% of 52 pairs went on
*   freestyle, all shows, 2014: -17.11 (-37.33 to 3.11)*
*   freestyle, all shows, 2015: -8.80 (-28.88 to 11.28)
*   freestyle, all shows, 2016: 5.19 (-15.51 to 25.89)
*   freestyle, all shows, 2017: -8.29 (-30.21 to 13.63)
*   freestyle, all shows, 2018: -19.38 (-41.14 to 2.38)*
*   freestyle, all shows, 2019: 17.32 (-4.19 to 38.84)
*   freestyle, all shows, 2020: 11.30 (-16.59 to 39.19)
*   freestyle, all shows, 2021: -16.19 (-39.44 to 7.06)
*   freestyle, all shows, 2023: -40.33 (-59.14 to -21.53)**
*   freestyle, all shows, 2024: -7.26 (-29.40 to 14.88)
*   freestyle, all shows, 2025: 15.08 (-8.84 to 38.99)
*   freestyle, all shows, 2026: -2.08 (-25.93 to 21.77)
*   freestyle, US + Europe, CDI3* 2022: 46.8% of 205 pairs went on
*   freestyle, US + Europe, big shows 2022: 45.0% of 40 pairs went on
*   freestyle, US + Europe, CDI3* 2023: 42.5% of 240 pairs went on
*   freestyle, US + Europe, big shows 2023: 0.0% of 33 pairs went on
*   freestyle, US + Europe, CDI3* 2024: 46.8% of 235 pairs went on
*   freestyle, US + Europe, big shows 2024: 42.0% of 50 pairs went on
*   freestyle, US + Europe, 2014: -12.59 (-33.31 to 8.12)
*   freestyle, US + Europe, 2015: -7.77 (-28.40 to 12.87)
*   freestyle, US + Europe, 2016: 8.62 (-12.45 to 29.68)
*   freestyle, US + Europe, 2017: -4.50 (-26.81 to 17.82)
*   freestyle, US + Europe, 2018: -16.94 (-39.14 to 5.25)
*   freestyle, US + Europe, 2019: 12.72 (-9.75 to 35.19)
*   freestyle, US + Europe, 2020: 3.94 (-34.01 to 41.88)
*   freestyle, US + Europe, 2021: -16.06 (-39.64 to 7.53)
*   freestyle, US + Europe, 2023: -40.67 (-60.07 to -21.28)**
*   freestyle, US + Europe, 2024: -2.98 (-25.59 to 19.64)
*   freestyle, US + Europe, 2025: 17.58 (-6.56 to 41.72)
*   freestyle, US + Europe, 2026: 2.80 (-21.46 to 27.05)
*   freestyle, US, CDI3* 2022: 79.3% of 29 pairs went on
*   freestyle, US, big shows 2022: 88.9% of 9 pairs went on
*   freestyle, US, CDI3* 2023: 61.9% of 63 pairs went on
*   freestyle, US, big shows 2023: 0.0% of 8 pairs went on
*   freestyle, US, CDI3* 2024: 61.0% of 59 pairs went on
*   freestyle, US, big shows 2024: 50.0% of 10 pairs went on
*   freestyle, US, 2014: -56.80 (-88.19 to -25.41)**
*   freestyle, US, 2015: -47.67 (-78.63 to -16.72)**
*   freestyle, US, 2016: -11.58 (-56.46 to 33.31)
*   freestyle, US, 2017: -48.60 (-78.60 to -18.60)**
*   freestyle, US, 2018: 12.24 (-16.93 to 41.41)
*   freestyle, US, 2019: 17.25 (-12.55 to 47.05)
*   freestyle, US, 2020: 19.59 (-11.76 to 50.94)
*   freestyle, US, 2021: -26.89 (-72.09 to 18.32)
*   freestyle, US, 2023: -71.48 (-101.11 to -41.85)**
*   freestyle, US, 2024: -20.60 (-62.60 to 21.41)
*   freestyle, US, 2025: -1.94 (-42.13 to 38.25)
*   freestyle, US, 2026: 9.40 (-28.92 to 47.72)
*   freestyle, Europe, CDI3* 2022: 41.5% of 176 pairs went on
*   freestyle, Europe, big shows 2022: 32.3% of 31 pairs went on
*   freestyle, Europe, CDI3* 2023: 35.6% of 177 pairs went on
*   freestyle, Europe, big shows 2023: 0.0% of 25 pairs went on
*   freestyle, Europe, CDI3* 2024: 42.0% of 176 pairs went on
*   freestyle, Europe, big shows 2024: 40.0% of 40 pairs went on
*   freestyle, Europe, 2014: -3.28 (-24.96 to 18.40)
*   freestyle, Europe, 2015: -0.39 (-21.53 to 20.75)
*   freestyle, Europe, 2016: 17.73 (-4.75 to 40.20)
*   freestyle, Europe, 2017: 4.67 (-18.43 to 27.77)
*   freestyle, Europe, 2018: -2.33 (-25.31 to 20.65)
*   freestyle, Europe, 2019: 23.81 (0.10 to 47.53)**
*   freestyle, Europe, 2020: -7.04 (-47.55 to 33.48)
*   freestyle, Europe, 2021: -8.36 (-34.95 to 18.23)
*   freestyle, Europe, 2023: -26.37 (-45.99 to -6.75)**
*   freestyle, Europe, 2024: 7.17 (-17.73 to 32.08)
*   freestyle, Europe, 2025: 26.32 (-2.57 to 55.22)*
*   freestyle, Europe, 2026: 2.40 (-24.35 to 29.14)
*   Special, all shows, CDI3* 2022: 30.2% of 212 pairs went on
*   Special, all shows, big shows 2022: 27.9% of 43 pairs went on
*   Special, all shows, CDI3* 2023: 42.4% of 302 pairs went on
*   Special, all shows, big shows 2023: 9.8% of 41 pairs went on
*   Special, all shows, CDI3* 2024: 34.5% of 351 pairs went on
*   Special, all shows, big shows 2024: 19.6% of 46 pairs went on
*   Special, all shows, 2014: -3.35 (-22.74 to 16.05)
*   Special, all shows, 2015: -13.50 (-32.61 to 5.61)
*   Special, all shows, 2016: -7.99 (-29.11 to 13.12)
*   Special, all shows, 2017: -6.90 (-28.47 to 14.66)
*   Special, all shows, 2018: -6.28 (-27.10 to 14.54)
*   Special, all shows, 2019: -11.81 (-30.94 to 7.31)
*   Special, all shows, 2020: 11.39 (-16.70 to 39.48)
*   Special, all shows, 2021: -2.84 (-25.23 to 19.54)
*   Special, all shows, 2023: -30.35 (-49.89 to -10.80)**
*   Special, all shows, 2024: -12.63 (-33.00 to 7.75)
*   Special, all shows, 2025: -15.08 (-37.84 to 7.68)
*   Special, all shows, 2026: 1.98 (-21.00 to 24.97)
*   Special, US + Europe, CDI3* 2022: 28.9% of 201 pairs went on
*   Special, US + Europe, big shows 2022: 26.2% of 42 pairs went on
*   Special, US + Europe, CDI3* 2023: 39.4% of 274 pairs went on
*   Special, US + Europe, big shows 2023: 10.5% of 38 pairs went on
*   Special, US + Europe, CDI3* 2024: 31.9% of 317 pairs went on
*   Special, US + Europe, big shows 2024: 15.9% of 44 pairs went on
*   Special, US + Europe, 2014: -7.28 (-26.51 to 11.95)
*   Special, US + Europe, 2015: -13.84 (-32.92 to 5.25)
*   Special, US + Europe, 2016: -5.65 (-26.84 to 15.55)
*   Special, US + Europe, 2017: -7.37 (-28.21 to 13.48)
*   Special, US + Europe, 2018: -2.88 (-23.77 to 18.01)
*   Special, US + Europe, 2019: -10.20 (-29.55 to 9.16)
*   Special, US + Europe, 2020: -24.19 (-42.14 to -6.24)**
*   Special, US + Europe, 2021: -2.04 (-24.28 to 20.20)
*   Special, US + Europe, 2023: -26.22 (-45.84 to -6.61)**
*   Special, US + Europe, 2024: -13.29 (-33.33 to 6.76)
*   Special, US + Europe, 2025: -13.72 (-36.51 to 9.06)
*   Special, US + Europe, 2026: 1.57 (-21.84 to 24.98)
*   Special, US, CDI3* 2022: 3.6% of 28 pairs went on
*   Special, US, big shows 2022: 11.1% of 9 pairs went on
*   Special, US, CDI3* 2023: 29.2% of 72 pairs went on
*   Special, US, big shows 2023: 0.0% of 8 pairs went on
*   Special, US, CDI3* 2024: 25.3% of 79 pairs went on
*   Special, US, big shows 2024: 20.0% of 10 pairs went on
*   Special, US, 2014: 57.46 (30.88 to 84.04)**
*   Special, US, 2015: 55.50 (29.07 to 81.94)**
*   Special, US, 2016: -1.08 (-42.75 to 40.60)
*   Special, US, 2017: -57.54 (-83.95 to -31.13)**
*   Special, US, 2018: -31.83 (-56.32 to -7.33)**
*   Special, US, 2019: -25.32 (-50.68 to 0.04)*
*   Special, US, 2020: -30.94 (-56.33 to -5.56)**
*   Special, US, 2021: 15.54 (-18.52 to 49.59)
*   Special, US, 2023: -36.71 (-61.78 to -11.63)**
*   Special, US, 2024: -12.86 (-47.42 to 21.71)
*   Special, US, 2025: -8.27 (-46.98 to 30.43)
*   Special, US, 2026: -30.02 (-65.24 to 5.20)*
*   Special, Europe, CDI3* 2022: 32.9% of 173 pairs went on
*   Special, Europe, big shows 2022: 30.3% of 33 pairs went on
*   Special, Europe, CDI3* 2023: 43.1% of 202 pairs went on
*   Special, Europe, big shows 2023: 13.3% of 30 pairs went on
*   Special, Europe, CDI3* 2024: 34.0% of 238 pairs went on
*   Special, Europe, big shows 2024: 14.7% of 34 pairs went on
*   Special, Europe, 2014: -9.26 (-31.05 to 12.53)
*   Special, Europe, 2015: -14.96 (-36.77 to 6.86)
*   Special, Europe, 2016: -7.31 (-31.31 to 16.69)
*   Special, Europe, 2017: -2.59 (-26.02 to 20.83)
*   Special, Europe, 2018: -4.41 (-28.15 to 19.32)
*   Special, Europe, 2019: -12.08 (-34.21 to 10.04)
*   Special, Europe, 2020: -26.86 (-48.67 to -5.06)**
*   Special, Europe, 2021: -13.95 (-37.15 to 9.24)
*   Special, Europe, 2023: -27.09 (-50.09 to -4.10)**
*   Special, Europe, 2024: -16.68 (-40.33 to 6.96)
*   Special, Europe, 2025: -19.10 (-46.08 to 7.87)
*   Special, Europe, 2026: 6.38 (-20.54 to 33.29)

/*----------------------------------------------------------------------------
  6D  Did the scores go up? The low end (the score 9 in 10 rides beat, quantile
      regression) and the average, big shows compared to CDI3*, change since 2022.
      The freestyle and the Special: all shows, US or Europe, only the US, only Europe.
----------------------------------------------------------------------------*/
quietly {
    use "$data/part6_rides.dta", clear
    keep if cls != "g"
    gen double at65 = 100 * (pct >= 65)
    lowscore low "cls big cy"
    collapse (mean) low avg = pct at65, by(cls big cy)
    save "$data/part6_score_trends.dta", replace
    keep if inrange(cy, 2020, 2024)
    sort cls big cy
}
forvalues i = 1/20 {
    display as text "RESULT 6D " cond(cls[`i'] == "f", "freestyle", "Special") ", " cond(big[`i'], "big shows", "CDI3*") " " cy[`i'] ": 9 in 10 beat " as result %5.1f low[`i'] as text ", average " as result %5.1f avg[`i'] as text ", at 65% or higher " as result %5.1f at65[`i'] as text "%"
}
foreach k in f s {
    local kn = cond("`k'" == "f", "freestyle", "Special")
    foreach a in "all shows" "US + Europe" "US" "Europe" {
        quietly {
            use "$data/part6_rides.dta", clear
            keep if cls == "`k'"
            if "`a'" == "US + Europe" keep if inus | europe
            if "`a'" == "US" keep if inus
            if "`a'" == "Europe" keep if europe
        }
        mkev big 2014 2026 2022
        lowend 6D "`kn' low end, `a'" .1001 big cy 30
        quietly regress pct $EV big i.cy, vce(cluster rid)
        postev 6D "`kn' average, `a'" 0
    }
}
* Expect (the ranges of the low end can move a little with other resamples):
*   freestyle, CDI3* 2020: 9 in 10 beat 66.0, average 71.3, at 65% or higher 94.6%
*   freestyle, CDI3* 2021: 9 in 10 beat 66.4, average 71.5, at 65% or higher 95.5%
*   freestyle, CDI3* 2022: 9 in 10 beat 66.9, average 71.5, at 65% or higher 96.3%
*   freestyle, CDI3* 2023: 9 in 10 beat 67.3, average 71.7, at 65% or higher 97.8%
*   freestyle, CDI3* 2024: 9 in 10 beat 66.1, average 70.7, at 65% or higher 94.4%
*   freestyle, big shows 2020: 9 in 10 beat 68.5, average 73.2, at 65% or higher 97.3%
*   freestyle, big shows 2021: 9 in 10 beat 68.3, average 75.1, at 65% or higher 98.5%
*   freestyle, big shows 2022: 9 in 10 beat 69.2, average 74.8, at 65% or higher 98.0%
*   freestyle, big shows 2023: 9 in 10 beat 70.1, average 75.0, at 65% or higher 99.2%
*   freestyle, big shows 2024: 9 in 10 beat 69.1, average 74.2, at 65% or higher 99.6%
*   Special, CDI3* 2020: 9 in 10 beat 62.4, average 67.5, at 65% or higher 72.2%
*   Special, CDI3* 2021: 9 in 10 beat 63.0, average 67.9, at 65% or higher 78.3%
*   Special, CDI3* 2022: 9 in 10 beat 63.5, average 67.4, at 65% or higher 78.6%
*   Special, CDI3* 2023: 9 in 10 beat 62.9, average 66.8, at 65% or higher 71.1%
*   Special, CDI3* 2024: 9 in 10 beat 62.4, average 66.8, at 65% or higher 72.1%
*   Special, big shows 2020: 9 in 10 beat 64.8, average 70.8, at 65% or higher 88.2%
*   Special, big shows 2021: 9 in 10 beat 65.4, average 70.5, at 65% or higher 92.1%
*   Special, big shows 2022: 9 in 10 beat 65.5, average 69.7, at 65% or higher 91.8%
*   Special, big shows 2023: 9 in 10 beat 66.2, average 69.8, at 65% or higher 96.1%
*   Special, big shows 2024: 9 in 10 beat 65.8, average 70.0, at 65% or higher 93.4%
*   freestyle low end, all shows, 2014: 0.83 (-0.71 to 2.37)
*   freestyle low end, all shows, 2015: 0.04 (-1.70 to 1.78)
*   freestyle low end, all shows, 2016: -0.21 (-1.67 to 1.24)
*   freestyle low end, all shows, 2017: -0.52 (-2.08 to 1.05)
*   freestyle low end, all shows, 2018: -0.37 (-1.76 to 1.01)
*   freestyle low end, all shows, 2019: -0.70 (-2.03 to 0.63)
*   freestyle low end, all shows, 2020: 0.14 (-1.74 to 2.02)
*   freestyle low end, all shows, 2021: -0.50 (-2.08 to 1.08)
*   freestyle low end, all shows, 2023: 0.43 (-1.41 to 2.27)
*   freestyle low end, all shows, 2024: 0.59 (-0.96 to 2.14)
*   freestyle low end, all shows, 2025: 0.52 (-0.90 to 1.93)
*   freestyle low end, all shows, 2026: -0.26 (-1.79 to 1.27)
*   freestyle average, all shows, 2014: 0.55 (-0.48 to 1.59)
*   freestyle average, all shows, 2015: -0.73 (-1.72 to 0.25)
*   freestyle average, all shows, 2016: -0.40 (-1.37 to 0.58)
*   freestyle average, all shows, 2017: -0.22 (-1.20 to 0.76)
*   freestyle average, all shows, 2018: 0.01 (-1.04 to 1.06)
*   freestyle average, all shows, 2019: -0.97 (-1.98 to 0.05)*
*   freestyle average, all shows, 2020: -1.46 (-2.73 to -0.19)**
*   freestyle average, all shows, 2021: 0.24 (-0.75 to 1.23)
*   freestyle average, all shows, 2023: -0.05 (-0.97 to 0.87)
*   freestyle average, all shows, 2024: 0.23 (-0.75 to 1.20)
*   freestyle average, all shows, 2025: 0.20 (-0.85 to 1.24)
*   freestyle average, all shows, 2026: -0.40 (-1.54 to 0.74)
*   freestyle low end, US + Europe, 2014: 0.63 (-1.01 to 2.27)
*   freestyle low end, US + Europe, 2015: -0.07 (-1.52 to 1.38)
*   freestyle low end, US + Europe, 2016: -0.42 (-1.85 to 1.01)
*   freestyle low end, US + Europe, 2017: -0.87 (-2.71 to 0.97)
*   freestyle low end, US + Europe, 2018: -0.35 (-1.89 to 1.18)
*   freestyle low end, US + Europe, 2019: -0.78 (-2.20 to 0.64)
*   freestyle low end, US + Europe, 2020: 0.11 (-2.15 to 2.36)
*   freestyle low end, US + Europe, 2021: -0.17 (-2.13 to 1.80)
*   freestyle low end, US + Europe, 2023: -0.27 (-2.17 to 1.64)
*   freestyle low end, US + Europe, 2024: 0.25 (-1.36 to 1.86)
*   freestyle low end, US + Europe, 2025: 0.42 (-1.13 to 1.98)
*   freestyle low end, US + Europe, 2026: -0.59 (-2.69 to 1.51)
*   freestyle average, US + Europe, 2014: 0.58 (-0.49 to 1.65)
*   freestyle average, US + Europe, 2015: -0.66 (-1.68 to 0.37)
*   freestyle average, US + Europe, 2016: -0.44 (-1.44 to 0.55)
*   freestyle average, US + Europe, 2017: -0.26 (-1.25 to 0.74)
*   freestyle average, US + Europe, 2018: 0.01 (-1.05 to 1.07)
*   freestyle average, US + Europe, 2019: -0.60 (-1.65 to 0.45)
*   freestyle average, US + Europe, 2020: -1.23 (-2.67 to 0.21)*
*   freestyle average, US + Europe, 2021: 0.40 (-0.61 to 1.41)
*   freestyle average, US + Europe, 2023: -0.06 (-1.01 to 0.90)
*   freestyle average, US + Europe, 2024: 0.29 (-0.70 to 1.29)
*   freestyle average, US + Europe, 2025: 0.24 (-0.83 to 1.32)
*   freestyle average, US + Europe, 2026: -0.76 (-1.94 to 0.43)
*   freestyle low end, US, 2014: 2.63 (-4.70 to 9.95)
*   freestyle low end, US, 2015: 4.73 (-0.05 to 9.50)*
*   freestyle low end, US, 2016: 1.33 (-3.48 to 6.13)
*   freestyle low end, US, 2017: 5.08 (0.72 to 9.43)**
*   freestyle low end, US, 2018: 3.90 (-0.75 to 8.55)
*   freestyle low end, US, 2019: 4.23 (0.09 to 8.37)**
*   freestyle low end, US, 2020: 1.27 (-4.58 to 7.11)
*   freestyle low end, US, 2021: 0.41 (-5.23 to 6.04)
*   freestyle low end, US, 2023: 2.88 (-2.03 to 7.78)
*   freestyle low end, US, 2024: -1.42 (-6.34 to 3.49)
*   freestyle low end, US, 2025: 0.32 (-4.13 to 4.76)
*   freestyle low end, US, 2026: 0.18 (-4.65 to 5.01)
*   freestyle average, US, 2014: 0.99 (-1.54 to 3.53)
*   freestyle average, US, 2015: 0.64 (-1.73 to 3.01)
*   freestyle average, US, 2016: 0.44 (-1.99 to 2.88)
*   freestyle average, US, 2017: 1.93 (-0.97 to 4.83)
*   freestyle average, US, 2018: 2.15 (-0.65 to 4.95)
*   freestyle average, US, 2019: 0.14 (-2.21 to 2.48)
*   freestyle average, US, 2020: -2.10 (-4.71 to 0.50)
*   freestyle average, US, 2021: 0.73 (-2.05 to 3.51)
*   freestyle average, US, 2023: 0.79 (-1.17 to 2.74)
*   freestyle average, US, 2024: -0.57 (-3.13 to 1.99)
*   freestyle average, US, 2025: 0.46 (-1.60 to 2.51)
*   freestyle average, US, 2026: -1.36 (-3.57 to 0.85)
*   freestyle low end, Europe, 2014: 0.00 (-1.38 to 1.38)
*   freestyle low end, Europe, 2015: -1.17 (-2.71 to 0.36)
*   freestyle low end, Europe, 2016: -1.25 (-2.67 to 0.17)*
*   freestyle low end, Europe, 2017: -1.97 (-3.72 to -0.22)**
*   freestyle low end, Europe, 2018: -1.56 (-2.88 to -0.24)**
*   freestyle low end, Europe, 2019: -1.69 (-3.08 to -0.30)**
*   freestyle low end, Europe, 2020: -1.07 (-2.92 to 0.78)
*   freestyle low end, Europe, 2021: -1.30 (-3.11 to 0.52)
*   freestyle low end, Europe, 2023: -1.08 (-2.69 to 0.53)
*   freestyle low end, Europe, 2024: 0.12 (-1.84 to 2.09)
*   freestyle low end, Europe, 2025: -0.68 (-2.18 to 0.82)
*   freestyle low end, Europe, 2026: -1.30 (-3.35 to 0.74)
*   freestyle average, Europe, 2014: 0.17 (-0.98 to 1.33)
*   freestyle average, Europe, 2015: -1.17 (-2.26 to -0.09)**
*   freestyle average, Europe, 2016: -0.94 (-1.98 to 0.11)*
*   freestyle average, Europe, 2017: -0.94 (-1.94 to 0.07)*
*   freestyle average, Europe, 2018: -0.78 (-1.82 to 0.27)
*   freestyle average, Europe, 2019: -1.13 (-2.19 to -0.07)**
*   freestyle average, Europe, 2020: -1.36 (-2.88 to 0.15)*
*   freestyle average, Europe, 2021: -0.22 (-1.25 to 0.81)
*   freestyle average, Europe, 2023: -0.48 (-1.48 to 0.52)
*   freestyle average, Europe, 2024: 0.09 (-0.97 to 1.16)
*   freestyle average, Europe, 2025: -0.12 (-1.34 to 1.10)
*   freestyle average, Europe, 2026: -0.80 (-2.12 to 0.51)
*   Special low end, all shows, 2014: 0.36 (-1.27 to 2.00)
*   Special low end, all shows, 2015: -0.23 (-1.42 to 0.96)
*   Special low end, all shows, 2016: 0.63 (-0.75 to 2.02)
*   Special low end, all shows, 2017: -0.16 (-1.60 to 1.29)
*   Special low end, all shows, 2018: 0.81 (-0.39 to 2.02)
*   Special low end, all shows, 2019: 0.56 (-0.88 to 2.00)
*   Special low end, all shows, 2020: 0.41 (-1.53 to 2.35)
*   Special low end, all shows, 2021: 0.35 (-1.04 to 1.74)
*   Special low end, all shows, 2023: 1.36 (0.21 to 2.50)**
*   Special low end, all shows, 2024: 1.36 (0.01 to 2.71)**
*   Special low end, all shows, 2025: 1.14 (-0.26 to 2.54)
*   Special low end, all shows, 2026: 0.19 (-1.29 to 1.66)
*   Special average, all shows, 2014: 0.46 (-0.45 to 1.38)
*   Special average, all shows, 2015: -0.20 (-0.96 to 0.57)
*   Special average, all shows, 2016: 0.36 (-0.50 to 1.22)
*   Special average, all shows, 2017: 0.39 (-0.38 to 1.17)
*   Special average, all shows, 2018: 0.52 (-0.29 to 1.33)
*   Special average, all shows, 2019: 0.46 (-0.36 to 1.28)
*   Special average, all shows, 2020: 1.01 (-0.21 to 2.24)
*   Special average, all shows, 2021: 0.37 (-0.45 to 1.19)
*   Special average, all shows, 2023: 0.70 (0.03 to 1.36)**
*   Special average, all shows, 2024: 0.91 (0.22 to 1.61)**
*   Special average, all shows, 2025: 0.57 (-0.19 to 1.34)
*   Special average, all shows, 2026: 0.58 (-0.23 to 1.40)
*   Special low end, US + Europe, 2014: 0.48 (-1.16 to 2.12)
*   Special low end, US + Europe, 2015: -0.23 (-1.44 to 0.99)
*   Special low end, US + Europe, 2016: 0.85 (-0.52 to 2.21)
*   Special low end, US + Europe, 2017: -0.04 (-1.42 to 1.34)
*   Special low end, US + Europe, 2018: 0.91 (-0.38 to 2.21)
*   Special low end, US + Europe, 2019: 0.68 (-0.94 to 2.31)
*   Special low end, US + Europe, 2020: 1.17 (-0.82 to 3.16)
*   Special low end, US + Europe, 2021: 0.49 (-0.80 to 1.77)
*   Special low end, US + Europe, 2023: 1.15 (-0.19 to 2.50)*
*   Special low end, US + Europe, 2024: 1.47 (0.09 to 2.84)**
*   Special low end, US + Europe, 2025: 1.27 (-0.21 to 2.76)*
*   Special low end, US + Europe, 2026: 0.41 (-0.99 to 1.81)
*   Special average, US + Europe, 2014: 0.55 (-0.37 to 1.48)
*   Special average, US + Europe, 2015: -0.24 (-1.01 to 0.54)
*   Special average, US + Europe, 2016: 0.44 (-0.43 to 1.31)
*   Special average, US + Europe, 2017: 0.44 (-0.34 to 1.22)
*   Special average, US + Europe, 2018: 0.55 (-0.27 to 1.37)
*   Special average, US + Europe, 2019: 0.53 (-0.31 to 1.36)
*   Special average, US + Europe, 2020: 1.62 (0.32 to 2.92)**
*   Special average, US + Europe, 2021: 0.46 (-0.37 to 1.28)
*   Special average, US + Europe, 2023: 0.61 (-0.07 to 1.29)*
*   Special average, US + Europe, 2024: 0.99 (0.29 to 1.70)**
*   Special average, US + Europe, 2025: 0.65 (-0.13 to 1.43)
*   Special average, US + Europe, 2026: 0.67 (-0.15 to 1.49)
*   Special low end, US, 2014: 2.58 (-1.62 to 6.79)
*   Special low end, US, 2015: 1.29 (-3.04 to 5.62)
*   Special low end, US, 2016: 1.72 (-2.58 to 6.03)
*   Special low end, US, 2017: 2.86 (-0.38 to 6.10)*
*   Special low end, US, 2018: 3.74 (0.41 to 7.08)**
*   Special low end, US, 2019: 3.48 (-0.17 to 7.13)*
*   Special low end, US, 2020: 2.40 (-2.35 to 7.15)
*   Special low end, US, 2021: 2.31 (-1.56 to 6.19)
*   Special low end, US, 2023: 1.46 (-2.58 to 5.49)
*   Special low end, US, 2024: 3.66 (0.58 to 6.73)**
*   Special low end, US, 2025: 1.63 (-2.42 to 5.69)
*   Special low end, US, 2026: -3.34 (-9.57 to 2.88)
*   Special average, US, 2014: 1.01 (-1.18 to 3.20)
*   Special average, US, 2015: 0.90 (-1.25 to 3.05)
*   Special average, US, 2016: -0.35 (-2.44 to 1.73)
*   Special average, US, 2017: 2.13 (-0.21 to 4.48)*
*   Special average, US, 2018: 1.99 (0.25 to 3.73)**
*   Special average, US, 2019: 1.08 (-1.13 to 3.29)
*   Special average, US, 2020: 2.35 (0.21 to 4.48)**
*   Special average, US, 2021: 1.85 (0.05 to 3.65)**
*   Special average, US, 2023: 1.23 (-0.53 to 3.00)
*   Special average, US, 2024: 2.51 (0.75 to 4.27)**
*   Special average, US, 2025: -0.47 (-2.94 to 2.01)
*   Special average, US, 2026: -0.73 (-3.42 to 1.96)
*   Special low end, Europe, 2014: 0.19 (-1.13 to 1.52)
*   Special low end, Europe, 2015: -0.56 (-1.56 to 0.44)
*   Special low end, Europe, 2016: 0.31 (-1.00 to 1.62)
*   Special low end, Europe, 2017: -0.72 (-1.96 to 0.51)
*   Special low end, Europe, 2018: -0.69 (-1.70 to 0.31)
*   Special low end, Europe, 2019: -0.28 (-1.52 to 0.95)
*   Special low end, Europe, 2020: -1.08 (-2.89 to 0.73)
*   Special low end, Europe, 2021: -0.77 (-2.24 to 0.69)
*   Special low end, Europe, 2023: 0.64 (-0.27 to 1.55)
*   Special low end, Europe, 2024: 0.43 (-0.79 to 1.65)
*   Special low end, Europe, 2025: 0.71 (-0.54 to 1.96)
*   Special low end, Europe, 2026: 0.04 (-1.41 to 1.49)
*   Special average, Europe, 2014: 0.59 (-0.35 to 1.54)
*   Special average, Europe, 2015: -0.26 (-1.04 to 0.52)
*   Special average, Europe, 2016: 0.52 (-0.37 to 1.42)
*   Special average, Europe, 2017: 0.30 (-0.49 to 1.08)
*   Special average, Europe, 2018: 0.03 (-0.83 to 0.88)
*   Special average, Europe, 2019: 0.07 (-0.80 to 0.94)
*   Special average, Europe, 2020: 0.73 (-0.75 to 2.21)
*   Special average, Europe, 2021: 0.03 (-0.86 to 0.91)
*   Special average, Europe, 2023: 0.23 (-0.46 to 0.92)
*   Special average, Europe, 2024: 0.49 (-0.20 to 1.17)
*   Special average, Europe, 2025: 0.45 (-0.33 to 1.23)
*   Special average, Europe, 2026: 0.57 (-0.25 to 1.40)

/*----------------------------------------------------------------------------
  6E  Compared to the Grand Prix, which everyone could still ride.
      First the Grand Prix scores themselves (big shows v CDI3*), then the freestyle
      and the Special compared to the Grand Prix at the same big shows.
----------------------------------------------------------------------------*/
quietly {
    use "$data/part6_rides.dta", clear
    keep if cls == "g"
}
mkev big 2014 2026 2022
lowend 6E "Grand Prix low end, big v CDI3*" .1001 big cy 30
quietly regress pct $EV big i.cy, vce(cluster rid)
postev 6E "Grand Prix average, big v CDI3*" 0
foreach k in f s {
    local kn = cond("`k'" == "f", "freestyle", "Special")
    quietly {
        use "$data/part6_rides.dta", clear
        keep if big & inlist(cls, "g", "`k'")
        gen byte treat = cls == "`k'"
    }
    mkev treat 2014 2026 2022
    lowend 6E "`kn' v Grand Prix, low end" .1001 treat cy 30
    quietly regress pct $EV treat i.cy, vce(cluster rid)
    postev 6E "`kn' v Grand Prix, average" 0
}
* Expect (the ranges of the low end can move a little with other resamples):
*   Grand Prix low end, big v CDI3*, 2014: 0.50 (-0.63 to 1.63)
*   Grand Prix low end, big v CDI3*, 2015: 0.92 (-0.23 to 2.07)
*   Grand Prix low end, big v CDI3*, 2016: 1.40 (0.21 to 2.59)**
*   Grand Prix low end, big v CDI3*, 2017: 0.42 (-0.73 to 1.57)
*   Grand Prix low end, big v CDI3*, 2018: -0.06 (-1.37 to 1.26)
*   Grand Prix low end, big v CDI3*, 2019: 0.31 (-0.85 to 1.46)
*   Grand Prix low end, big v CDI3*, 2020: 0.05 (-1.58 to 1.67)
*   Grand Prix low end, big v CDI3*, 2021: -0.77 (-2.09 to 0.55)
*   Grand Prix low end, big v CDI3*, 2023: 1.07 (0.01 to 2.12)**
*   Grand Prix low end, big v CDI3*, 2024: 0.63 (-0.47 to 1.74)
*   Grand Prix low end, big v CDI3*, 2025: 0.87 (-0.22 to 1.96)
*   Grand Prix low end, big v CDI3*, 2026: 0.63 (-0.63 to 1.89)
*   Grand Prix average, big v CDI3*, 2014: 0.29 (-0.39 to 0.98)
*   Grand Prix average, big v CDI3*, 2015: 0.16 (-0.50 to 0.83)
*   Grand Prix average, big v CDI3*, 2016: 0.64 (-0.05 to 1.33)*
*   Grand Prix average, big v CDI3*, 2017: 0.22 (-0.47 to 0.91)
*   Grand Prix average, big v CDI3*, 2018: 0.12 (-0.63 to 0.86)
*   Grand Prix average, big v CDI3*, 2019: 0.02 (-0.65 to 0.68)
*   Grand Prix average, big v CDI3*, 2020: -0.59 (-1.51 to 0.33)
*   Grand Prix average, big v CDI3*, 2021: -0.44 (-1.11 to 0.23)
*   Grand Prix average, big v CDI3*, 2023: 0.50 (-0.10 to 1.09)
*   Grand Prix average, big v CDI3*, 2024: 0.32 (-0.27 to 0.92)
*   Grand Prix average, big v CDI3*, 2025: 0.34 (-0.29 to 0.98)
*   Grand Prix average, big v CDI3*, 2026: 0.86 (0.09 to 1.63)**
*   freestyle v Grand Prix, low end, 2014: -0.62 (-2.00 to 0.76)
*   freestyle v Grand Prix, low end, 2015: -1.23 (-2.69 to 0.23)*
*   freestyle v Grand Prix, low end, 2016: -1.35 (-2.60 to -0.11)**
*   freestyle v Grand Prix, low end, 2017: -1.34 (-2.65 to -0.02)**
*   freestyle v Grand Prix, low end, 2018: -0.73 (-2.04 to 0.58)
*   freestyle v Grand Prix, low end, 2019: -0.74 (-1.83 to 0.36)
*   freestyle v Grand Prix, low end, 2020: 0.20 (-1.23 to 1.64)
*   freestyle v Grand Prix, low end, 2021: -0.34 (-1.99 to 1.31)
*   freestyle v Grand Prix, low end, 2023: 0.31 (-1.34 to 1.96)
*   freestyle v Grand Prix, low end, 2024: -0.04 (-1.18 to 1.11)
*   freestyle v Grand Prix, low end, 2025: 0.04 (-1.26 to 1.34)
*   freestyle v Grand Prix, low end, 2026: -0.25 (-1.72 to 1.22)
*   freestyle v Grand Prix, average, 2014: -0.54 (-1.28 to 0.20)
*   freestyle v Grand Prix, average, 2015: -1.45 (-2.16 to -0.74)**
*   freestyle v Grand Prix, average, 2016: -1.57 (-2.20 to -0.93)**
*   freestyle v Grand Prix, average, 2017: -1.37 (-2.03 to -0.71)**
*   freestyle v Grand Prix, average, 2018: -0.70 (-1.46 to 0.06)*
*   freestyle v Grand Prix, average, 2019: -0.70 (-1.41 to 0.01)*
*   freestyle v Grand Prix, average, 2020: -0.89 (-1.81 to 0.03)*
*   freestyle v Grand Prix, average, 2021: 0.15 (-0.57 to 0.87)
*   freestyle v Grand Prix, average, 2023: 0.05 (-0.67 to 0.78)
*   freestyle v Grand Prix, average, 2024: -0.07 (-0.76 to 0.62)
*   freestyle v Grand Prix, average, 2025: 0.38 (-0.34 to 1.10)
*   freestyle v Grand Prix, average, 2026: -0.52 (-1.48 to 0.43)
*   Special v Grand Prix, low end, 2014: 0.01 (-1.34 to 1.37)
*   Special v Grand Prix, low end, 2015: -0.15 (-1.31 to 1.02)
*   Special v Grand Prix, low end, 2016: -0.60 (-1.80 to 0.61)
*   Special v Grand Prix, low end, 2017: -0.73 (-2.05 to 0.59)
*   Special v Grand Prix, low end, 2018: 0.33 (-1.05 to 1.71)
*   Special v Grand Prix, low end, 2019: -0.13 (-1.52 to 1.26)
*   Special v Grand Prix, low end, 2020: 0.25 (-1.52 to 2.03)
*   Special v Grand Prix, low end, 2021: 0.49 (-0.97 to 1.96)
*   Special v Grand Prix, low end, 2023: 0.21 (-1.02 to 1.43)
*   Special v Grand Prix, low end, 2024: 0.37 (-1.01 to 1.76)
*   Special v Grand Prix, low end, 2025: -0.06 (-1.42 to 1.31)
*   Special v Grand Prix, low end, 2026: -0.31 (-1.68 to 1.05)
*   Special v Grand Prix, average, 2014: 0.55 (-0.24 to 1.33)
*   Special v Grand Prix, average, 2015: 0.23 (-0.42 to 0.88)
*   Special v Grand Prix, average, 2016: 0.07 (-0.64 to 0.78)
*   Special v Grand Prix, average, 2017: 0.08 (-0.58 to 0.74)
*   Special v Grand Prix, average, 2018: 0.26 (-0.42 to 0.93)
*   Special v Grand Prix, average, 2019: 0.25 (-0.40 to 0.90)
*   Special v Grand Prix, average, 2020: 1.84 (0.77 to 2.91)**
*   Special v Grand Prix, average, 2021: 0.73 (-0.02 to 1.48)*
*   Special v Grand Prix, average, 2023: -0.05 (-0.67 to 0.58)
*   Special v Grand Prix, average, 2024: 0.84 (0.17 to 1.51)**
*   Special v Grand Prix, average, 2025: 0.16 (-0.55 to 0.87)
*   Special v Grand Prix, average, 2026: -0.13 (-0.82 to 0.56)

/******************************************************************************
  PART 7   LOOK UP YOUR OWN GROUP
  The interactive page and its two combined graphs. Training to Fourth Level uses
  the numbers from 1C, 3B and 4B, and 7D for scores by group. The FEI levels
  use 5B, 5C, 6A to 6D, 7B and 7C: US national shows, Intermediate I to Grand Prix, 2015 to 2023.
******************************************************************************/

/*----------------------------------------------------------------------------
  7A  One row per FEI pair and year: level, division, best score, freestyle or not
----------------------------------------------------------------------------*/
quietly {
    use "$data/rides.dta", clear
    keep if !other & inrange(cy, 2015, 2023)
    bysort pid cy: egen byte rf = max(fs & !nat & !champ)
    keep if !fs & lvn >= 6 & !missing(lvn)
    gen double rode = 100 * rf
    tempfile f7
    save `f7'
    * division = the most common one of the pair's tests that year (ties: amateur, junior, open)
    keep if grp > 0
    collapse (count) n = pct, by(pid cy grp)
    gen double nn = -n
    gen byte tie = cond(grp == 2, 0, grp)
    bysort pid cy (nn tie): keep if _n == 1
    keep pid cy grp
    tempfile div7
    save `div7'
    * the best score at the highest level
    use `f7', clear
    drop grp
    bysort pid cy: egen double top = max(lvn)
    keep if lvn == top
    bysort pid cy: egen double best = max(pct)
    bysort pid cy (seq): keep if _n == 1
    merge m:1 pid cy using `div7', keep(master match) nogen
    gen byte isa = src == "A"
    egen long cell = group(isa lvn)
    keep pid rid cy lvn grp best rode isa cell
    save "$data/part7_fei_pairs.dta", replace
}
quietly count
display as text "RESULT 7A FEI pairs (pair x year): " as result r(N)
* Expect:
*   FEI pairs (pair x year): 12841

/*----------------------------------------------------------------------------
  7B  Share of all FEI pairs riding a freestyle, by group: change since 2018 (the
      dots), and 2019 compared to 2015 to 2018 (the big number under each graph).
      There is no comparison group here, so these are only before and after.
----------------------------------------------------------------------------*/
quietly {
    collapse (mean) rode, by(cy)
}
forvalues i = 4/5 {
    display as text "RESULT 7B all FEI pairs " cy[`i'] ": " as result %5.1f rode[`i'] as text "% rode a freestyle"
}
forvalues x = 1/6 {
    local g : word `x' of "All" "Intermediate I" "Intermediate II" "Grand Prix" "Amateur" "Open"
    quietly {
        use "$data/part7_fei_pairs.dta", clear
        if inrange(`x', 2, 4) keep if lvn == `x' + 4
        if `x' == 5 keep if grp == 2
        if `x' == 6 keep if grp == 3
        gen byte one = 1
    }
    mkev one 2015 2023 2018
    quietly regress rode $EV i.cell, vce(cluster rid)
    postev 7B "FEI `g'" 0
    quietly {
        gen byte on = cy == 2019
        gen byte off = cy >= 2020
        regress rode on off i.cell, vce(cluster rid)
    }
    local b = _b[on]
    local s = _se[on]
    keepone 7B "FEI `g', 2019 v 2015-18" 0 `b' `s' 0
}
* Expect:
*   all FEI pairs 2018: 19.5% rode a freestyle
*   all FEI pairs 2019: 16.4% rode a freestyle
*   FEI All, 2015: 0.19 (-2.73 to 3.11)
*   FEI All, 2016: 0.72 (-2.14 to 3.58)
*   FEI All, 2017: -0.13 (-2.74 to 2.47)
*   FEI All, 2019: -2.83 (-5.30 to -0.36)**
*   FEI All, 2020: -5.39 (-8.00 to -2.77)**
*   FEI All, 2021: -2.12 (-4.82 to 0.58)
*   FEI All, 2022: -1.75 (-4.48 to 0.98)
*   FEI All, 2023: -0.26 (-3.11 to 2.59)
*   FEI All, 2019 v 2015-18: -3.03 (-5.14 to -0.92)**
*   FEI Intermediate I, 2015: -0.60 (-4.54 to 3.35)
*   FEI Intermediate I, 2016: -0.12 (-4.12 to 3.88)
*   FEI Intermediate I, 2017: 0.49 (-3.11 to 4.09)
*   FEI Intermediate I, 2019: -0.92 (-4.43 to 2.59)
*   FEI Intermediate I, 2020: -5.08 (-8.81 to -1.35)**
*   FEI Intermediate I, 2021: -1.36 (-5.11 to 2.39)
*   FEI Intermediate I, 2022: -0.38 (-4.21 to 3.44)
*   FEI Intermediate I, 2023: 1.94 (-2.18 to 6.06)
*   FEI Intermediate I, 2019 v 2015-18: -0.88 (-3.85 to 2.08)
*   FEI Intermediate II, 2015: -2.03 (-8.37 to 4.31)
*   FEI Intermediate II, 2016: -7.09 (-12.28 to -1.91)**
*   FEI Intermediate II, 2017: -2.49 (-8.60 to 3.62)
*   FEI Intermediate II, 2019: -1.28 (-6.64 to 4.08)
*   FEI Intermediate II, 2020: -2.86 (-8.44 to 2.73)
*   FEI Intermediate II, 2021: -0.93 (-7.07 to 5.21)
*   FEI Intermediate II, 2022: -2.34 (-8.01 to 3.33)
*   FEI Intermediate II, 2023: -3.69 (-9.26 to 1.89)
*   FEI Intermediate II, 2019 v 2015-18: 1.34 (-2.81 to 5.49)
*   FEI Grand Prix, 2015: 2.07 (-3.31 to 7.44)
*   FEI Grand Prix, 2016: 3.82 (-1.31 to 8.95)
*   FEI Grand Prix, 2017: -0.24 (-4.95 to 4.48)
*   FEI Grand Prix, 2019: -6.34 (-10.63 to -2.06)**
*   FEI Grand Prix, 2020: -7.35 (-12.12 to -2.57)**
*   FEI Grand Prix, 2021: -3.59 (-8.31 to 1.13)
*   FEI Grand Prix, 2022: -3.38 (-8.24 to 1.47)
*   FEI Grand Prix, 2023: -1.81 (-6.83 to 3.21)
*   FEI Grand Prix, 2019 v 2015-18: -7.77 (-11.44 to -4.11)**
*   FEI Amateur, 2015: -1.40 (-6.80 to 4.00)
*   FEI Amateur, 2016: -2.55 (-7.86 to 2.76)
*   FEI Amateur, 2017: 1.59 (-3.59 to 6.78)
*   FEI Amateur, 2019: -5.34 (-10.09 to -0.59)**
*   FEI Amateur, 2020: -3.08 (-8.46 to 2.30)
*   FEI Amateur, 2021: 2.19 (-3.50 to 7.87)
*   FEI Amateur, 2022: -1.73 (-6.96 to 3.50)
*   FEI Amateur, 2023: 2.81 (-3.02 to 8.63)
*   FEI Amateur, 2019 v 2015-18: -4.78 (-8.62 to -0.95)**
*   FEI Open, 2015: 0.33 (-3.48 to 4.15)
*   FEI Open, 2016: 2.69 (-1.03 to 6.42)
*   FEI Open, 2017: -1.11 (-4.58 to 2.37)
*   FEI Open, 2019: -2.82 (-6.08 to 0.43)*
*   FEI Open, 2020: -7.54 (-10.85 to -4.22)**
*   FEI Open, 2021: -3.97 (-7.35 to -0.60)**
*   FEI Open, 2022: -1.84 (-5.50 to 1.82)
*   FEI Open, 2023: -1.97 (-5.79 to 1.85)
*   FEI Open, 2019 v 2015-18: -3.32 (-6.08 to -0.56)**

/*----------------------------------------------------------------------------
  7C  FEI pairs just under 63% (60 to 63%) compared to 63% or higher.
      Best score at Grand Prix for pairs that rode it, else at Intermediate I or II.
----------------------------------------------------------------------------*/
quietly {
    use `f7', clear
    gen byte gp = lvn == 8
    bysort pid cy: egen byte top = max(gp)
    keep if gp == top
    bysort pid cy: egen double best = max(pct)
    bysort pid cy (seq): keep if _n == 1
    keep if best >= 60
    gen byte under = best < 63
    gen byte band = 2 + (best >= 63) + (best >= 65) + (best >= 68)
    gen byte isa = src == "A"
    egen long cell = group(isa gp band)
    egen long sy = group(isa cy)
}
mkev under 2015 2023 2018
quietly regress rode $EV i.cell i.sy, vce(cluster rid)
postev 7C "FEI just under 63" 0
collapse (mean) rode, by(cy under)
quietly save "$data/part7_fei_lines.dta", replace
quietly reshape wide rode, i(cy) j(under)
forvalues i = 1/9 {
    display as text "RESULT 7C " cy[`i'] ": best score 60 to 63% " as result %5.1f rode1[`i'] as text ", 63% or higher " as result %5.1f rode0[`i']
}
* Expect:
*   FEI just under 63, 2015: 0.63 (-6.50 to 7.76)
*   FEI just under 63, 2016: -0.37 (-7.21 to 6.48)
*   FEI just under 63, 2017: 3.60 (-3.39 to 10.59)
*   FEI just under 63, 2019: -0.68 (-6.59 to 5.23)
*   FEI just under 63, 2020: 5.20 (-1.39 to 11.79)
*   FEI just under 63, 2021: 3.09 (-3.64 to 9.83)
*   FEI just under 63, 2022: 0.08 (-6.70 to 6.86)
*   FEI just under 63, 2023: 6.31 (-0.81 to 13.43)*
*   2015: best score 60 to 63% 14.5, 63% or higher 23.2
*   2016: best score 60 to 63% 14.2, 63% or higher 24.5
*   2017: best score 60 to 63% 16.0, 63% or higher 22.4
*   2018: best score 60 to 63% 12.9, 63% or higher 22.6
*   2019: best score 60 to 63% 10.2, 63% or higher 19.6
*   2020: best score 60 to 63% 11.5, 63% or higher 15.3
*   2021: best score 60 to 63% 13.8, 63% or higher 20.1
*   2022: best score 60 to 63% 11.6, 63% or higher 20.8
*   2023: best score 60 to 63% 17.7, 63% or higher 21.3

/*----------------------------------------------------------------------------
  7D  Scores by rider group and by level: the event studies of 1C (low end) and 1D
      (average) for one group at a time. The score 9 in 10 freestyles beat and the
      average score, compared to regular tests of the same group, change since 2018. A pair's division is its most common one that year.
      Training Level is left out: with 22 to 69 freestyles a year, the low end is
      only a few rides.
----------------------------------------------------------------------------*/
quietly {
    use "$data/scores.dta", clear
    drop grp
    merge m:1 pid cy using "$data/division.dta", keep(master match) nogen
    gen byte lev = lvn
    keep pct rid cy fs cell sy grp lev
    save "$data/part7_scores.dta", replace
}
forvalues i = 1/8 {
    local w : word `i' of "Junior" "Amateur" "Open" "Training" "First" "Second" "Third" "Fourth"
    quietly {
        use "$data/part7_scores.dta", clear
        if `i' <= 3 keep if grp == `i'
        else keep if lev == `i' - 4
        keep if fs
        gen byte one = 1
        collapse (sum) n = one, by(cy)
        summarize n
    }
    display as text "RESULT 7D `w': freestyles a year, fewest " as result r(min) as text ", most " as result r(max)
}
foreach i in 1 2 3 5 6 7 8 {
    local w : word `i' of "Junior" "Amateur" "Open" "Training" "First" "Second" "Third" "Fourth"
    quietly {
        use "$data/part7_scores.dta", clear
        if `i' <= 3 keep if grp == `i'
        else keep if lev == `i' - 4
    }
    mkev fs 2015 2026 2018
    lowend 7D "low end, `w'" .1001 cell sy 40
    quietly regress pct $EV i.cell i.sy, vce(cluster rid)
    postev 7D "average, `w'" 0
    mkafter fs
    lowend 7D "low end, `w', all years" .1001 cell sy 40
    quietly regress pct $EV i.cell i.sy, vce(cluster rid)
    postev 7D "average, `w', all years" 0
}
postclose est
* Expect (the ranges can move a little with other resamples):
*   Junior: freestyles a year, fewest 97, most 190
*   Amateur: freestyles a year, fewest 394, most 916
*   Open: freestyles a year, fewest 280, most 537
*   Training: freestyles a year, fewest 22, most 69
*   First: freestyles a year, fewest 282, most 638
*   Second: freestyles a year, fewest 209, most 538
*   Third: freestyles a year, fewest 334, most 635
*   Fourth: freestyles a year, fewest 236, most 428
*   low end, Junior, 2015: 2.22 (-0.23 to 4.68)*
*   low end, Junior, 2016: 0.24 (-2.39 to 2.87)
*   low end, Junior, 2017: 0.35 (-2.00 to 2.69)
*   low end, Junior, 2019: 0.25 (-2.74 to 3.24)
*   low end, Junior, 2020: 0.43 (-2.30 to 3.16)
*   low end, Junior, 2021: 2.21 (-0.47 to 4.89)
*   low end, Junior, 2022: 1.22 (-1.25 to 3.68)
*   low end, Junior, 2023: 1.75 (-0.25 to 3.74)*
*   low end, Junior, 2024: 1.39 (-0.85 to 3.62)
*   low end, Junior, 2025: 1.81 (-1.49 to 5.11)
*   low end, Junior, 2026: 0.25 (-1.99 to 2.49)
*   average, Junior, 2015: 0.55 (-0.62 to 1.72)
*   average, Junior, 2016: -0.48 (-1.77 to 0.80)
*   average, Junior, 2017: 0.79 (-0.57 to 2.15)
*   average, Junior, 2019: -0.51 (-2.00 to 0.97)
*   average, Junior, 2020: -0.36 (-1.80 to 1.09)
*   average, Junior, 2021: 1.57 (0.17 to 2.98)**
*   average, Junior, 2022: 1.17 (-0.11 to 2.45)*
*   average, Junior, 2023: 0.48 (-0.73 to 1.68)
*   average, Junior, 2024: 0.88 (-0.52 to 2.28)
*   average, Junior, 2025: 0.90 (-0.42 to 2.22)
*   average, Junior, 2026: -0.26 (-1.56 to 1.04)
*   low end, Junior, all years, after v before: 0.26 (-0.80 to 1.31)
*   average, Junior, all years, after v before: 0.28 (-0.34 to 0.90)
*   low end, Amateur, 2015: -0.32 (-1.28 to 0.64)
*   low end, Amateur, 2016: 0.43 (-0.45 to 1.32)
*   low end, Amateur, 2017: -0.23 (-1.16 to 0.69)
*   low end, Amateur, 2019: 0.39 (-0.47 to 1.25)
*   low end, Amateur, 2020: -0.45 (-1.60 to 0.71)
*   low end, Amateur, 2021: 0.57 (-0.43 to 1.56)
*   low end, Amateur, 2022: 0.85 (-0.12 to 1.81)*
*   low end, Amateur, 2023: -0.35 (-1.38 to 0.68)
*   low end, Amateur, 2024: -0.17 (-1.15 to 0.81)
*   low end, Amateur, 2025: 1.03 (-0.01 to 2.08)*
*   low end, Amateur, 2026: 0.77 (-0.55 to 2.10)
*   average, Amateur, 2015: -0.25 (-0.90 to 0.39)
*   average, Amateur, 2016: 0.39 (-0.22 to 1.00)
*   average, Amateur, 2017: -0.23 (-0.79 to 0.33)
*   average, Amateur, 2019: 0.45 (-0.11 to 1.01)
*   average, Amateur, 2020: 0.10 (-0.56 to 0.77)
*   average, Amateur, 2021: 0.58 (-0.02 to 1.19)*
*   average, Amateur, 2022: 0.36 (-0.22 to 0.93)
*   average, Amateur, 2023: -0.66 (-1.22 to -0.09)**
*   average, Amateur, 2024: -0.10 (-0.70 to 0.49)
*   average, Amateur, 2025: 0.36 (-0.27 to 0.99)
*   average, Amateur, 2026: 0.15 (-0.53 to 0.82)
*   low end, Amateur, all years, after v before: 0.33 (-0.16 to 0.81)
*   average, Amateur, all years, after v before: 0.15 (-0.14 to 0.44)
*   low end, Open, 2015: 0.72 (-0.55 to 1.99)
*   low end, Open, 2016: 0.29 (-1.01 to 1.58)
*   low end, Open, 2017: 0.92 (-0.40 to 2.23)
*   low end, Open, 2019: 0.37 (-1.09 to 1.83)
*   low end, Open, 2020: 0.35 (-0.88 to 1.57)
*   low end, Open, 2021: 0.58 (-0.88 to 2.05)
*   low end, Open, 2022: 0.87 (-0.47 to 2.21)
*   low end, Open, 2023: 0.25 (-1.23 to 1.73)
*   low end, Open, 2024: 0.70 (-0.74 to 2.15)
*   low end, Open, 2025: 1.41 (0.04 to 2.78)**
*   low end, Open, 2026: -0.59 (-2.32 to 1.14)
*   average, Open, 2015: -0.19 (-1.10 to 0.71)
*   average, Open, 2016: 0.10 (-0.99 to 1.19)
*   average, Open, 2017: -0.16 (-1.02 to 0.70)
*   average, Open, 2019: -0.45 (-1.33 to 0.43)
*   average, Open, 2020: -0.48 (-1.40 to 0.44)
*   average, Open, 2021: -0.04 (-0.94 to 0.86)
*   average, Open, 2022: -0.01 (-0.90 to 0.88)
*   average, Open, 2023: -0.97 (-1.89 to -0.05)**
*   average, Open, 2024: -0.49 (-1.49 to 0.50)
*   average, Open, 2025: 0.01 (-1.01 to 1.04)
*   average, Open, 2026: -0.51 (-1.71 to 0.69)
*   low end, Open, all years, after v before: 0.13 (-0.46 to 0.73)
*   average, Open, all years, after v before: -0.30 (-0.80 to 0.19)
*   low end, First, 2015: 0.11 (-1.12 to 1.35)
*   low end, First, 2016: 0.23 (-0.84 to 1.29)
*   low end, First, 2017: -0.68 (-1.80 to 0.44)
*   low end, First, 2019: 0.47 (-0.67 to 1.62)
*   low end, First, 2020: -0.56 (-2.20 to 1.08)
*   low end, First, 2021: 0.38 (-1.12 to 1.88)
*   low end, First, 2022: 0.70 (-0.30 to 1.70)
*   low end, First, 2023: -0.91 (-2.16 to 0.34)
*   low end, First, 2024: 0.10 (-1.20 to 1.41)
*   low end, First, 2025: 0.75 (-0.52 to 2.02)
*   low end, First, 2026: 1.06 (-0.45 to 2.56)
*   average, First, 2015: -0.31 (-1.08 to 0.47)
*   average, First, 2016: -0.06 (-0.84 to 0.72)
*   average, First, 2017: -0.09 (-0.80 to 0.62)
*   average, First, 2019: 0.12 (-0.63 to 0.86)
*   average, First, 2020: -0.54 (-1.47 to 0.39)
*   average, First, 2021: 0.39 (-0.38 to 1.15)
*   average, First, 2022: -0.07 (-0.82 to 0.69)
*   average, First, 2023: -1.00 (-1.79 to -0.20)**
*   average, First, 2024: -0.19 (-1.00 to 0.62)
*   average, First, 2025: 0.27 (-0.52 to 1.07)
*   average, First, 2026: 0.24 (-0.60 to 1.08)
*   low end, First, all years, after v before: 0.21 (-0.39 to 0.82)
*   average, First, all years, after v before: -0.01 (-0.43 to 0.40)
*   low end, Second, 2015: -0.11 (-1.98 to 1.77)
*   low end, Second, 2016: -0.72 (-2.11 to 0.68)
*   low end, Second, 2017: -0.53 (-2.15 to 1.09)
*   low end, Second, 2019: -0.29 (-1.61 to 1.03)
*   low end, Second, 2020: -0.95 (-2.54 to 0.65)
*   low end, Second, 2021: 1.20 (-0.06 to 2.46)*
*   low end, Second, 2022: 0.64 (-0.62 to 1.91)
*   low end, Second, 2023: -0.21 (-1.80 to 1.38)
*   low end, Second, 2024: 0.69 (-0.65 to 2.02)
*   low end, Second, 2025: 0.74 (-0.46 to 1.95)
*   low end, Second, 2026: -0.92 (-2.69 to 0.85)
*   average, Second, 2015: 0.86 (-0.21 to 1.93)
*   average, Second, 2016: 0.11 (-0.88 to 1.09)
*   average, Second, 2017: -0.33 (-1.12 to 0.46)
*   average, Second, 2019: 0.18 (-0.70 to 1.06)
*   average, Second, 2020: -0.43 (-1.48 to 0.62)
*   average, Second, 2021: 0.88 (0.04 to 1.73)**
*   average, Second, 2022: 0.73 (-0.12 to 1.57)*
*   average, Second, 2023: -0.21 (-1.01 to 0.60)
*   average, Second, 2024: 0.35 (-0.44 to 1.14)
*   average, Second, 2025: 0.65 (-0.17 to 1.48)
*   average, Second, 2026: -0.47 (-1.36 to 0.43)
*   low end, Second, all years, after v before: 0.54 (-0.13 to 1.21)
*   average, Second, all years, after v before: 0.15 (-0.28 to 0.58)
*   low end, Third, 2015: 0.53 (-1.05 to 2.10)
*   low end, Third, 2016: 0.77 (-0.36 to 1.90)
*   low end, Third, 2017: -0.27 (-1.21 to 0.68)
*   low end, Third, 2019: 0.86 (-0.09 to 1.82)*
*   low end, Third, 2020: 0.90 (-0.26 to 2.06)
*   low end, Third, 2021: 0.94 (-0.27 to 2.15)
*   low end, Third, 2022: 1.37 (0.25 to 2.50)**
*   low end, Third, 2023: 0.93 (-0.03 to 1.89)*
*   low end, Third, 2024: 1.11 (0.06 to 2.16)**
*   low end, Third, 2025: 1.21 (-0.09 to 2.52)*
*   low end, Third, 2026: 1.22 (0.08 to 2.36)**
*   average, Third, 2015: 0.18 (-0.71 to 1.08)
*   average, Third, 2016: 0.38 (-0.50 to 1.25)
*   average, Third, 2017: -0.66 (-1.40 to 0.09)*
*   average, Third, 2019: 0.19 (-0.58 to 0.95)
*   average, Third, 2020: -0.18 (-0.96 to 0.61)
*   average, Third, 2021: 0.65 (-0.14 to 1.44)
*   average, Third, 2022: 0.57 (-0.20 to 1.34)
*   average, Third, 2023: -0.05 (-0.81 to 0.71)
*   average, Third, 2024: 0.02 (-0.75 to 0.78)
*   average, Third, 2025: 0.53 (-0.29 to 1.36)
*   average, Third, 2026: 0.39 (-0.39 to 1.17)
*   low end, Third, all years, after v before: 1.00 (0.44 to 1.56)**
*   average, Third, all years, after v before: 0.34 (-0.07 to 0.74)
*   low end, Fourth, 2015: -0.02 (-1.54 to 1.50)
*   low end, Fourth, 2016: 0.95 (-0.39 to 2.29)
*   low end, Fourth, 2017: 0.34 (-0.93 to 1.61)
*   low end, Fourth, 2019: 1.51 (0.21 to 2.81)**
*   low end, Fourth, 2020: 1.96 (0.39 to 3.53)**
*   low end, Fourth, 2021: 0.68 (-0.88 to 2.23)
*   low end, Fourth, 2022: 1.00 (-0.37 to 2.36)
*   low end, Fourth, 2023: -0.14 (-1.39 to 1.11)
*   low end, Fourth, 2024: 0.40 (-0.93 to 1.72)
*   low end, Fourth, 2025: 1.26 (0.02 to 2.50)**
*   low end, Fourth, 2026: 0.82 (-0.84 to 2.49)
*   average, Fourth, 2015: -0.18 (-1.21 to 0.84)
*   average, Fourth, 2016: 0.89 (-0.07 to 1.85)*
*   average, Fourth, 2017: 0.66 (-0.31 to 1.64)
*   average, Fourth, 2019: 0.51 (-0.36 to 1.38)
*   average, Fourth, 2020: 1.25 (0.19 to 2.30)**
*   average, Fourth, 2021: 1.30 (0.32 to 2.27)**
*   average, Fourth, 2022: 0.81 (-0.12 to 1.73)*
*   average, Fourth, 2023: -0.59 (-1.48 to 0.30)
*   average, Fourth, 2024: 0.02 (-0.89 to 0.94)
*   average, Fourth, 2025: 0.18 (-0.74 to 1.11)
*   average, Fourth, 2026: 0.32 (-0.69 to 1.32)
*   low end, Fourth, all years, after v before: 0.34 (-0.43 to 1.10)
*   average, Fourth, all years, after v before: 0.10 (-0.40 to 0.59)

/*----------------------------------------------------------------------------
  7E  The event study numbers behind the interactive page, in one file
----------------------------------------------------------------------------*/
quietly {
    use "$data/estimates.dta", clear
    keep if inlist(tag, "1C", "1D", "3B", "4B") | inlist(tag, "5B", "5C", "6B", "6C", "6D", "7B", "7C", "7D")
    export delimited using "$data/part7_interactive.csv", replace
}

/*----------------------------------------------------------------------------
  7F  Sample sizes: the numbers behind the "Sample: about ..." line in the notes of
      the graphs and the interactive charts, which round them. A pair is counted once
      each year (in Part 6, once at each show). All years in the graph together.
----------------------------------------------------------------------------*/
quietly {
    use "$data/scores.dta", clear
    count if fs
    local a = r(N)
    count if !fs
    local b = r(N)
    use "$data/allpairs.dta", clear
    count
    local c = r(N)
}
display as text "RESULT 7F Parts 1 and 2: freestyles " as result `a' as text ", regular tests " as result `b' as text ", pairs " as result `c'
quietly {
    use "$data/test3.dta", clear
    count
    local a = r(N)
    count if after
    local b = r(N)
    count if best >= 60
    local c = r(N)
    count if best >= 60 & best < 63
    local d = r(N)
    count if best >= 60 & !missing(grp)
    local e = r(N)
    count if after & !missing(grp)
    local f = 100 * r(N) / `b'
}
display as text "RESULT 7F Parts 3 and 4: pairs on Test 3 " as result `a' as text ", after the rule " as result `b' as text ", at 60% or higher " as result `c' as text ", just under 63% " as result `d'
display as text "RESULT 7F Part 4: pairs at 60% or higher with a known division " as result `e' as text "; division known after the rule (%): " as result %5.0f `f'
forvalues i = 1/8 {
    local w : word `i' of "Junior" "Amateur" "Open" "Training" "First" "Second" "Third" "Fourth"
    quietly {
        use "$data/test3.dta", clear
        if `i' <= 3 count if best >= 60 & grp == `i'
        else count if best >= 60 & lvn == `i' - 4
        local a = r(N)
        use "$data/part7_scores.dta", clear
        if `i' <= 3 keep if grp == `i'
        else keep if lev == `i' - 4
        count if fs
        local b = r(N)
        count if !fs
        local c = r(N)
    }
    display as text "RESULT 7F `w': pairs at 60% or higher " as result `a' as text ", freestyles " as result `b' as text ", regular tests " as result `c'
}
forvalues i = 1/3 {
    local w : word `i' of "US national shows" "US international shows" "Europe"
    quietly {
        use "$data/part5_scores.dta", clear
        count if g == `i'
        local a = r(N)
        use "$data/part5_pairs.dta", clear
        count if g == `i'
        local b = r(N)
    }
    display as text "RESULT 7F Part 5, `w': freestyles " as result `a' as text ", pairs " as result `b'
}
quietly {
    use "$data/part6_rides.dta", clear
    count if cls == "f" & cy >= 2020
    local a = r(N)
    count if cls == "s" & cy >= 2020
    local b = r(N)
}
display as text "RESULT 7F Part 6: freestyles " as result `a' as text ", Specials " as result `b'
quietly {
    use "$data/part6_pairs.dta", clear
    keep if cy >= 2020
}
foreach k in "" "_f" "_s" {
    local w = cond("`k'" == "", "any final class", cond("`k'" == "_f", "shows with a freestyle", "shows with a Special"))
    if "`k'" == "" quietly count
    else quietly count if held`k'
    local a = r(N)
    if "`k'" == "" quietly count if big
    else quietly count if held`k' & big
    display as text "RESULT 7F Part 6, pairs just under 65%, `w': " as result `a' as text ", at big shows " as result r(N)
}
quietly use "$data/part7_fei_pairs.dta", clear
quietly count
local a = r(N)
quietly count if grp == 2
local b = r(N)
quietly count if grp == 3
display as text "RESULT 7F FEI pairs: all " as result `a' as text ", amateur " as result `b' as text ", open " as result r(N)
quietly count if lvn == 6
local a = r(N)
quietly count if lvn == 7
local b = r(N)
quietly count if lvn == 8
display as text "RESULT 7F FEI pairs: Intermediate I " as result `a' as text ", Intermediate II " as result `b' as text ", Grand Prix " as result r(N)
* Expect:
*   Parts 1 and 2: freestyles 21109, regular tests 564737, pairs 124802
*   Parts 3 and 4: pairs on Test 3 85054, after the rule 53776, at 60% or higher 74129, just under 63% 14801
*   Part 4: pairs at 60% or higher with a known division 55817; division known after the rule (%): 68
*   Junior: pairs at 60% or higher 8583, freestyles 1702, regular tests 69975
*   Amateur: pairs at 60% or higher 24284, freestyles 8045, regular tests 206198
*   Open: pairs at 60% or higher 22950, freestyles 4816, regular tests 154757
*   Training: pairs at 60% or higher 21397, freestyles 641, regular tests 156211
*   First: pairs at 60% or higher 20843, freestyles 5948, regular tests 157981
*   Second: pairs at 60% or higher 11551, freestyles 4707, regular tests 94948
*   Third: pairs at 60% or higher 14290, freestyles 5883, regular tests 101056
*   Fourth: pairs at 60% or higher 6048, freestyles 3930, regular tests 54541
*   Part 5, US national shows: freestyles 5464, pairs 9981
*   Part 5, US international shows: freestyles 1702, pairs 1988
*   Part 5, Europe: freestyles 8793, pairs 9981
*   Part 6: freestyles 4222, Specials 7520
*   Part 6, pairs just under 65%, any final class: 2126, at big shows 297
*   Part 6, pairs just under 65%, shows with a freestyle: 1720, at big shows 276
*   Part 6, pairs just under 65%, shows with a Special: 1971, at big shows 274
*   FEI pairs: all 12841, amateur 3186, open 7800
*   FEI pairs: Intermediate I 6402, Intermediate II 1733, Grand Prix 4706

/******************************************************************************
  GRAPHS   the same titles, labels and notes as in the posts
  (a graph that fails never stops the file)
******************************************************************************/
global BG      "255 254 249"
global INK     "31 42 36"
global GREY    "108 111 105"
global GRID    "221 214 200"
global GREEN   "47 84 70"
global RUST    "179 94 58"
global CONTEXT "133 130 123"
global BAND    "235 227 214"
global LIGHT   "207 202 187"
* colors of the years after the rule: rust = clearly below zero (at the 10% level or
* better, so with a star), green = no clear change or higher, gray = before the rule
global SIDE ""
global AP  = uchar(8217)                       // the apostrophe in the short years
global DOT = uchar(183)                        // the dot in "THE FREESTYLE BAR . PART 1"
global CLEAR "Bars show the 95% range: if a bar crosses zero, the change that year isn't clear. "
global STARS "Stars: ** clear at the 5% level, * at the 10% level."
global SRC   "Source: publicly available show results."
capture graph set window fontface "Inter"

* fbyears: puts the year labels in global YEARS, the first one in full and the others short
capture program drop fbyears
program define fbyears
    args first step last
    global YEARS ""
    forvalues v = `first'(`step')`last' {
        local t = cond(`v' == `first', "`v'", "$AP" + substr("`v'", 3, 2))
        global YEARS `"$YEARS `v' "`t'""'
    }
end

* evpanel: one event study panel. Reads the saved estimates.
*   nm = name of the panel, tag and lab = which estimates, ymin ymax ylab = the axis,
*   from to = the shaded years, step = every how many years to label
capture program drop evpanel
program define evpanel
    args nm tag lab ttl ytitle ymin ymax ylab from to first step pool pooly when
    local cap ""
    quietly {
        use "$data/estimates.dta", clear
        * the big number above a small graph (only in the layout with several groups)
        if "`pool'" != "" {
            preserve
            keep if tag == "`tag'" & lab == "`pool'" & y == `pooly'
            local cap = strtrim(string(cond(abs(b[1]) < .05, 0, b[1]), "%5.1f")) + star[1] + " pp `when'"
            restore
        }
        keep if tag == "`tag'" & lab == "`lab'" & y >= `first' & y > 0
        sort y
        local last = y[_N]
        gen byte base = b == 0 & lo == 0 & hi == 0
        gen byte aft = y > `from'
        gen byte rust = aft & b < 0 & star != ""
    }
    fbyears `first' `step' `last'
    local x0 = `first' - .5
    local x1 = `last' + .5
    twoway (scatteri `ymax' `from' `ymax' `to', recast(area) base(`ymin') color("$BAND") lwidth(none)) ///
        (scatteri 0 `x0' 0 `x1', recast(line) lcolor("$INK") lpattern(dash) lwidth(medthin)) ///
        (rspike lo hi y if !aft & !base, lcolor("$CONTEXT%45") lwidth(vthick))             ///
        (scatter b y if !aft & !base, mcolor("$CONTEXT") msize(large))                     ///
        (rspike lo hi y if rust, lcolor("$RUST%45") lwidth(vthick))                        ///
        (scatter b y if rust, mcolor("$RUST") msize(large))                                ///
        (rspike lo hi y if aft & !rust & !base, lcolor("$GREEN%45") lwidth(vthick))        ///
        (scatter b y if aft & !rust & !base, mcolor("$GREEN") msize(large))                ///
        (scatter b y if base, mcolor("$INK") msize(large)),                                ///
        xlabel($YEARS, noticks nogrid labcolor("$GREY") labsize(medium)) xtitle("") ///
        ylabel(`ylab', angle(0) glcolor("$GRID") labcolor("$GREY") labsize(medium) noticks) ///
        ytitle("`ytitle'", color("$INK") size(small)) $SIDE                             ///
        subtitle("`cap'", color("$INK") size(medlarge) pos(11) span)                       ///
        title("`ttl'", color("$INK") size(large) pos(11) span) $AX name(`nm', replace)
end

* trend: the top panel with two lines. Data in memory: cy, v1 (the group with the bar), v0
capture program drop trend
program define trend
    args nm lab1 lab0 ttl ytitle ymin ymax ylab
    local y1 = v1[_N]
    local y0 = v0[_N]
    fbyears 2015 1 2026
    twoway (scatteri `ymax' 2018.5 `ymax' 2026.5, recast(area) base(`ymin') color("$BAND") lwidth(none)) ///
        (connected v0 cy, lcolor("$CONTEXT") mcolor("$CONTEXT") lwidth(thick) msize(medlarge)) ///
        (connected v1 cy, lcolor("$GREEN") mcolor("$GREEN") lwidth(thick) msize(medlarge)), ///
        text(`y1' 2026.7 "`lab1'", place(e) color("$GREEN") size(medium))                ///
        text(`y0' 2026.7 "`lab0'", place(e) color("$CONTEXT") size(medium))              ///
        text(`ymax' 2018.6 "63% bar from Dec 1, 2018", place(se) color("$GREEN") size(medium)) ///
        xlabel($YEARS, noticks nogrid labcolor("$GREY") labsize(medsmall)) xtitle("")        ///
        xscale(range(2014.5 2032)) ylabel(`ylab', angle(0) glcolor("$GRID") labcolor("$GREY") labsize(medium) noticks) ///
        ytitle("`ytitle'", color("$INK") size(small))                                   ///
        title("`ttl'", color("$INK") size(large) pos(11) span) $AX name(`nm', replace)
end

* fbwrap: splits a text into quoted lines that fit at that size, in global WRAP
capture program drop fbwrap
program define fbwrap
    args size fit txt
    local w = floor(`fit' / `size')
    global WRAP ""
    local j 1
    local t : piece 1 `w' of `"`txt'"', nobreak
    while `"`t'"' != "" {
        global WRAP `"$WRAP "`t'""'
        local ++j
        local t : piece `j' `w' of `"`txt'"', nobreak
    }
end

* page: puts the panels in $PANELS together with the series label, title and notes, and saves it
capture program drop page
program define page
    args file part cols ysize head sub take n1 n2 n3
    * text sizes are a percent of the shorter side, so work out how many letters fit on a
    * line; long titles get smaller, and long subtitles and notes go on to a second line
    local fit  = 750 / (.47 * min(8, `ysize' / 2))
    local hs   = min(4.4, `fit' / strlen(`"`head'"'))
    local ts   = min(3, `fit' / strlen(`"`take'"'))
    fbwrap 2.7 `fit' `"`sub'"'
    local subs `"$WRAP"'
    local notes ""
    foreach k in n1 n2 n3 {
        fbwrap 1.9 `fit' `"``k''"'
        local notes `"`notes' $WRAP"'
    }
    graph combine $PANELS, cols(`cols') imargin(small)                                     ///
        title(`"{fontface "Lora":`head'}"', size(`hs') color("$INK") pos(11) justification(left) span) ///
        subtitle("{bf:THE FREESTYLE BAR $DOT PART `part'}" `subs', size(2.7) color("$GREY") pos(11) justification(left) span) ///
        caption(`"{fontface "Lora":`take'}"', size(`ts') color("$RUST") pos(7) span)       ///
        note(`notes' "{bf:DATA DRIVEN DRESSAGE}", size(1.9) color("$GREY") pos(7) justification(left) span) ///
        graphregion(color("$BG")) xsize(8) ysize(`=`ysize' / 2')
    quietly graph export "$figs/`file'.png", replace width(2400)
    graph drop _all
end

global AX  xscale(noline) yscale(noline) graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) legend(off) nodraw

* photo: one big graph on top (named big) and the small ones in $PANELS below it
capture program drop photo
program define photo
    args file part cols ysize head sub head2 n1 n2 n3
    graph combine $PANELS, cols(`cols') imargin(small) graphregion(color("$BG")) name(small, replace) nodraw ///
        title(`"{fontface "Lora":`head2'}"', size(4) color("$INK") pos(11) justification(left) span)
    global PANELS "big small"
    page `file' `part' 1 `ysize' "`head'" "`sub'" "Rust: clearly fewer. Green: no clear change. Gray: before the rule." "`n1'" "`n2'" "`n3'"
end

if $CHARTS {
    local R "Training to Fourth Level, without championship freestyles. Years run from December to November, so December 2018 counts as 2019."
    * ---- Part 1: low scores, and the average in the appendix
    foreach k in low avg {
        quietly {
            use "$data/part1_trends.dta", clear
            keep cy fs `k'
            rename `k' v
            reshape wide v, i(cy) j(fs)
            sort cy
        }
        if "`k'" == "low" {
            capture noisily trend top "Freestyles" "Regular tests" "What happened: the score 9 in 10 rides beat" "Score (%)" 54 67 "55(5)65"
            capture noisily evpanel bot 1C "low end" "The test: percentage points compared to 2018" "Percentage points" -1.8 2.4 "-1(1)2" 2018.5 2026.5 2015 1
            global PANELS "top bot"
            capture noisily page 1_low_scores 1 1 15 "Low freestyle scores rose by half a percentage point" ///
                "Change since 2018 in the score 9 in 10 freestyles beat, compared to regular tests" ///
                "But they were a little higher in 2015 and 2016, too." "`R'" "Each dot is from a quantile regression. $CLEAR" "Sample: about 21,000 freestyles and 565,000 regular tests. $SRC"
        }
        else {
            capture noisily trend top "Freestyles" "Regular tests" "What happened: average score" "Average score (%)" 59 72 "60(5)70"
            capture noisily evpanel bot 1D "average" "The test: percentage points compared to 2018" "Percentage points" -1.8 2.4 "-1(1)2" 2018.5 2026.5 2015 1
            global PANELS "top bot"
            capture noisily page 1_appendix_average 1 1 15 "The average freestyle score barely moved after the rule" ///
                "Change since 2018 in the average freestyle score, compared to regular tests" ///
                "Scores were up in 2021 and down in 2023, with no clear pattern." "`R'" "$CLEAR" "Sample: about 21,000 freestyles and 565,000 regular tests. $SRC"
        }
    }
    * ---- Part 2: did riders stop
    quietly {
        use "$data/part2_trends.dta", clear
        rename rides v
        reshape wide v, i(cy) j(fs)
        sort cy
    }
    capture noisily trend top "Freestyles" "Regular tests" "What happened: number of rides each year (2018 = 100%)" "Rides (%)" 40 140 "50(25)100"
    capture noisily evpanel mid 2B "freestyles v regular tests, percent" "The test, by rides: freestyles compared to regular tests" "Percent change" -41 66 "-40(20)60" 2018.5 2026.5 2015 1
    capture noisily evpanel bot 2C "share of pairs riding a freestyle" "The test, by pairs: share of pairs that rode a freestyle" "Percentage points" -1.95 1.95 "-1(1)1" 2018.5 2026.5 2015 1
    global PANELS "top mid bot"
    capture noisily page 2_freestyles_three_graphs 2 1 20 "Riders didn't stop doing freestyles after the 63% rule" ///
        "Freestyles compared to regular tests, Training to Fourth Level" ///
        "Freestyles dipped at first, then held up better than regular tests." "`R'" ///
        "Both tests compare the same levels in the same set of shows. A pair is one horse and one rider. $CLEAR" "Sample: about 21,000 freestyles, 565,000 regular tests and 125,000 pairs. A pair is counted once each year. $SRC"
    * ---- Part 3: who it stopped, and did they catch up
    quietly {
        use "$data/part3_bands.dta", clear
        gen double x = band + cond(after, .2, -.2)
        gen str6 lab = string(rode, "%4.1f") + "%"
    }
    capture noisily twoway (bar rode x if !after, barwidth(.36) color("$LIGHT"))           ///
        (bar rode x if after & band != 2, barwidth(.36) color("$GREEN"))                   ///
        (bar rode x if after & band == 2, barwidth(.36) color("$RUST"))                    ///
        (scatter rode x, msymbol(none) mlabel(lab) mlabposition(12) mlabcolor("$INK") mlabsize(medium)), ///
        xline(2.5, lcolor("$INK") lpattern(dash)) text(11.3 2.55 "the new bar, 63%", place(e) color("$INK") size(medium)) ///
        text(10.2 .6 "light bars: before the rule" "dark bars: after the rule", place(e) color("$GREY") size(medium) justification(left)) ///
        xlabel(1 "Under 60%" 2 "60 to 63%" 3 "63 to 65%" 4 "65 to 68%" 5 "68% or higher", noticks nogrid labsize(medium) labcolor("$INK")) ///
        ylabel(0(3)9, angle(0) glcolor("$GRID") labcolor("$GREY") labsize(medium) noticks) yscale(range(0 11.6)) ///
        xtitle("Best score on Test 3 that year", color("$INK") size(medium)) ytitle("Share of pairs (%)", color("$INK") size(medium)) ///
        $AX name(one, replace)
    global PANELS "one"
    capture noisily page 3_who_it_stopped 3 1 10 "The freestyle rule held back riders just under 63%" ///
        "Share of pairs who rode a freestyle that year, by their best score on Test 3" ///
        "Everyone at 63% or higher rode more freestyles after the rule." ///
        "Training to Fourth Level, 2015 to 2026, without championship freestyles. The 63% bar started on December 1, 2018." ///
        "Best score that year on Test 3 of the highest level the pair rode." "Sample: about 85,000 pairs. A pair is counted once each year. $SRC"
    quietly {
        use "$data/part3_trends.dta", clear
        rename rode v
        reshape wide v, i(cy) j(under)
        sort cy
        rename (v0 v1) (v1 v0)                             // green line = 63% or higher
    }
    capture noisily trend top "63% or higher" "60 to 63%" "What happened: share riding a freestyle, by best Test 3" "Share of pairs (%)" 0 13 "0(3)12"
    capture noisily evpanel bot 3B "just under 63" "The test: percentage points compared to 2018" "Percentage points" -7 3.4 "-6(2)2" 2018.5 2026.5 2015 1
    global PANELS "top bot"
    capture noisily page 3_just_under 3 1 15 "Riders just under 63% still haven't caught up" ///
        "Change since 2018 in the share riding a freestyle, compared to riders at 63% or higher" ///
        "The gap opened in the first year of the rule and is still there in 2026." "`R'" ///
        "Pairs are split by their best score that year on Test 3 of the highest level they rode. $CLEAR" "Sample: about 74,000 pairs, 15,000 of them just under 63%. A pair is counted once each year. $SRC"
    * ---- Part 4: who is just under, by division, by level
    quietly {
        use "$data/part4_who.dta", clear
        gen double at = x + cond(x > 3, .7, 0)
        gen str6 lab = string(after, "%4.0f") + "%"
    }
    capture noisily twoway (bar after at if x == 1, barwidth(.66) color("$RUST"))          ///
        (bar after at if x == 2 | x == 3, barwidth(.66) color("$GREEN"))                   ///
        (bar after at if x > 3, barwidth(.66) color("$CONTEXT"))                           ///
        (scatter after at, msymbol(none) mlabel(lab) mlabposition(12) mlabcolor("$INK") mlabsize(medium)), ///
        xline(3.85, lcolor("$INK") lpattern(dash))                                         ///
        text(27 .6 "By division", place(e) color("$INK") size(medium)) text(27 4.1 "By level", place(e) color("$INK") size(medium)) ///
        xlabel(1 "Amateur" 2 "Junior/YR" 3 "Open" 4.7 "Training" 5.7 "First" 6.7 "Second" 7.7 "Third" 8.7 "Fourth", noticks nogrid labsize(medsmall) labcolor("$INK")) ///
        ylabel(0(10)20, angle(0) glcolor("$GRID") labcolor("$GREY") labsize(medium) noticks) yscale(range(0 28)) ///
        xtitle("Division or level", color("$INK") size(medium)) ytitle("Share of pairs (%)", color("$INK") size(medium)) ///
        $AX name(one, replace)
    global PANELS "one"
    capture noisily page 4_who_is_just_under 4 1 10 "Amateurs were more likely to land just under the bar" ///
        "Share of pairs whose best Test 3 that year was 60 to 63%, after the rule" ///
        "By level, Second Level had the most riders just under 63%." ///
        "Training to Fourth Level, December 2018 to 2026. Best score that year on Test 3 of the highest level the pair rode." ///
        "Division is known for about 2 in 3 pairs." "Sample: about 54,000 pairs. A pair is counted once each year. $SRC"
    local S "Change since 2018 in the share of riders just under 63% who rode a freestyle, compared to riders at 63% or higher"
    quietly {
        use "$data/estimates.dta", clear
        keep if tag == "4B" & ((lab == "Amateur" & y == 2019) | (lab == "Amateur, all years" & y == 0))
        gsort -y
        local n1 = strtrim(string(cond(abs(b[1]) < .05, 0, b[1]), "%5.1f")) + star[1]
        local n2 = strtrim(string(b[2], "%5.1f")) + star[2]
    }
    global SIDE xscale(range(2014.5 2037)) text(6 2027 "{bf:`n1'} pp in 2019," "the first year of the rule", place(e) justification(left) color("$INK") size(medium)) ///
        text(-1 2027 "{bf:`n2'} pp, all the years" "after the rule together", place(e) justification(left) color("$INK") size(medium)) ///
        text(-8 2027 "{bf:$MISSAA%} of the freestyles" "you'd expect didn't happen", place(e) justification(left) color("$INK") size(medium))
    capture noisily evpanel big 4B "Amateur" "Amateur" "Percentage points" -12 9 "-10(5)5" 2018.5 2026.5 2015 2
    global SIDE ""
    capture noisily evpanel p1 4B "Junior" "Junior/YR" "Percentage points" -14.5 10 "-10(5)5" 2018.5 2026.5 2015 2 ///
        "Junior, all years" 0 "after the rule"
    capture noisily evpanel p2 4B "Open" "Open" "" -14.5 10 "-10(5)5" 2018.5 2026.5 2015 2 ///
        "Open, all years" 0 "after the rule"
    global PANELS "p1 p2"
    capture noisily photo 4_amateur_junior_open 4 2 22 "Amateurs just under 63% fell behind right away" "`S'" ///
        "What about juniors and open riders?" "Training to Fourth Level. Division is known for about 3 in 4 pairs." "Riders whose best Test 3 that year was 60 to 63%. The bar went up on December 1, 2018 (shaded)." ///
        "Bars: 95% range. Dots: compared to 2018. Numbers after the rule: compared to 2015 to 2018. $STARS Sample: about 56,000 pairs. A pair is counted once each year. $SRC"
    quietly {
        use "$data/estimates.dta", clear
        keep if tag == "4B" & ((lab == "Fourth" & y == 2019) | (lab == "Fourth, all years" & y == 0))
        gsort -y
        local n1 = strtrim(string(cond(abs(b[1]) < .05, 0, b[1]), "%5.1f")) + star[1]
        local n2 = strtrim(string(b[2], "%5.1f")) + star[2]
    }
    global SIDE xscale(range(2014.5 2037)) text(14 2027 "{bf:`n1'} pp in 2019," "the first year of the rule", place(e) justification(left) color("$INK") size(medium)) ///
        text(-2 2027 "{bf:`n2'} pp, all the years" "after the rule together", place(e) justification(left) color("$INK") size(medium)) ///
        text(-18 2027 "{bf:$JUST4%} of Fourth Level pairs" "were just under the bar", place(e) justification(left) color("$INK") size(medium))
    capture noisily evpanel big 4B "Fourth" "Fourth Level" "Percentage points" -30 20 "-20(10)10" 2018.5 2026.5 2015 2
    global SIDE ""
    capture noisily evpanel p1 4B "Training" "Training Level" "Percentage points" -4 4 "-2(2)2" 2018.5 2026.5 2015 2 ///
        "Training, all years" 0 "after the rule"
    capture noisily evpanel p2 4B "First" "First Level" "" -11 6 "-10(5)5" 2018.5 2026.5 2015 2 ///
        "First, all years" 0 "after the rule"
    capture noisily evpanel p3 4B "Second" "Second Level" "Percentage points" -15 8 "-10(5)5" 2018.5 2026.5 2015 2 ///
        "Second, all years" 0 "after the rule"
    capture noisily evpanel p4 4B "Third" "Third Level" "" -10 12 "-10(5)10" 2018.5 2026.5 2015 2 ///
        "Third, all years" 0 "after the rule"
    global PANELS "p1 p2 p3 p4"
    capture noisily photo 4_by_level 4 2 28 "The drop was biggest at Fourth Level" "`S'" ///
        "What about the other levels? Each one has its own scale." "Few riders show at Fourth Level, so those numbers are rough estimates." "Riders whose best Test 3 that year was 60 to 63%. The bar went up on December 1, 2018 (shaded)." ///
        "Bars: 95% range. Dots: compared to 2018. Numbers after the rule: compared to 2015 to 2018. $STARS Sample: about 74,000 pairs, only 6,000 of them at Fourth Level. A pair is counted once each year. $SRC"
    * ---- Part 5: low scores and average, US v Europe and within the US
    local N "The 63% bar was only at US national shows, in 2019 (shaded). Many shows were canceled in 2020."
    foreach k in "low end" "average" {
        capture noisily evpanel p1 5B "`k', US national v Europe" "Compared to Europe" "Percentage points" -4 4 "-2(2)2" 2018.5 2019.5 2015 1
        capture noisily evpanel p2 5B "`k', US national v international" "Compared to US international shows" "" -4 4 "-2(2)2" 2018.5 2019.5 2015 1
        global PANELS "p1 p2"
        if "`k'" == "low end" {
            capture noisily graph combine p1 p2, cols(2) imargin(small) graphregion(color("$BG")) name(two, replace) nodraw ///
                title("The test: US national shows, change since 2018", size(4) color("$INK") pos(11) span)
            use "$data/part5_score_trends.dta", clear
            capture noisily twoway (scatteri 69 2018.5 69 2019.5, recast(area) base(60.7) color("$BAND") lwidth(none)) ///
                (connected low cy if g == 3, lcolor("$CONTEXT") mcolor("$CONTEXT") lwidth(thick) msize(medlarge)) ///
                (connected low cy if g == 1, lcolor("$RUST") mcolor("$RUST") lwidth(thick) msize(medlarge)) ///
                (connected low cy if g == 2, lcolor("$GREEN") mcolor("$GREEN") lwidth(thick) msize(medlarge)), ///
                text(66.8 2022.2 "Europe", place(e) color("$CONTEXT") size(medium))   ///
                text(62.4 2022.2 "US national (63% bar)", place(e) color("$RUST") size(medium)) ///
                text(65.8 2022.2 "US international", place(e) color("$GREEN") size(medium)) ///
                xlabel(2015(1)2022, noticks nogrid labcolor("$GREY") labsize(medsmall)) xscale(range(2014.6 2027)) xtitle("") ///
                ylabel(62(2)68, angle(0) glcolor("$GRID") labcolor("$GREY") labsize(medium) noticks) ///
                title("What happened: the score 9 in 10 freestyles beat", color("$INK") size(large) pos(11) span) ///
                ytitle("Score (%)", color("$INK") size(medium)) $AX name(top, replace)
            global PANELS "top two"
            capture noisily page 5_low_scores 5 1 16 "Low scores went up at both kinds of US shows in 2019" ///
                "The FEI freestyle score that 9 in 10 rides beat" ///
                "The next year, the bar went back down. The low scores barely did." ///
                "Intermediate I and Grand Prix freestyles. `N'" "The dots in the test are from a quantile regression. $CLEAR" "Sample: about 5,500 freestyles at US national shows, 1,700 at US international shows and 8,800 in Europe. $SRC"
        }
        else {
            capture noisily page 5_appendix_average 5 2 10 "The average FEI freestyle score didn't go up" ///
                "Change since 2018 in the average freestyle score at US national shows" ///
                "If the bar raised scores, both 2019 dots should be above zero." ///
                "Intermediate I and Grand Prix freestyles. `N'" "$CLEAR" "Sample: about 5,500 freestyles at US national shows, 1,700 at US international shows and 8,800 in Europe. $SRC"
        }
    }
    use "$data/part5_trends.dta", clear
    capture noisily twoway (scatteri 21 2018.5 21 2019.5, recast(area) base(-37) color("$BAND") lwidth(none)) ///
        (scatteri 0 2014.6 0 2022.4, recast(line) lcolor("$INK") lpattern(dash) lwidth(medthin)) ///
        (connected since18 cy if g == 3, lcolor("$CONTEXT") mcolor("$CONTEXT") lwidth(thick) msize(medlarge)) ///
        (connected since18 cy if g == 1, lcolor("$RUST") mcolor("$RUST") lwidth(thick) msize(medlarge)) ///
        (connected since18 cy if g == 2, lcolor("$GREEN") mcolor("$GREEN") lwidth(thick) msize(medlarge)), ///
        text(19 2019 "63% bar", color("$RUST") size(medium)) ///
        text(5 2022.2 "Europe", place(e) color("$CONTEXT") size(medium))    ///
        text(-5 2022.2 "US national (63% bar)", place(e) color("$RUST") size(medium)) ///
        text(-20 2022.2 "US international", place(e) color("$GREEN") size(medium)) ///
        xlabel(2015(1)2022, noticks nogrid labcolor("$GREY") labsize(medsmall)) xscale(range(2014.6 2027)) xtitle("") ///
        ylabel(-30(10)10, angle(0) glcolor("$GRID") labcolor("$GREY") labsize(medium) noticks) ///
        ytitle("Percent change", color("$INK") size(medium)) $AX name(one, replace)
    global PANELS "one"
    capture noisily page 5_participation 5 1 10 "Fewer US pairs rode a freestyle in 2019" ///
        "Percent change since 2018 in the share of pairs riding a freestyle" ///
        "Only US national shows had the 63% bar, but both US lines dropped." ///
        "Intermediate I and Grand Prix pairs, without championship freestyles at US national shows." "Many shows were canceled in 2020." "Sample: about 10,000 pairs at US national shows, 2,000 at US international shows and 10,000 in Europe. A pair is counted once each year. $SRC"
    * ---- Part 6: the 65% bar (the graph starts in 2020)
    quietly {
        use "$data/part6_trends.dta", clear
        keep if cy >= 2020
        sort big cy
    }
    capture noisily twoway (scatteri 100 2022.5 100 2023.5, recast(area) base(0) color("$BAND") lwidth(none)) ///
        (connected goon cy if !big, lcolor("$CONTEXT") mcolor("$CONTEXT") lwidth(thick) msize(medlarge)) ///
        (connected goon cy if big, lcolor("$RUST") mcolor("$RUST") lwidth(thick) msize(medlarge)), ///
        text(97 2023 "65%", color("$RUST") size(medium)) text(97 2021.2 "the bar is 60%", color("$GREY") size(medium)) ///
        text(97 2024.8 "back to 60%", color("$GREY") size(medium))                       ///
        text(81 2026.2 "Smaller shows (3*)", place(e) color("$CONTEXT") size(medium)) ///
        text(59 2026.2 "Big shows (4*, 5*)", place(e) color("$RUST") size(medium)) ///
        xlabel(2020(1)2026, noticks nogrid labcolor("$GREY") labsize(medium)) xscale(range(2019.5 2029.7)) xtitle("") ///
        ylabel(0(25)75, angle(0) glcolor("$GRID") labcolor("$GREY") labsize(medium) noticks) yscale(range(0 100)) ///
        title("What happened: share who went on", color("$INK") size(large) pos(11) span) ///
        ytitle("Share (%)", color("$INK") size(medium)) $AX name(top, replace)
    capture noisily evpanel bot 6B "big shows v CDI3*" "The test: big shows v smaller shows, change since 2022" "Percentage points" -95 38 "-75(25)25" 2022.5 2023.5 2020 1
    global PANELS "top bot"
    capture noisily page 6_fei_65_bar 6 1 15 "The FEI's 65% bar stopped almost everyone just under it" ///
        "Share of pairs with a 60 to 65% in the Grand Prix who went on to the Special or the freestyle" ///
        "When the bar went back to 60%, the riders came right back." ///
        "Big shows are CDI4* and CDI5*. Pairs that scored 60 to 65% in the Grand Prix, at shows that held a Special or a freestyle." ///
        "Smaller shows (CDI3*) kept the 60% bar. There were 41 of these pairs at big shows in 2023." "${CLEAR}Sample: about 2,100 pairs just under 65%, only 300 of them at big shows. A pair is counted once at each show. $SRC"
    local B "Big shows are CDI4* and CDI5*. Smaller shows (CDI3*) kept the 60% bar."
    quietly {
        use "$data/part6_score_trends.dta", clear
        keep if cls == "f" & cy >= 2020
        sort big cy
    }
    capture noisily twoway (scatteri 73.2 2022.5 73.2 2023.5, recast(area) base(64.6) color("$BAND") lwidth(none)) ///
        (connected low cy if !big, lcolor("$CONTEXT") mcolor("$CONTEXT") lwidth(thick) msize(medlarge)) ///
        (connected low cy if big, lcolor("$RUST") mcolor("$RUST") lwidth(thick) msize(medlarge)), ///
        text(66.7 2026.2 "Smaller shows (3*)", place(e) color("$CONTEXT") size(medium)) ///
        text(69.2 2026.2 "Big shows (4*, 5*)", place(e) color("$RUST") size(medium)) ///
        xlabel(2020(1)2026, noticks nogrid labcolor("$GREY") labsize(medium)) xscale(range(2019.5 2029.7)) xtitle("") ///
        ylabel(66(2)72, angle(0) glcolor("$GRID") labcolor("$GREY") labsize(medium) noticks) ///
        title("What happened: the score 9 in 10 freestyles beat", color("$INK") size(large) pos(11) span) ///
        ytitle("Score (%)", color("$INK") size(medium)) $AX name(top, replace)
    capture noisily evpanel p1 6D "freestyle low end, all shows" "The test: low end" "Percentage points" -3.8 3.3 "-2(2)2" 2022.5 2023.5 2020 2
    capture noisily evpanel p2 6D "freestyle average, all shows" "The test: average score" "" -3.8 3.3 "-2(2)2" 2022.5 2023.5 2020 2
    capture noisily graph combine p1 p2, cols(2) imargin(small) graphregion(color("$BG")) name(two, replace) nodraw
    global PANELS "top two"
    capture noisily page 6_scores 6 1 16 "Freestyle scores didn't clearly go up with the 65% bar" ///
        "Grand Prix freestyle scores at international shows, big shows compared to smaller shows since 2022" ///
        "At big shows, almost every freestyle was already above 65%." "`B'" "The low end is from a quantile regression. $CLEAR" "Sample: about 4,200 freestyles. $SRC"
    * the freestyle and the Special, all countries: riders, low scores and average scores
    * (the US and Europe alone are in the numbers of 6C and 6D)
    global PANELS ""
    foreach kn in freestyle Special {
        local k = cond("`kn'" == "freestyle", "f", "s")
        local a "all shows"
        local K = cond("`kn'" == "freestyle", "Freestyle", "Special")
        capture noisily evpanel a`k' 6C "`kn', `a'" "`K' riders" "Percentage points" -65 58 "-50(25)50" 2022.5 2023.5 2020 2 "`kn', `a'" 2023 "in 2023"
        capture noisily evpanel b`k' 6D "`kn' low end, `a'" "`K' low scores" "" -3.2 3.2 "-2(2)2" 2022.5 2023.5 2020 2 "`kn' low end, `a'" 2023 "in 2023"
        capture noisily evpanel c`k' 6D "`kn' average, `a'" "`K' average" "" -3.2 3.2 "-2(2)2" 2022.5 2023.5 2020 2 "`kn' average, `a'" 2023 "in 2023"
        global PANELS "$PANELS a`k' b`k' c`k'"
    }
    capture noisily page 6_freestyle_and_special 6 3 16 "The 65% bar hit the freestyle and the Special" ///
        "In 2023, riders needed a 65% in the Grand Prix to go on at big shows, but 60% at smaller ones. Below zero means big shows went down since 2022, compared to smaller shows. pp = percentage points." ///
        "Special scores were higher in 2023, but also in 2024, when the bar was back at 60%." ///
        "Riders: pairs with a 60 to 65% in the Grand Prix, at international shows that held that class, in all countries. `B'" ///
        "Low scores: the score 9 in 10 rides beat. Bars show the 95% range. $STARS" "Sample: about 4,200 freestyles, 7,500 Specials and 2,100 pairs just under 65%, only 300 of them at big shows. A pair is counted once at each show. $SRC"
    * ---- Part 7: Training to Fourth Level, one graph by rider and one by level
    capture noisily evpanel p0 3B "just under 63" "All riders" "Percentage points" -7 4 "-6(2)2" 2018.5 2026.5 2015 2 ///
        "just under 63, all years" 0 "after the rule"
    capture noisily evpanel p1 4B "Amateur" "Amateur" "" -11 7 "-10(5)5" 2018.5 2026.5 2015 2 ///
        "Amateur, all years" 0 "after the rule"
    capture noisily evpanel p2 4B "Junior" "Junior/YR" "Percentage points" -15 11 "-10(10)10" 2018.5 2026.5 2015 2 ///
        "Junior, all years" 0 "after the rule"
    capture noisily evpanel p3 4B "Open" "Open" "" -9 8 "-5(5)5" 2018.5 2026.5 2015 2 ///
        "Open, all years" 0 "after the rule"
    global PANELS "p0 p1 p2 p3"
    capture noisily page 7_by_rider 7 2 14 "Amateurs and open riders just under 63% fell behind" ///
        "`S'" ///
        "Each graph has its own scale." ///
        "Riders whose best Test 3 that year was 60 to 63%. The bar went up on December 1, 2018 (shaded)." "Bars: 95% range. Dots: compared to 2018. Numbers after the rule: compared to 2015 to 2018. $STARS" "Sample: about 74,000 pairs, 15,000 of them just under 63%. A pair is counted once each year. $SRC"
    capture noisily evpanel p0 3B "just under 63" "All levels" "Percentage points" -7 4 "-6(2)2" 2018.5 2026.5 2015 2 ///
        "just under 63, all years" 0 "after the rule"
    capture noisily evpanel p1 4B "Training" "Training Level" "" -4 3 "-2(2)2" 2018.5 2026.5 2015 2 ///
        "Training, all years" 0 "after the rule"
    capture noisily evpanel p2 4B "First" "First Level" "Percentage points" -11 6 "-10(5)5" 2018.5 2026.5 2015 2 ///
        "First, all years" 0 "after the rule"
    capture noisily evpanel p3 4B "Second" "Second Level" "" -15 7 "-10(5)5" 2018.5 2026.5 2015 2 ///
        "Second, all years" 0 "after the rule"
    capture noisily evpanel p4 4B "Third" "Third Level" "Percentage points" -11 12 "-10(10)10" 2018.5 2026.5 2015 2 ///
        "Third, all years" 0 "after the rule"
    capture noisily evpanel p5 4B "Fourth" "Fourth Level" "" -29 15 "-20(20)0" 2018.5 2026.5 2015 2 ///
        "Fourth, all years" 0 "after the rule"
    global PANELS "p0 p1 p2 p3 p4 p5"
    capture noisily page 7_by_level 7 2 19 "The drop was biggest at Fourth Level" ///
        "`S'" ///
        "Each graph has its own scale." ///
        "Riders whose best Test 3 that year was 60 to 63%. The bar went up on December 1, 2018 (shaded)." "Bars: 95% range. Dots: compared to 2018. Numbers after the rule: compared to 2015 to 2018. $STARS" "Sample: about 74,000 pairs, 15,000 of them just under 63%. A pair is counted once each year. $SRC"
    * ---- Part 7: the FEI levels, one graph by rider and one by level
    capture noisily evpanel p1 7B "FEI Amateur" "Amateur" "Percentage points" -11 10 "-10(5)5" 2018.5 2019.5 2015 2 ///
        "FEI Amateur, 2019 v 2015-18" 0 "in 2019"
    capture noisily evpanel p2 7B "FEI Open" "Open" "" -12 8 "-10(5)5" 2018.5 2019.5 2015 2 ///
        "FEI Open, 2019 v 2015-18" 0 "in 2019"
    global PANELS "p1 p2"
    capture noisily page 7_fei_by_rider 7 2 10 "FEI amateurs and open riders both dipped in 2019" ///
        "Change since 2018 in the share of FEI pairs riding a freestyle at US national shows" ///
        "Riders already above the 63% bar dipped in 2019, too." ///
        "Intermediate I to Grand Prix. Shaded: the year with the higher bar. Each graph has its own scale." "Bars: 95% range. Dots: compared to 2018. Numbers for 2019: compared to 2015 to 2018." "$STARS Sample: about 11,000 pairs. A pair is counted once each year. $SRC"
    capture noisily evpanel p0 7B "FEI All" "All FEI levels" "Percentage points" -9 5 "-5(5)0" 2018.5 2019.5 2015 2 ///
        "FEI All, 2019 v 2015-18" 0 "in 2019"
    capture noisily evpanel p1 7B "FEI Intermediate I" "Intermediate I" "" -10 7 "-10(5)5" 2018.5 2019.5 2015 2 ///
        "FEI Intermediate I, 2019 v 2015-18" 0 "in 2019"
    capture noisily evpanel p2 7B "FEI Intermediate II" "Intermediate II" "Percentage points" -13 7 "-10(5)5" 2018.5 2019.5 2015 2 ///
        "FEI Intermediate II, 2019 v 2015-18" 0 "in 2019"
    capture noisily evpanel p3 7B "FEI Grand Prix" "Grand Prix" "" -13 10 "-10(5)5" 2018.5 2019.5 2015 2 ///
        "FEI Grand Prix, 2019 v 2015-18" 0 "in 2019"
    global PANELS "p0 p1 p2 p3"
    capture noisily page 7_fei_by_level 7 2 14 "At the FEI levels, the dip was at Grand Prix" ///
        "Change since 2018 in the share of FEI pairs riding a freestyle at US national shows" ///
        "Riders already above the 63% bar dipped in 2019, too." ///
        "Intermediate I to Grand Prix. Shaded: the year with the higher bar. Each graph has its own scale." "Bars: 95% range. Dots: compared to 2018. Numbers for 2019: compared to 2015 to 2018." "$STARS Sample: about 13,000 pairs. A pair is counted once each year. $SRC"
}

log close
