/******************************************************************************
  DATA DRIVEN DRESSAGE: WHAT HAPPENS RIGHT AFTER RIDERS MOVE UP?
  (REPLICATION FILE)

  A reader asked: riders who had the MER before moving up, versus riders who
  only had their medal scores, versus riders who had neither: how many tests
  at the new level did it take to get a 60%? And is there a big group of
  riders who move up too early and then score in the 50s?

  The analysis runs in this order:
      A  Build the move-ups (one row per rider and move: 2nd->3rd, 3rd->4th,
         4th->PSG, PSG->I1, I1->I2)
      B  Tests at the new level until the first 60%+, by group (Kaplan-Meier),
         plus first score, first-3 average, under 55 / 58 / 60
         ("rough debut" = first-3 average under 58; 55 = sensitivity)
      C  Same, by AA / open / JR
      D  Does a higher score before moving up pay off? First-3 average and
         share with a rough debut, by the average at the old level (chart 2).
         A rough debut is shown as a band: first-3 average under 55 ... under 60.
         The post never picks one line; ranges are the under-55 and under-60 results.
      E  Check on ALL riders in the show results (not only medalists).
         Needs all_rides.dta from the warmblood post's do-file; skipped if
         that file is not there.

  HOW TO RUN
      Set global root (and outroot, if different) below and run the file.
      The raw downloads are read in PART 1 only.

  FOLDERS
      In raw:
        medalist scores/          medalist lifetime score files
      In outroot (NOT the synced root):
        output/movingup/          this do-file's own folder (made by the file):
          data/       med_rides.dta, moves_med.dta (and moves_all.dta, E)
          figures/    the five charts in the post
          logs/       moving_up.log

  DEFINITIONS
    Move-up     the rider's first test ever at the new level (any horse).
                The rider must have ridden the old level before that date.
                Riders who had already ridden ABOVE the new level are
                dropped (coming back down is not a move-up). Move-ups
                2010-2026 (medalist files), 2015-2026 (all show results, 2013-2014 as history).
    Groups      status at the old level, using tests ridden before the
                move-up show date:
                  1 MER     63%+ on MER tests (2nd-4th: Tests 2 or 3; FEI:
                            the level's test) from 3 different judges, or 2
                            if one is a panel, in the 8 years before
                  2 Medal   no MER, but 2+ scores of 60%+ from 2 different
                            judges (the medal rule)
                  3 One 60%+ only (some 60%+ score, not a full medal set)
                  4 No 60%+ at the old level
    Outcome     tests at the new level (any horse, lower-level tests in
                between are skipped) until the first 60%+. Riders who never
                got one are censored at their number of tests there.
                Same-day ties: lower score first (conservative).
    Old average the average of the rider's last 2 tests at the old level
                before moving up (as in the "when do riders move up" post).
    Division    from class names (only classes that name one division)
                within 1 year of the move-up (2 years if none): JR if any
                JR/YR class, else AA if any amateur class, else open. Open
                includes pros and amateurs who chose open classes; the data
                cannot separate pros.

  Scores are in percentage points. Freestyles, youth/developing/young-horse
  FEI tests and Inter A/B are left out. Riders are keyed by rider ID in the
  medalist files and by simplified name in the show results.
  Each section lists the numbers it should reproduce ("Expect:").
******************************************************************************/

clear all
set more off
version 16

* >>> CHANGE THIS LINE to your own folder <<<
global root  "."
global raw   "$root/raw"
* Outputs go OUTSIDE the root, in this do-file's own folder.
global outroot "."                                       // <-- where outputs and logs go
global post  "movingup"                       // <-- name of this post's folder
global outdir "$outroot/output/$post"
global data  "$outdir/data"
global figs  "$outdir/figures"
global logs  "$outdir/logs"
capture mkdir "$outroot"
capture mkdir "$outroot/output"
capture mkdir "$outdir"
capture mkdir "$data"
capture mkdir "$figs"
capture mkdir "$logs"
* Part E reads the warmblood post's ride file:
global wbdata "$outroot/output/buythewarmblood/data"

capture program drop normname
program define normname
    args newvar oldvar
    gen `newvar' = ustrlower(ustrtrim(ustrregexra(`oldvar', "\s+", " ")))
end

* ---------------------------------------------------------------------------
* buildmoves: one row per rider and move-up.
* Needs in memory: rid date lvn pct mertest nj judge1 j1-j7 (or fewer) seq
* (seq = ride order within rider: date, level, test, score).
* Args: lowest old level, highest old level, division file, output file.
* ---------------------------------------------------------------------------
capture program drop buildmoves
program define buildmoves
    args lmin lmax divfile outfile
    tempfile rides moves jd out
    quietly save `rides'
    clear
    quietly save `moves', emptyok
    forvalues L = `lmin'/`lmax' {
        use `rides', clear
        local U = `L' + 1
        quietly {
        bysort rid: egen double D = min(cond(lvn == `U', date, .))
        drop if missing(D)
        gen byte old = lvn == `L' & date < D
        by rid: egen n_old = total(old)
        drop if n_old == 0
        by rid: egen byte above = max(lvn > `U' & !missing(lvn) & date < D)
        by rid: egen byte back  = max(lvn == `L' & date > D)
        by rid: egen double lastdate = max(date)
        * MER at the old level (8-year lookback)
        gen double D8 = mdy(month(D), day(D), year(D) - 8)
        replace D8 = mdy(2, 28, year(D) - 8) if missing(D8)
        gen byte pass   = old & date >= D8 & mertest & pct >= 63
        gen byte panel  = pass & nj >= 2
        gen byte noj    = pass & nj == 0
        gen byte single = pass & nj == 1
        bysort rid single judge1: gen byte newj = single & _n == 1
        bysort rid: egen panels = total(panel)
        by rid: egen ok = total(panel + newj + noj)
        gen byte mer = (panels >= 1 & ok >= 2) | ok >= 3
        * medal scores at the old level: 2+ scores of 60%+, 2+ different judges
        gen byte p60 = old & pct >= 60
        by rid: egen n60   = total(p60)
        by rid: egen noj60 = total(p60 & nj == 0)
        preserve
            keep if p60
            keep rid j?
            gen long r = _n
            reshape long j, i(r) j(jn)
            drop if j == ""
            duplicates drop rid j, force
            contract rid, freq(nj60)
            save `jd', replace
        restore
        merge m:1 rid using `jd', keep(master match) nogen
        replace nj60 = 0 if missing(nj60)
        gen byte medal = n60 >= 2 & (nj60 + noj60) >= 2
        * average of the last 4 tests at the old level
        sort rid seq
        by rid: gen cumold = sum(old)
        gen double last4 = pct if old & cumold > n_old - 4
        by rid: egen old_avg4 = mean(last4)
        gen double last2 = pct if old & cumold > n_old - 2
        by rid: egen old_avg2 = mean(last2)
        * middle score (median) of the last 3 tests at the old level
        gen double last3 = pct if old & cumold > n_old - 3
        by rid: egen old_med3 = median(last3)
        by rid: gen byte first_row = _n == 1
        * outcome: tests at the new level
        preserve
            keep if lvn == `U'
            sort rid seq
            by rid: gen k = _n
            by rid: gen n = _N
            by rid: egen kev = min(cond(pct >= 60, k, .))
            gen byte ev = !missing(kev)
            gen time = cond(ev, kev, n)
            by rid: gen double first = pct[1]
            by rid: egen u60_5 = total(k <= 5 & pct < 60)
            by rid: egen s5    = total(cond(k <= 5, pct, 0))
            by rid: egen u60_3 = total(k <= 3 & pct < 60)
            by rid: egen u55_3 = total(k <= 3 & pct < 55)
            by rid: egen s3    = total(cond(k <= 3, pct, 0))
            gen double p3 = pct if k <= 3
            by rid: egen double med3 = median(p3)   // middle score of the first 3 tests
            by rid: keep if _n == 1
            gen n5 = min(n, 5)
            gen n3 = min(n, 3)
            gen byte all5u60  = u60_5 == 5 if n >= 5
            gen byte avg5lt58 = s5 / 5 < 58 if n >= 5
            gen double avg3   = s3 / n3
            gen byte avg3lt55 = avg3 < 55
            gen byte avg3lt58 = avg3 < 58
            gen byte avg3lt60 = avg3 < 60      // rough-debut band = avg3lt55 ... avg3lt60
            gen byte firstlt55 = first < 55
            gen byte bomb3    = u60_3 == n3      // first 3 (or fewer) all under 60
            gen byte med3lt55 = med3 < 55
            gen byte med3lt60 = med3 < 60
            keep rid time ev n first u60_5 n5 all5u60 avg5lt58 u55_3 u60_3 n3 avg3 avg3lt55 avg3lt58 avg3lt60 firstlt55 bomb3 med3 med3lt55 med3lt60
            save `out', replace
        restore
        keep if first_row
        keep rid D mer medal n60 n_old old_avg4 old_avg2 old_med3 back above lastdate
        merge 1:1 rid using `out', nogen
        gen L = `L'
        gen byte grp  = cond(mer, 1, cond(medal, 2, 3))
        gen byte grp4 = cond(mer, 1, cond(medal, 2, cond(n60 >= 1, 3, 4)))
        append using `moves'
        save `moves', replace
        }
    }
    * division within 1 year (else 2 years) of the move-up
    quietly {
    gen long mid = _n
    joinby rid using "`divfile'", unmatched(master)
    gen dd = abs(date - D)
    gen byte in1 = dd <= 365
    gen byte in2 = dd <= 730
    bysort mid: egen byte a1 = max(in1)
    by mid: egen byte a2 = max(in2)
    foreach t in JR AA {
        by mid: egen byte w1`t' = max(in1 & div == "`t'")
        by mid: egen byte w2`t' = max(in2 & div == "`t'")
    }
    gen dv = ""
    replace dv = cond(w1JR, "JR", cond(w1AA, "AA", "Open")) if a1
    replace dv = cond(w2JR, "JR", cond(w2AA, "AA", "Open")) if !a1 & a2
    by mid: keep if _n == 1
    drop date div dd in1 in2 a1 a2 w1* w2* _merge mid
    label define grp 1 "MER" 2 "Medal scores, no MER" 3 "Neither", replace
    label values grp grp
    label define grp4 1 "MER" 2 "Medal scores, no MER" 3 "One 60%+ only" 4 "No 60%+", replace
    label values grp4 grp4
    label define move 2 "2nd->3rd" 3 "3rd->4th" 4 "4th->PSG" 5 "PSG->I1" 6 "I1->I2", replace
    label values L move
    }
    save "`outfile'", replace
end

* ---------------------------------------------------------------------------
* summary table: first test, share of first-5 tests under 60, never 60 in 5
* ---------------------------------------------------------------------------
capture program drop f5table
program define f5table
    args byvars
    preserve
        collapse (count) N = time (mean) first all5u60 avg5lt58 back ///
                 (sum) u60_5 n5, by(`byvars')
        gen pct_first5_u60 = round(100 * u60_5 / n5)
        replace all5u60  = round(100 * all5u60, 0.1)
        replace avg5lt58 = round(100 * avg5lt58, 0.1)
        replace back     = round(100 * back)
        format first %4.1f
        list `byvars' N first pct_first5_u60 all5u60 avg5lt58 back, noobs sepby(`byvars') abbrev(14)
    restore
end


* ---------------------------------------------------------------------------
* outcomes table: first test, first-3 average, under 55 / under 60, never 60
* (KM shares within 1 and 3 tests come from sts list)
* ---------------------------------------------------------------------------
capture program drop outtable
program define outtable
    args byvars
    preserve
        gen byte first_lt60 = first < 60
        gen byte avg3_lt60  = avg3 < 60
        gen byte never60    = !ev
        collapse (count) N = time (mean) first avg3 firstlt55 avg3lt55 avg3lt58 first_lt60 ///
                 avg3_lt60 never60 all5u60, by(`byvars')
        foreach v of varlist firstlt55 avg3lt55 avg3lt58 first_lt60 avg3_lt60 never60 all5u60 {
            replace `v' = round(100 * `v', 0.1)
        }
        format first avg3 %4.1f
        list `byvars' N first avg3 firstlt55 avg3lt55 avg3lt58 first_lt60 avg3_lt60 never60 all5u60, ///
            noobs sepby(`byvars') abbrev(10)
    restore
end

/******************************************************************************
  PART 1  BUILD THE DATA (RAW PULL)
******************************************************************************/

* ---- 1.1  Medalist score files --------------------------------------------
local med_dir "medalist scores"
local med_files : dir "$raw/`med_dir'" files "*.csv"
tempfile med
clear
quietly save `med', emptyok
foreach f of local med_files {
    import delimited using "$raw/`med_dir'/`f'", clear varnames(1) stringcols(_all) ///
        encoding("utf-8") bindquote(strict) maxquotedrows(unlimited) case(lower)
    append using `med'
    quietly save `med', replace
}

gen rid = strtrim(riderid)
* medalist names ("Last, First" -> "first last"), for Part E
preserve
    gen first = strtrim(substr(rider, strpos(rider, ",") + 1, .)) if strpos(rider, ",")
    gen last  = cond(strpos(rider, ","), strtrim(substr(rider, 1, strpos(rider, ",") - 1)), strtrim(rider))
    replace first = "" if missing(first)
    gen rname = first + " " + last
    normname rk rname
    keep rk
    duplicates drop
    drop if rk == ""
    gen byte medalist = 1
    quietly save "$data/medalist_names.dta", replace
restore
gen double date2 = date(ustrregexra(date, " - .*", ""), "MDY")
drop date
rename date2 date
format date %td
gen pct = real(score)
gen cls = lower(class)
gen lvn = .
local i 0
foreach L in "Training" "First" "Second" "Third" "Fourth" "Prix St Georges" ///
             "Intermediate I" "Intermediate II" "Grand Prix" {
    replace lvn = `i' if level == "`L'"
    local ++i
}

* division from the class name (only classes that name one division)
gen byte f_aa = ustrregexm(cls, "\baa\b|amateur|\bam\b|adult am")
gen byte f_jr = ustrregexm(cls, "\bjr\b|junior|young rider|\byr\b|\bjy\b|jr/y|jr-y|jr\.|youth|u21|under 21|u-21|\b13-21\b|\byg\b") ///
    | inlist(level, "Junior", "Young Rider", "Children")
gen byte f_op = ustrregexm(cls, "\bopen\b|\bpro\b|professional")
gen div = cond(f_jr & !f_aa & !f_op, "JR", cond(f_aa & !f_jr & !f_op, "AA", ///
          cond(f_op & !f_aa & !f_jr, "Open", "")))
preserve
    keep if div != "" & !missing(date)
    keep rid date div
    quietly save "$data/divs_med.dta", replace
restore

* which tests count
gen byte fs    = strpos(test, "Freestyle") > 0 | ustrregexm(cls, "freestyle|musical|kur")
gen byte youth = ustrregexm(cls, "young rider|junior|children|pony rider|developing|brentina|para|u25|16-25|young horse|\b[4-7] ?y(ea)?r")
gen byte keepit = !missing(lvn) & !fs & inrange(pct, 30, 90) & !missing(date)
replace keepit = 0 if lvn >= 5 & !missing(lvn) & youth
replace keepit = 0 if lvn == 8 & !inlist(test, "Regular", "Special")
replace keepit = 0 if lvn == 5 & test != "Regular"
keep if keepit

* MER tests. Before Dec 1, 2014, Second Level had four tests and the
* MER-equivalent tests were 3 and 4: relabel them 2 and 3.
gen tn = real(test)
replace tn = cond(tn == 2, 9, cond(tn == 3, 2, cond(tn == 4, 3, tn))) ///
    if lvn == 2 & date < mdy(12, 1, 2014)
gen byte toc = ustrregexm(cls, "choice|toc")
gen byte mertest = ((inrange(lvn, 2, 4) & inlist(tn, 2, 3)) | inrange(lvn, 5, 8)) & !toc

* judges: "A. Name, B. Name" -> j1, j2, ...
split judges, parse(",") generate(j)
foreach v of varlist j? {
    replace `v' = strtrim(`v')
}
egen nj = rownonmiss(j?), strok
gen judge1 = ""
foreach v of varlist j? {
    replace judge1 = `v' if judge1 == "" & `v' != ""
}

duplicates drop rid date competition level test horse pct judges, force
sort rid date lvn tn pct, stable
gen long seq = _n
keep rid date lvn tn pct mertest nj judge1 j? seq
quietly save "$data/med_rides.dta", replace

* ---- 1.2  Move-ups (medalist files) -----------------------------------------
use "$data/med_rides.dta", clear
buildmoves 2 6 "$data/divs_med.dta" "$data/moves_med.dta"

*=============================================================================
*  RAW PULL: END
*=============================================================================


/******************************************************************************
  PART 2  ANALYSIS
******************************************************************************/
capture log close
log using "$logs/moving_up.log", replace text

use "$data/moves_med.dta", clear
keep if year(D) >= 2010 & !above

* ---- A  How many move-ups, and in which group? ----------------------------------
* Groups (status at the old level before the first test at the new level):
*   1 MER   2 medal scores, no MER   3 one 60%+ only   4 no 60%+ at all
* Expect (move-ups 2010-2026, riders who had not ridden above the new level):
*   2nd-4th pooled: 2,004 / 5,720 / 773 / 218 (8,715)
tab L grp4, row


* ---- B  The reader's question: tests at the new level until the first 60%+ -------
* Kaplan-Meier share with a 60%+ within 1, 2, 3, 5, 10 tests at the new level.
* Expect (pooled 2nd-4th, within 1 / 3 tests):
*   MER 70 / 93   medal scores 50 / 81   one 60% 56 / 85   no 60% 43 / 69
* By move, MER vs medal scores (within 1 / 3):
*   2nd->3rd 68/91 vs 52/82   3rd->4th 75/95 vs 53/83   4th->PSG 65/92 vs 43/76
stset time, failure(ev)
sts list if inrange(L, 2, 4), by(grp4) at(1 2 3 5 10) failure
forvalues L = 2/4 {
    display as text _n "--- move " "`: label move `L''"
    sts list if L == `L', by(grp4) at(1 2 3 5 10) failure
}
* Other outcomes. first = first test; avg3 = average of the first 3 tests;
* lt55/lt60 = % of riders under 55/60 (first test, first-3 average);
* never60 = % with no 60% at the new level in the data; all5u60 = % with no 60%
* in their first 5 tests (riders with 5+ tests).
* Rough debut band (avg3lt55 ... avg3_lt60), pooled 2nd-4th, per 100: MER 1-21,
*   medal scores 6-43, one 60% 6-38, no 60% 13-54 (all groups 5-38). Chart 1.
* Expect (pooled 2nd-4th):
*                 first  avg3  first<55 avg3<55 first<60 avg3<60 never60 no60in5
*   MER            61.8  62.4    4.5     1.3     30.0    21.3     0.8     2.2
*   Medal scores   59.8  60.5   12.5     5.7     50.2    43.2     5.0    11.9
*   One 60%        60.3  61.0   11.9     6.0     44.1    37.8     3.2     8.9
*   No 60%         58.6  59.6   25.7    13.3     57.3    54.1     3.7    18.3
*   4th->PSG, medal scores: 59.1 / 59.8 / 16.7 / 8.3 / 57.2 / 51.1 / 7.4 / 17.0
* (never60 is near 0 at 2nd->3rd because a bronze medal needs 60% at Third.)
preserve
    keep if inrange(L, 2, 4)
    outtable grp4
restore
outtable "L grp4"


* ---- C  By AA / open / JR (pooled 2nd-4th) ----------------------------------------
* "No MER, no 60 after three tries" (section 1): riders with 3+ tests at the new
* level (7,708). Expect: 76% had no MER; first 3 all under 60: no MER 21%, MER 7%;
* no MER AND first 3 all under 60 = 16% of all move-ups.
preserve
    keep if inrange(L, 2, 4) & n >= 3
    gen byte nomer = !mer
    gen byte nomer_no60 = nomer & bomb3
    tabstat nomer nomer_no60, stat(mean n)
    tabstat bomb3, by(mer) stat(mean n)
restore
* Rough-debut band per 100 (avg3lt55 ... avg3_lt60), MER / medal scores:
*   AA 1-23 / 7-47   Open 1-25 / 6-43   JR 1-14 / 3-30   (chart 4)
* Expect (within 1 / 3 tests; first-3 average under 58 [under 55]):
*   AA    MER 67/92, 8.1 [1.3]   medal 46/78, 26.0 [6.6]   one 60% 50/81, 25.6 [9.3]
*   Open  MER 70/94, 7.9 [1.4]   medal 50/82, 21.7 [5.8]   one 60% 58/87, 15.8 [5.8]
*   JR    MER 79/95, 4.9 [0.8]   medal 61/89, 12.8 [2.7]   one 60% 62/89, 15.5 [2.6]
*   no division found: 121 / 1,112 / 139 / 31 move-ups
preserve
    keep if inrange(L, 2, 4)
    replace dv = "unknown" if dv == ""
    foreach d in AA Open JR unknown {
        display as text _n "--- `d'"
        sts list if dv == "`d'", by(grp4) at(1 2 3 5 10) failure
    }
    outtable "dv grp4"
restore


* ---- D  Does a higher score before moving up pay off? (chart) --------------------
* By the average of the rider's last 2 tests at the old level.
* Expect (pooled 2nd-4th):
*   old avg     N   first  avg3  avg3<55  within 3 tests: 60%+   rough debut (avg3<58)
*   <56       254   57.8   58.6   19.7     60           42.1
*   56-58     385   58.0   58.7   12.7     65           42.1
*   58-60     848   58.6   59.4    9.9     70           33.8
*   60-61     811   58.9   59.6    8.5     75           31.2
*   61-62     977   59.4   60.2    5.2     80           25.1
*   62-63   1,140   59.7   60.5    4.6     82           20.7
*   63-64   1,058   60.5   61.1    3.4     86           14.2
*   64-65     995   61.0   61.6    1.5     91           11.6
*   65-66     867   61.4   62.1    2.1     92            9.0
*   66-68     869   62.4   63.1    0.7     97            4.6
*   68+       511   63.7   64.3    0.0     98            1.6
* Slope: +1 point before -> +0.43 points [0.40, 0.45] over the first 3 tests.
* Predicted first-3 average / share with a rough debut (under 58), by old average:
*   56: 58.0 / 48.7%   58: 58.9 / 37.8%   60: 59.7 / 28.0%
*   62: 60.6 / 19.9%   63: 61.0 / 16.6%   65: 61.9 / 11.3%
*   (under 55: 16.3 / 10.9 / 7.2 / 4.6 / 3.7 / 2.3%)
preserve
    keep if inrange(L, 2, 4)
    egen band = cut(old_avg2), at(0 56 58 60 61 62 63 64 65 66 68 100)
    * rough-debut band by old average (chart 2, right): 58-61 9-57%, 62-63 5-43%, 63+ 2-23%
    tabstat first avg3 avg3lt55 avg3lt58 avg3lt60, by(band) stat(n mean) format(%5.3f)
    sts list, by(band) at(3) failure
    egen long rnum = group(rid)
    regress avg3 old_avg2 i.L, vce(cluster rnum)
    margins, at(old_avg2 = (56 58 60 62 63 65))
    logit avg3lt58 old_avg2 i.L
    margins, at(old_avg2 = (56 58 60 62 63 65))
    logit avg3lt55 old_avg2 i.L
    margins, at(old_avg2 = (56 58 60 62 63 65))
restore


* Is there a magic cutoff? At each cutoff c, riders within 3 points of c:
* jump in first-3 average at c (local linear, separate slopes each side).
* Expect (medalists): 58 +0.50 (SE .35), 59 -0.14, 60 -0.19, 61 +0.33 (.19),
*   62 -0.01, 63 +0.14 (.16), 64 +0.10, 65 +0.01, 66 +0.32 (.19): none significant.
preserve
    keep if inrange(L, 2, 4)
    foreach c in 58 59 60 61 62 63 64 65 66 {
        gen x = old_avg2 - `c'
        gen byte abv = x >= 0
        quietly regress avg3 i.abv##c.x i.L if x >= -3 & x < 3, vce(robust)
        display as text "cutoff `c': jump " %5.2f _b[1.abv] "  SE " %4.2f _se[1.abv]
        drop x abv
    }
restore


* What bar predicts a rough debut best? A rough debut = first-3 average under t,
* for every line t from 55 to 60 (the post shows the whole band, not one line).
* For each bar c (last-2 average at the old level, half-point steps): % held back,
* % of rough debuts caught, riders held back per rough debut caught, Youden J.
* Expect (medalists), share with a rough debut, MER / medal / one 60% / no 60%:
*   t=55  1.3 /  5.7 /  6.0 / 13.3     t=58  7.6 / 22.7 / 20.1 / 33.5
*   t=56  2.4 /  9.5 /  8.7 / 19.7     t=59 12.8 / 32.9 / 27.8 / 43.1
*   t=57  4.1 / 14.7 / 12.2 / 25.2     t=60 21.3 / 43.2 / 37.8 / 54.1
* Expect best bar (max J): t=55 61.5, 56 62, 57 62, 58 63, 59 63, 60 63.
*   At bar 63: caught 83 / 81 / 79 / 77 / 73 / 70%; held per catch 12.4 / 7.8 /
*   5.2 / 3.4 / 2.5 / 1.9. Held back at 63 = 51% for every t.
* All riders: see part E (best bar 61.5-63 for t = 55-60).
preserve
    keep if inrange(L, 2, 4)
    foreach t in 55 56 57 58 59 60 {
        gen byte rough = avg3 < `t'
        display as text _n "--- rough debut = first-3 average under `t'"
        tabstat rough, by(grp4) stat(mean n) format(%5.3f)
        quietly count if rough
        local nbad = r(N)
        quietly count if !rough
        local ngood = r(N)
        local bestj = -1
        forvalues c10 = 560(5)660 {
            local c = `c10' / 10
            quietly count if old_avg2 < `c'
            local held = r(N)
            quietly count if old_avg2 < `c' & rough
            local caught = r(N)
            quietly count if old_avg2 >= `c' & !rough
            local spec = r(N) / `ngood'
            local j = `caught'/`nbad' + `spec' - 1
            if `j' > `bestj' {
                local bestj = `j'
                local bestc = `c'
            }
            display as text "bar " %4.1f `c' ": held " %4.1f 100*`held'/_N "%  caught " %4.1f 100*`caught'/`nbad' ///
                "%  held per rough " %5.1f `held'/max(`caught',1) "  J " %5.3f `j'
        }
        display as result "under `t': best bar " %4.1f `bestc' "  (J " %5.3f `bestj' ")"
        drop rough
    }
restore


* The actual MER rule as a bar ("real risk" section): share of rough debuts
* among riders WITHOUT the MER, and share of fine riders without it.
* Expect (medalists): 77% of move-ups had no MER;
*   under 55: 94% of rough debuts had no MER, 76% of fine riders had no MER, 16.7 per catch
*   under 60: 87% of rough debuts had no MER, 71% of fine riders had no MER,  2.3 per catch
preserve
    keep if inrange(L, 2, 4)
    foreach t in 55 60 {
        gen byte rough = avg3 < `t'
        display as text _n "--- under `t'"
        tab rough mer, col row
        drop rough
    }
restore


* ---- D2  Is it the MER, or the scores riders already had? (note on chart 2) --------
* MER vs no MER, first-3 average: raw gap, then riders with the same last-2 average.
* Expect (medalists): raw +1.83; same old average +0.89 (SE 0.08)
*   rough debut, raw / same old average: under 55 -4.5 / -1.9 p.p.;
*   under 58 -14.6 / -7.3; under 60 -20.9 / -10.5
*   60%+ on first test: raw +18.9 p.p.; same old average +10.0 p.p.
* The eventing parallel: tests ridden at the old level before moving up
* (same old average): 3-5 tests -0.51, 6-9 -0.71, 10-19 -0.63, 20+ -1.07 points
* vs. 1-2 tests.
preserve
    keep if inrange(L, 2, 4)
    gen byte f60 = first >= 60
    egen long rnum = group(rid)
    foreach y in avg3 avg3lt55 avg3lt58 avg3lt60 f60 {
        regress `y' mer i.L
        regress `y' mer old_avg2 i.L, vce(cluster rnum)
    }
    egen nb = cut(n_old), at(0 3 6 10 20 10000)
    regress avg3 i.nb old_avg2 i.L
restore


* ---- E  Check on ALL riders in the show results (2013-2026) ------------------------
* The medalist files only hold riders who went on to earn a medal. The show
* results hold everyone, but only for the shows we have, so a rider's "first
* test at the new level" can be missed. Riders keyed by simplified name.
* All results from 2013 on are used as history; move-ups are counted from 2015,
* so 2013-2014 work as a two-year lookback (a rider's first test in the data
* is not mistaken for a move-up).
* Needs all_rides.dta from the warmblood post's do-file (Part 1 there).
* Expect (2nd-4th, move-ups 2015-2026, 6,039 with the full 2026 file): within 1 / 3 tests; first-3 avg under 55
*   all riders    MER 71/94, 1.9%   medal 57/83, 5.5%   one 60% 56/84, 8.4%   no 60% 34/65, 17.4%
*   non-medalists MER 69/94, 2.8%   medal 55/78, 7.9%   one 60% 54/80, 10.4%  no 60% 25/55, 25.0%
*   rough-debut band (under 55 ... under 60), per 100: MER 2-19, medal 6-38,
*     one 60% 8-40, no 60% 17-64; non-medalists medal scores 8-42
*   under 58 by old average: <56 49.7%, 60-61 31.5%, 63-64 15.6%; LPM MER raw -13.8,
*     same old avg -4.6
*   slope: +0.52 per point at the old level
*   no results within 6 months (move-ups before Jun 2025), first 3 all under 60
*   vs not: MER 18% vs 13%, medal scores 26% vs 19%, neither 34% vs 21%
capture confirm file "$wbdata/all_rides.dta"
if _rc {
    display as error "Part E skipped: $wbdata/all_rides.dta not found (run the warmblood do-file first)"
}
else {
    log off
    use "$wbdata/all_rides.dta", clear
    keep if inrange(pct, 30, 90) & !missing(date) & rk != ""
    gen cx = lower(class_name)
    gen lvn = .
    gen tn  = .
    gen s1 = ustrregexs(1) if ustrregexm(cx, "\b(training|first|second|third|fourth)(?: level)?,?\s*(?:-\s*)?(?:test\s*)?([0-9])\b")
    gen s2 = ustrregexs(2) if ustrregexm(cx, "\b(training|first|second|third|fourth)(?: level)?,?\s*(?:-\s*)?(?:test\s*)?([0-9])\b")
    replace s1 = ustrregexs(1) if s1 == "" & ustrregexm(cx, "(training|first|second|third|fourth) level")
    local i 0
    foreach L in training first second third fourth {
        replace lvn = `i' if s1 == "`L'"
        local ++i
    }
    replace tn = real(s2)
    gen byte fs    = ustrregexm(cx, "freestyle|musical|kur|pas de|quadrille")
    gen byte youth = ustrregexm(cx, "young rider|junior|children|pony rider|developing|brentina|para|u25|16-25|young horse|intermediate (?:a|b)\b|intermediate i[ -]?[ab]\b|\b[4-7] ?y(?:ea)?r")
    replace lvn = 5 if missing(lvn) & !youth & ustrregexm(cx, "prix st|\bpsg\b") & !strpos(cx, "special")
    replace lvn = 7 if missing(lvn) & !youth & ustrregexm(cx, "intermediate (?:ii|2)\b|inter(?:mediaire)? ii\b")
    replace lvn = 6 if missing(lvn) & !youth & ustrregexm(cx, "intermediate (?:i|1)\b|intermediaire (?:i|1)\b|inter(?:mediaire)? i\b")
    replace lvn = 8 if missing(lvn) & !youth & ustrregexm(cx, "grand prix")
    keep if !missing(lvn) & !fs
    replace tn = cond(tn == 2, 9, cond(tn == 3, 2, cond(tn == 4, 3, tn))) ///
        if lvn == 2 & date < mdy(12, 1, 2014)
    gen byte mertest = (inrange(lvn, 2, 4) & inlist(tn, 2, 3)) | inrange(lvn, 5, 8)
    gen dvx = lower(division) + " " + cx
    gen byte f_aa = ustrregexm(dvx, "\baa\b|amateur|\bam\b")
    gen byte f_jr = ustrregexm(dvx, "\bjr\b|junior|young rider|\byr\b|jr/y|youth|\bjy\b")
    gen byte f_op = ustrregexm(dvx, "\bopen\b|\bpro\b|professional")
    gen div = cond(f_jr & !f_aa & !f_op, "JR", cond(f_aa & !f_jr & !f_op, "AA", ///
              cond(f_op & !f_aa & !f_jr, "Open", "")))
    duplicates drop rk date class_name pct horse, force
    gen rid = rk
    preserve
        keep if div != ""
        keep rid date div
        quietly save "$data/divs_all.dta", replace
    restore
    sort rid date lvn tn pct, stable
    gen long seq = _n
    keep rid date lvn tn pct mertest nj judge1 j1-j7 seq
    buildmoves 2 5 "$data/divs_all.dta" "$data/moves_all.dta"
    gen rk = rid
    merge m:1 rk using "$data/medalist_names.dta", keep(master match) nogen
    replace medalist = 0 if missing(medalist)
    quietly save "$data/moves_all.dta", replace
    log on

    keep if year(D) >= 2015 & inrange(L, 2, 4) & !above
    tab grp4 medalist
    stset time, failure(ev)
    sts list, by(grp4) at(1 2 3 5 10) failure
    sts list if !medalist, by(grp4) at(1 2 3 5 10) failure
    outtable grp4
    outtable "medalist grp4"
    egen band = cut(old_avg2), at(0 56 58 60 61 62 63 64 65 66 68 100)
    tabstat first avg3 avg3lt55 avg3lt58 avg3lt60, by(band) stat(n mean) format(%5.3f)
    regress avg3 old_avg2 i.L
    regress avg3lt58 mer i.L
    regress avg3lt58 mer old_avg2 i.L
    * best bar for each rough-debut line, all riders. Expect: 55-59 62, 60 63
    foreach t in 55 56 57 58 59 60 {
        gen byte rough = avg3 < `t'
        quietly count if rough
        local nbad = r(N)
        quietly count if !rough
        local ngood = r(N)
        local bestj = -1
        forvalues c10 = 560(5)660 {
            local c = `c10' / 10
            quietly count if old_avg2 < `c' & rough
            local sens = r(N) / `nbad'
            quietly count if old_avg2 >= `c' & !rough
            local j = `sens' + r(N) / `ngood' - 1
            if `j' > `bestj' {
                local bestj = `j'
                local bestc = `c'
            }
        }
        display as result "all riders, under `t': best bar " %4.1f `bestc' "  (J " %5.3f `bestj' ")"
        drop rough
    }
    * Same with MEDIANS (used in the post, section 3): bar on the middle score of the
    * last 3 old-level tests; rough debut = middle score of the first 3 new-level tests.
    * Expect: 55-59 62, 60 62.5
    foreach t in 55 56 57 58 59 60 {
        gen byte rough = med3 < `t'
        quietly count if rough
        local nbad = r(N)
        quietly count if !rough
        local ngood = r(N)
        local bestj = -1
        forvalues c10 = 560(5)660 {
            local c = `c10' / 10
            quietly count if old_med3 < `c' & rough
            local sens = r(N) / `nbad'
            quietly count if old_med3 >= `c' & !rough
            local j = `sens' + r(N) / `ngood' - 1
            if `j' > `bestj' {
                local bestj = `j'
                local bestc = `c'
            }
        }
        display as result "all riders, medians, under `t': best bar " %4.1f `bestc' "  (J " %5.3f `bestj' ")"
        drop rough
    }
    * note on chart 2, all riders: raw +1.77, same old average +0.45
    regress avg3 mer i.L
    regress avg3 mer old_avg2 i.L
    * "Real risk" section: no results within 6 months after moving up (move-ups
    * before June 2025), by whether the first 3 tests at the new level were all under 60
    gen byte quit = lastdate - D <= 183
    tabstat quit if D < mdy(6, 1, 2025), by(grp) stat(n mean)
    table grp bomb3 if D < mdy(6, 1, 2025), contents(n quit mean quit)
}

/******************************************************************************
  F  CHARTS: the five figures in the post, saved to $figs
  Same numbers as the post's charts; the look is close, not pixel-identical.
******************************************************************************/
global BG    "246 243 235"
global INK   "36 43 38"
global GREY  "108 111 105"
global LIGHT "207 199 180"
global GRID  "235 229 216"
global RULE  "227 221 208"
global TRACK "235 229 216"
global GREEN "67 136 97"
global TERRA "179 94 58"
global SAND  "223 205 150"
global MSRC  "Publicly available data: lifetime scores of riders who earned a medal in 2019-2026; 8,715 move-ups to Third, Fourth or PSG, 2010-2026."
global GBG   `"graphregion(color("$BG") margin(l=2 r=3 t=2 b=2)) plotregion(color("$BG") lcolor(none)) legend(off)"'
capture graph set window fontface "Inter"

* KM share with a 60%+ by test 1 and by test 3 (in %), by a grouping variable.
* Needs stset. Fills km1 and km3.
capture program drop kmrow
program define kmrow
    args g
    tempvar S m1 m3
    quietly sts generate `S' = s, by(`g')
    quietly bysort `g': egen `m1' = min(cond(time <= 1, `S', .))
    quietly by `g': egen `m3' = min(cond(time <= 3, `S', .))
    quietly replace km1 = 100 * (1 - `m1')
    quietly replace km3 = 100 * (1 - `m3')
end

* Main sample for the charts: ALL riders (Part E), move-ups 2015-2026.
* Falls back to the medalist sample if Part E did not run.
capture confirm file "$data/moves_all.dta"
if !_rc {
    use "$data/moves_all.dta", clear
    keep if year(D) >= 2015 & !above & inrange(L, 2, 4)
}
else {
    di as error "moves_all.dta not found: charts use medalists only"
    use "$data/moves_med.dta", clear
    keep if year(D) >= 2010 & !above & inrange(L, 2, 4)
}
replace dv = "unknown" if dv == ""
stset time, failure(ev)
gen km1 = .
gen km3 = .
quietly save "$data/chart_base.dta", replace


* ---- F.1  Chart 1: what happens right after riders move up? -----------------------
* Expect (all riders): 60%+ 1st test / within 3: MER 71/94, medal 58/83, one 60% 55/83,
*   none 34/65; rough debut per 100 (under 55 - under 60): 3-19, 6-37, 9-39, 19-63
use "$data/chart_base.dta", clear
kmrow grp4
collapse (mean) km1 km3 r55 = med3lt55 r60 = med3lt60, by(grp4)
replace r55 = 100 * r55
replace r60 = 100 * r60
gen y   = 5 - grp4
gen l1  = string(km1, "%2.0f") + "%"
gen l3  = string(km3, "%2.0f") + "%"
gen lr  = string(r55, "%2.0f") + "-" + string(r60, "%2.0f") + " in 100"
list grp4 km1 km3 r55 r60, noobs

local c1 "$GREEN"
local c2 "$TERRA"
local c3 "$GREY"
local c4 "$GREY"
local L
local R
forvalues g = 1/4 {
    local s = cond(`g' == 2, "D", "O")
    local L `L' (scatter y km1 if grp4 == `g', msymbol(`s'h) mcolor("`c`g''") msize(large) mlwidth(medthick) mlabel(l1) mlabpos(9) mlabgap(2) mlabcolor("$INK") mlabsize(medium))
    local L `L' (scatter y km3 if grp4 == `g', msymbol(`s') mcolor("`c`g''") msize(large) mlabel(l3) mlabpos(3) mlabgap(2) mlabcolor("$INK") mlabsize(medium))
    local R `R' (rspike r55 r60 y if grp4 == `g', horizontal lcolor("`c`g''%35") lwidth(vthick))
    local R `R' (scatter y r55 if grp4 == `g', msymbol(`s'h) mcolor("`c`g''") msize(medium))
    local R `R' (scatter y r60 if grp4 == `g', msymbol(`s') mcolor("`c`g''") msize(medium) mlabel(lr) mlabpos(3) mlabgap(2) mlabcolor("$INK") mlabsize(medium))
}
twoway (rspike km1 km3 y, horizontal lcolor("$TRACK") lwidth(vthick)) `L',              ///
    ylabel(4 "{bf:Had the MER}" 3 "{bf:Medal scores, no MER}" 2 "One 60% only" 1 "No 60% yet", ///
        angle(0) noticks nogrid labcolor("$INK") labsize(medium))                          ///
    yscale(range(0.5 4.7) lcolor(none)) ytitle("")                                         ///
    xscale(range(12 105) off) xlabel(none) xtitle("")                                      ///
    text(4.5 70 "{it:on the 1st test}" 4.5 93 "{it:within 3}", color("$GREY") size(small)) ///
    subtitle("Scored 60%+ at the new level...", pos(11) justification(left) color("$INK") size(medium)) ///
    $GBG name(g1, replace) nodraw
twoway `R',                                                                                ///
    yscale(range(0.5 4.7) off) ylabel(none) ytitle("")                                     ///
    xscale(range(0 85) off) xlabel(none) xtitle("")                                        ///
    text(4.5 1 "{it:<55}" 4.5 21 "{it:<60}", color("$GREY") size(small))                   ///
    subtitle("Rough debut: median score of first 3 tests under 55% ... 60%", pos(11) justification(left) color("$INK") size(medium)) ///
    $GBG name(g2, replace) nodraw
graph combine g1 g2, cols(2) colfirst imargin(small)                                      ///
    title(`"{fontface "Lora":What happens right after riders move up?}"', size(vlarge) color("$INK") pos(11) justification(left) span) ///
    subtitle("Riders moving up to Third, Fourth or PSG, grouped by where they stood at the level below", size(medium) color("$GREY") pos(11) justification(left) span) ///
    note("All riders, including riders who never earned a medal. Kaplan-Meier (riders who stopped showing count as not yet).", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":With the MER, riders hit 60% sooner and have about half as many rough debuts.}"', size(medium) color("$TERRA") pos(7) span) ///
    graphregion(color("$BG")) xsize(12.8) ysize(7.2)
quietly graph export "$figs/1_after_moving_up.png", replace width(1920)


* ---- F.2  Chart 2: does scoring higher before moving up pay off? ------------------
* By the middle score of the last 3 tests at the old level (medians). Solid: all riders. Dashed: medalists.
use "$data/chart_base.dta", clear
egen band = cut(old_med3), at(0 56 58 60 61 62 63 64 65 66 68 100)
collapse (mean) avg3 = med3 r55 = med3lt55 r60 = med3lt60, by(band)
tempfile med
quietly save `med'
use "$data/moves_med.dta", clear
keep if year(D) >= 2010 & inrange(L, 2, 4) & !above
egen band = cut(old_med3), at(0 56 58 60 61 62 63 64 65 66 68 100)
collapse (mean) avg3_all = med3, by(band)
merge 1:1 band using `med', nogen
sort band
gen x = .
local i 0
foreach m in 55 57 59 60.5 61.5 62.5 63.5 64.5 65.5 67 69 {
    local ++i
    replace x = `m' in `i'
}
replace r55 = 100 * r55
replace r60 = 100 * r60
list band x avg3 avg3_all r55 r60, noobs
local xl xlabel(55 "<56" 58 60 63 66 69 "68+", labcolor("$GREY") noticks) xscale(range(54 70) lcolor("$RULE")) xtitle("")
twoway (scatteri 66 63 66 70, recast(area) base(54) color("$TRACK") lwidth(none))         ///
       (line avg3_all x, lcolor("$LIGHT") lpattern(dash) lwidth(medthick))                  ///
       (connected avg3 x, lcolor("$GREEN") mcolor("$GREEN") lwidth(thick) msize(medium)),   ///
    yline(55 60, lcolor("$TERRA") lpattern(dot) lwidth(thin))                               ///
    ylabel(54 "54%" 56 "56%" 58 "58%" 60 "60%" 62 "62%" 64 "64%" 66 "66%", angle(0) grid glcolor("$GRID") labcolor("$GREY") noticks) ///
    yscale(range(54 66) lcolor(none)) ytitle("") `xl'                                       ///
    text(54.5 63.4 "{it:MER zone}", place(e) color("$GREY") size(small))                    ///
    text(61 64.8 "all riders", place(e) color("$GREEN") size(medsmall))                     ///
    text(59.1 55 "medalists", place(e) color("$GREY") size(medsmall))                      ///
    text(55.4 69.6 "rough zone (55-60%)", place(w) color("$TERRA") size(small))             ///
    subtitle("Median of the first 3 tests at the new level", pos(11) justification(left) color("$INK") size(medium)) ///
    $GBG name(g1, replace) nodraw
twoway (scatteri 80 63 80 70, recast(area) base(0) color("$TRACK") lwidth(none))           ///
       (rarea r55 r60 x, color("$GREEN%25") lwidth(none))                                   ///
       (connected r60 x, lcolor("$GREEN") mcolor("$GREEN") lwidth(medthick) msize(small))   ///
       (connected r55 x, lcolor("$GREEN") mcolor("$GREEN") msymbol(Oh) lpattern(dash) lwidth(medthick) msize(small)), ///
    ylabel(0 "0%" 20 "20%" 40 "40%" 60 "60%" 80 "80%", angle(0) grid glcolor("$GRID") labcolor("$GREY") noticks) ///
    yscale(range(0 80) lcolor(none)) ytitle("") `xl'                                        ///
    text(75 63.4 "{it:MER zone}", place(e) color("$GREY") size(small))                      ///
    text(70 57.2 "under 60", place(e) color("$GREEN") size(medsmall))                       ///
    text(2 57.6 "under 55", place(e) color("$GREEN") size(medsmall))                        ///
    subtitle("Rough debuts (median under 55% ... 60%)", pos(11) justification(left) color("$INK") size(medium)) ///
    $GBG name(g2, replace) nodraw
graph combine g1 g2, cols(2) imargin(small)                                                ///
    title(`"{fontface "Lora":Does scoring higher before moving up pay off?}"', size(vlarge) color("$INK") pos(11) justification(left) span) ///
    subtitle("By the median score of a rider's last three tests at the level below", size(medium) color("$GREY") pos(11) justification(left) span) ///
    note("All riders, including riders who never earned a medal. Dashed line: medalists only (their full score histories).",             ///
         size(vsmall) color("$GREY") pos(7) span)                                           ///
    caption(`"{fontface "Lora":A little, and smoothly: +1 point before is worth about +1/2 point after. No cliff at 63.}"', size(medium) color("$TERRA") pos(7) span) ///
    graphregion(color("$BG")) xsize(12.8) ysize(7.2)
quietly graph export "$figs/2_does_scoring_higher_pay_off.png", replace width(1920)


* ---- F.3  Chart 3: if we're worried about rough debuts, where would a bar go? ---------------------------------------
* For each bar (middle score of last 3 tests): % of move-ups held back, % of rough debuts caught
* (under 55 and under 60). Uses MEDIANS: bar = middle score of the last 3 old-level
* tests; rough debut = middle score of the first 3 new-level tests.
* Expect (all riders) at 63: held 51%, caught 73-86%.
use "$data/chart_base.dta", clear
quietly count if med3lt55
local n55 = r(N)
quietly count if med3lt60
local n60 = r(N)
local N = _N
matrix B = J(10, 4, .)
local r 0
forvalues c = 56/65 {
    local ++r
    quietly count if old_med3 < `c'
    local held = r(N)
    quietly count if old_med3 < `c' & med3lt55
    local k55 = r(N)
    quietly count if old_med3 < `c' & med3lt60
    local k60 = r(N)
    matrix B[`r', 1] = `c'
    matrix B[`r', 2] = 100 * `held' / `N'
    matrix B[`r', 3] = 100 * `k55' / `n55'
    matrix B[`r', 4] = 100 * `k60' / `n60'
}
clear
svmat B
rename (B1 B2 B3 B4) (c held c55 c60)
list, noobs
foreach v in held c55 c60 {
    quietly summarize `v' if c == 63
    local `v'63 = string(r(mean), "%2.0f")
}
twoway (scatteri 100 61.75 100 62.75, recast(area) base(0) color("$TRACK") lwidth(none))      ///
       (connected c55 c, lcolor("$GREEN") mcolor("$GREEN") lwidth(thick) msize(medium))    ///
       (connected c60 c, lcolor("143 191 159") mcolor("143 191 159") lwidth(thick) msize(medium)) ///
       (connected held c, lcolor("$TERRA") mcolor("$TERRA") msymbol(D) lpattern(dash) lwidth(thick) msize(medium)), ///
    ylabel(0 "0%" 20 "20%" 40 "40%" 60 "60%" 80 "80%" 100 "100%", angle(0) grid glcolor("$GRID") labcolor("$GREY") noticks) ///
    yscale(range(0 100) lcolor(none)) ytitle("")                                            ///
    xlabel(56 "56%" 57 "57%" 58 "58%" 59 "59%" 60 "60%" 61 "61%" 62 "62%" 63 "63%" 64 "64%" 65 "65%", labcolor("$GREY") noticks) ///
    xscale(range(55.6 69.5) lcolor("$RULE")) xtitle("")                                    ///
    text(95 62.25 "{it:best balance}", color("$GREY") size(small))                          ///
    text(98 65.3 "real disasters caught" 93 65.3 "(under 55%)", place(e) color("$GREEN") size(medsmall)) ///
    text(86 65.3 "not there yet caught" 81 65.3 "(under 60%)", place(e) color("95 159 117") size(medsmall)) ///
    text(74 65.3 "riders held back", place(e) color("$TERRA") size(medsmall))               ///
    text(28 63.4 "{it:At 63: half of riders wait,}" 22 63.4 "{it:to catch `c6063'-`c5563'% of rough debuts}", place(e) color("$GREY") size(small)) ///
    title(`"{fontface "Lora":If we're worried about rough debuts, where would a bar go?}"', size(vlarge) color("$INK") pos(11) justification(left) span) ///
    subtitle("If riders needed this median score in their last three tests before moving up...", size(medium) color("$GREY") pos(11) justification(left) span) ///
    note("Rough debut = median score of the first 3 tests at the new level under 55% (dark green) or under 60% (light green). Best balance = share of rough debuts" ///
         "caught minus share of ready riders held back, for every line from 55 to 60. An upper bound: some riders held back would still struggle after waiting.", ///
         size(vsmall) color("$GREY") pos(7) span)                                           ///
    caption(`"{fontface "Lora":Any bar is a trade-off. If you want one, the best balance is about 62, so 63 is on the high end.}"', size(medium) color("$TERRA") pos(7) span) ///
    $GBG xsize(12.8) ysize(7.2)
quietly graph export "$figs/3_where_should_the_bar_be.png", replace width(1920)


* ---- F.4  Chart 4: amateurs, open riders and juniors -------------------------------
* MER vs medal scores (all riders). Expect 1st test: AA 67 vs 56, Open 77 vs 63,
*   JR 81 vs 70; within 3: AA 93/83, Open 97/86, JR 93/89; rough per 100:
*   AA 3-23 / 6-37, Open 2-12 / 4-31, JR 2-14 / 3-24
use "$data/chart_base.dta", clear
keep if inlist(dv, "AA", "Open", "JR") & inlist(grp4, 1, 2)
egen dg = group(dv grp4)
kmrow dg
collapse (mean) km1 km3 r55 = med3lt55 r60 = med3lt60, by(dv grp4)
replace r55 = 100 * r55
replace r60 = 100 * r60
gen y = cond(dv == "AA", 3, cond(dv == "Open", 2, 1))
gen yr = y + cond(grp4 == 1, 0.18, -0.18)
foreach v in km1 km3 {
    gen l_`v' = string(`v', "%2.0f") + "%"
}
gen lr = string(r55, "%2.0f") + "-" + string(r60, "%2.0f")
list dv grp4 km1 km3 r55 r60, noobs
reshape wide km1 km3 r55 r60 yr l_km1 l_km3 lr, i(dv y) j(grp4)
local ylab ylabel(3 "{bf:Amateur}" 2 "{bf:Open}" 1 "{bf:Junior/YR}", angle(0) noticks nogrid labcolor("$INK") labsize(medium))
foreach k in 1 3 {
    if `k' == 1 {
        local yopt `"`ylab'"'
        local x0 28
        local x1 96
        local st "60%+ on the 1st test"
    }
    else {
        local yopt "ylabel(none)"
        local x0 60
        local x1 108
        local st "60%+ within 3 tests"
    }
    twoway (rspike km`k'2 km`k'1 y, horizontal lcolor("$TRACK") lwidth(vthick))           ///
           (scatter y km`k'2, msymbol(D) mcolor("$TERRA") msize(large) mlabel(l_km`k'2) mlabpos(9) mlabgap(2) mlabcolor("$INK") mlabsize(medium)) ///
           (scatter y km`k'1, msymbol(O) mcolor("$GREEN") msize(large) mlabel(l_km`k'1) mlabpos(3) mlabgap(2) mlabcolor("$INK") mlabsize(medium)), ///
        `yopt' yscale(range(0.4 3.6) lcolor(none)) ytitle("")                                ///
        xscale(range(`x0' `x1') off) xlabel(none) xtitle("")                              ///
        subtitle("`st'", pos(11) justification(left) color("$INK") size(medium))             ///
        $GBG name(g`k', replace) nodraw
}
twoway (rspike r551 r601 yr1, horizontal lcolor("$GREEN%35") lwidth(thick))                 ///
       (scatter yr1 r551, msymbol(Oh) mcolor("$GREEN")) (scatter yr1 r601, msymbol(O) mcolor("$GREEN") mlabel(lr1) mlabpos(3) mlabcolor("$INK")) ///
       (rspike r552 r602 yr2, horizontal lcolor("$TERRA%35") lwidth(thick))                 ///
       (scatter yr2 r552, msymbol(Dh) mcolor("$TERRA")) (scatter yr2 r602, msymbol(D) mcolor("$TERRA") mlabel(lr2) mlabpos(3) mlabcolor("$INK")), ///
    yscale(range(0.4 3.6) off) ylabel(none) ytitle("") xscale(range(-3 75) off) xlabel(none) xtitle("") ///
    subtitle("Rough debuts per 100", pos(11) justification(left) color("$INK") size(medium)) ///
    $GBG name(g4, replace) nodraw
graph combine g1 g3 g4, cols(3) imargin(small)                                             ///
    title(`"{fontface "Lora":Is it different for amateurs, open riders and juniors?}"', size(vlarge) color("$INK") pos(11) justification(left) span) ///
    subtitle("Riders who had the MER (green circles) vs. riders with medal scores but no MER (terracotta diamonds)", size(medium) color("$GREY") pos(11) justification(left) span) ///
    note("Division from class names near the move-up. Open includes pros and amateurs who rode open; the data can't separate pros." ///
         "Rough debut = median of the first 3 tests under 55% (left) ... 60% (right). Kaplan-Meier for the 60% shares.",                                                 ///
         size(vsmall) color("$GREY") pos(7) span)                                           ///
    caption(`"{fontface "Lora":Juniors adjust fastest. Amateurs without the MER take the longest, but most still get there in 3 tests.}"', size(medium) color("$TERRA") pos(7) span) ///
    graphregion(color("$BG")) xsize(12.8) ysize(7.2)
quietly graph export "$figs/4_aa_open_jr.png", replace width(1920)
graph drop _all


* ---- F.5  Chart 5: why not set the bar at 60? -------------------------------------
* Typical (median) scores before and after moving up, by the middle score of the
* last 3 old-level tests. Expect (before -> after, not there yet per 100):
*   <60 58.2->59.0 62; 60-61 60.5->59.2 58; 61-62 61.5->60.3 46; 62-63 62.5->61.0 35;
*   63-65 63.9->61.8 28; 65+ 66.5->63.7 13
use "$data/chart_base.dta", clear
egen ob = cut(old_med3), at(0 60 61 62 63 65 100) icodes
collapse (median) old = old_med3 new = med3 (mean) r60 = med3lt60 (count) N = time, by(ob)
replace r60 = 100 * r60
gen y   = 6 - ob
gen lr  = string(r60, "%2.0f") + " in 100"
list ob N old new r60, noobs
local ylab ylabel(6 "Under 60" 5 "60-61" 4 "61-62" 3 "62-63" 2 "63-65" 1 "65+", angle(0) noticks nogrid labcolor("$GREY") labsize(medium))
twoway (pcarrow y old y new, lcolor("185 201 189") mcolor("185 201 189") lwidth(thick) msize(medium)) ///
       (scatter y old, msymbol(Oh) mcolor("$GREY") msize(large) mlwidth(medthick))            ///
       (scatter y new, msymbol(O) mcolor("$GREEN") msize(large)),                             ///
    xline(60, lcolor("$TERRA") lpattern(dot)) `ylab' yscale(range(0.5 6.6) lcolor(none)) ytitle("") ///
    xlabel(56 "56%" 58 "58%" 60 "60%" 62 "62%" 64 "64%" 66 "66%" 68 "68%", grid glcolor("$GRID") labcolor("$GREY") noticks) ///
    xscale(range(56 68) lcolor("$RULE")) xtitle("")                                          ///
    text(5 60.9 "{it:before}", place(e) color("$GREY") size(small)) text(5 58.8 "{it:after}", place(w) color("$GREEN") size(small))          ///
    subtitle("Old-level median score: before and after", pos(11) justification(left) color("$GREY") size(medium)) ///
    $GBG name(g1, replace) nodraw
gen r60hi = r60 if r60 >= 50
gen r60lo = r60 if r60 < 50
twoway (bar r60hi y, horizontal barwidth(0.55) color("$TERRA") lwidth(none))                ///
       (bar r60lo y, horizontal barwidth(0.55) color("$SAND") lwidth(none))                 ///
       (scatter y r60, msymbol(none) mlabel(lr) mlabpos(3) mlabgap(2) mlabcolor("$INK") mlabsize(medium)), ///
    yscale(range(0.5 6.6) off) ylabel(none) ytitle("") xscale(range(0 100) off) xlabel(none) xtitle("") ///
    subtitle("Not there yet at the new level", pos(11) justification(left) color("$INK") size(medium)) ///
    $GBG name(g2, replace) nodraw
graph combine g1 g2, cols(2) imargin(small)                                                ///
    title(`"{fontface "Lora":Why not set the bar at 60?}"', size(vlarge) color("$INK") pos(11) justification(left) span) ///
    subtitle("Typical scores before and after moving up, by the median score of a rider's last 3 tests at the old level", size(medium) color("$GREY") pos(11) justification(left) span) ///
    note("All riders, including riders who never earned a medal. Moves up to Third, Fourth or PSG, 2015-2026. Dots are medians within each group." ///
         `""Not there yet" = median score of the first 3 tests at the new level under 60%."', size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":A 60 at your level is about a 59 at the next. Over half who move up at 60-61 aren't there yet.}"', size(medium) color("$TERRA") pos(7) span) ///
    graphregion(color("$BG")) xsize(12.8) ysize(7.2)
quietly graph export "$figs/5_why_not_60.png", replace width(1920)
graph drop _all


log close


* ---- Copy outputs to the synced output folder ------------------------------------
* Runs AFTER the log is closed, so the synced path never shows up in the log.
* Set syncout to a folder to copy the outputs there; leave it "" to skip the copy.
* Missing folders are created.
global syncout ""
capture program drop mkdirp
program define mkdirp
    * make a folder and any missing parent folders
    gettoken p : 0                              // strips the outer quotes
    local p = subinstr(`"`p'"', "\", "/", .)
    local done ""
    local rest `"`p'"'
    while `"`rest'"' != "" {
        local i = strpos(`"`rest'"', "/")
        if `i' == 0 {
            local part `"`rest'"'
            local rest ""
        }
        else {
            local part = substr(`"`rest'"', 1, `i' - 1)
            local rest = substr(`"`rest'"', `i' + 1, .)
        }
        if `"`done'"' == "" local done `"`part'"'
        else local done `"`done'/`part'"'
        capture mkdir `"`done'"'
    }
end
if "$syncout" != "" {
    local stamp = string(date(c(current_date), "DMY"), "%tdCCYYNNDD")
    local dest "$syncout/${post}_`stamp'"
    local nfail 0
    foreach sub in logs figures data {
        quietly mkdirp `"`dest'/`sub'"'
        local files : dir "$outdir/`sub'" files "*"
        foreach f of local files {
            capture copy "$outdir/`sub'/`f'" "`dest'/`sub'/`f'", replace
            if _rc local ++nfail
        }
    }
    if `nfail' == 0 display as text "Done. Outputs copied to the synced output folder (${post}_`stamp')."
    else display as error "`nfail' file(s) could not be copied to the synced output folder. Check global syncout."
}
