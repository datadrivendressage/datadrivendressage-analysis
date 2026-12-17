/******************************************************************************
  DATA DRIVEN DRESSAGE: SHOULD YOU JUST BUY A WARMBLOOD FOR THE MER?
  (REPLICATION FILE)

  Rebuilds the ride data from the original downloads, then reproduces the
  numbers and the charts in this post. In the post's order:
      1  How much will the MER cost you?          chart_money       (C, D.4)
      2  The real cost is time                    chart_time        (B.9)
      3  If you want to ride GP                   chart_path_to_gp  (B.8)
      4  Does a warmblood really score higher?    chart_gap         (A.5)
  Also made, not in the post: chart_survival (B.7, rides to the MER) and
  chart_appendix (APPENDIX, following riders instead of pairs).
  The analysis sections run in this order:
      A  Does a warmblood really score higher, or are its riders just better?
      B  How many rides, and how much time? (Kaplan-Meier; B.10 = Cox check)
      C  Show me the money!
      D  Are all non-warmbloods the same?

  HOW TO RUN
      Set global root below and run the file. The raw downloads are read in
      the RAW PULL block (Part 1), which holds the only folder paths and file
      names; delete that block once the .dta files in output/buythewarmblood/data/ exist.

  ONE-TIME SETUP
      ssc install ftools
      ssc install reghdfe

  FOLDERS
      In raw:
        shows/                  recognized-show results (three sources)
        breeds/                 public horse breed records
        xwalks/                 breed crosswalk
        fees/                   prize-list fees (two sources)
        medalists/              medalist score files (A.4)
      In root:
        do/              this file
        raw/             the raw downloads (above)
      In outroot (a separate drive/folder, set below; NOT the synced root):
        output/buythewarmblood/      this do-file's own folder (made by the file):
          data/          all_rides.dta, mer_rides.dta, fees.dta, km_pairs.dta,
                         expanded_3src.dta, medalist_rides.dta, path_to_gp.dta
          figures/       the charts (.png)
          logs/          the log (warmblood_mer.log)

  DATA (in output/buythewarmblood/data)
    all_rides.dta   one row per recognized-show test, 2013-2026
      src          source (s1, s2, s3)      show        show id
      date, year   show date, year          class_name  class
      rider, rk    rider name, simplified   horse, hk   horse name, simplified
      breed_grp    1 warmblood, 2 pony/Iberian/Friesian, 3 TB/QH/Arabian/
                   Morgan etc., 4 cross/other;  fine = detailed breed
      pct          score (%)                level, test Second-Fourth, test no.
      j1-j7, nj    judges and number of judges;  judge1 = first judge
      mer          Second-Fourth Level, Test 2 or 3
    mer_rides.dta   MER tests only (scores 30-90%), repeats across sources dropped
    fees.dta        prize-list fee lines, 2025 on
    km_pairs.dta    one row per horse-rider pair at a level (built in B.1)
    path_to_gp.dta  months to the MER per level and breed group (built in B.6)

  CONTENTS
      PART 1  BUILD THE DATA (RAW PULL)
        1.1  Helper programs            1.6  Name -> breed map
        1.2  Breed crosswalk            1.7  Source 2 results
        1.3  Source 1 results           1.8  Combine; save
        1.4  Source 3 results           1.9  Prize-list fees
        1.5  Public breed records         1.10 Medalist score files

      PART 2  ANALYSIS
        A  Does a warmblood really score higher?
        B  So how many more rides does that cost? (B.10: Cox robustness)
        C  Show me the money!
        D  Are all non-warmbloods the same?
        APPENDIX  Following riders instead of horse-rider pairs

  Riders and horses are keyed by simplified name (lowercase, trimmed, single
  spaces), so they line up across sources. Where a source has no breed, the
  horse is matched by name; names with more than one breed stay unmatched.
  The log starts at Part 2, and saves are quiet, so no folder paths are printed.
  Scores are in percentage points (62% vs. 63% = 1 point).
  Each section lists the numbers it should reproduce ("Expect:").
******************************************************************************/

clear all
set more off
version 16

* >>> SET THIS to the folder that holds raw/ <<<
global root  "."
global raw   "$root/raw"          // raw files = the raw/ folder inside root (do not set raw anywhere else)
* Outputs go OUTSIDE the root (root = where the raw files sync), so nothing
* written by this file sits in, or prints, the synced folder's path.
* Every do-file gets its own output folder: output/<post>/ with data/, figures/
* and logs/. The folders are created below if they do not exist yet.
global outroot "."                            // <-- SET THIS: where outputs and logs go
global post  "buythewarmblood"                // <-- name of this post's folder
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

* Programs used in both parts (keep these if you delete the RAW PULL block)
capture program drop finenum
program define finenum
    capture label drop fine
    gen byte fine_n = .
    local i 1
    foreach b in "Warmblood" "Friesian" "Iberian" "Pony/cob" "Cross/other" "Morgan" "Arabian" "QH/Paint/App" "Thoroughbred" {
        replace fine_n = `i' if fine == "`b'"
        label define fine `i' "`b'", add
        local ++i
    }
    label values fine_n fine
end

* Shows per weekend trip, 2025-26 (used in B.7 and C.1). A horse-rider pair's
* show ids that start within a day of the previous one's end are one trip
* (e.g. Show I on Saturday + Show II on Sunday). Trips with an MER test only.
capture program drop showtrips
program define showtrips
    preserve
    use "$data/all_rides.dta", clear
    quietly keep if inrange(pct, 30, 90) & rk != "" & hk != "" & year >= 2025
    collapse (min) d0 = date (max) d1 = date (sum) m = mer, by(rk hk show)
    sort rk hk d0 show
    by rk hk: gen gap = d0 - d1[_n - 1]
    gen long trip = sum(!inrange(gap, 0, 1))
    collapse (sum) m (count) ids = d0, by(trip)
    quietly keep if m > 0
    quietly summarize ids
    scalar SHOWS_PER_TRIP = round(r(mean), 0.01)
    local ntrips = r(N)
    quietly summarize m
    scalar MER_PER_TRIP = round(r(mean), 0.01)
    display as result "shows per weekend trip: " SHOWS_PER_TRIP "   MER tests per trip (observed): " ///
        MER_PER_TRIP "   trips: " `ntrips'
    restore
end


*=============================================================================
*  RAW PULL: START
*  Everything from here to "RAW PULL: END" reads the raw downloads and builds
*  the .dta files in data/. It is the only part with folder paths and file
*  names. Once the .dta files exist you can delete this whole block, and the
*  rest of the file still runs.
*=============================================================================

* (raw files are read from $raw, set at the top next to root)

* Downloaded files
local xwalk_file    "xwalk_breed.csv"
local src1_glob     "source1_results_20*.csv"
local src1_2026     "source1_results_2026_with_breed.csv"
local src2_file     "source2_results_2019_2026.csv"
local src3_horses   "source3_horses_2026.csv"
local src3_results  "source3_results_2026.csv"
local breed_archive "breed_records_archive.csv"
local breed_current "breed_records_2026.csv"
local fees1_file    "source1_prizelist_fees.csv"
local fees2_file    "source2_prizelist_fees.csv"
local med_dir       "medalists"


/******************************************************************************
  PART 1  BUILD THE DATA
******************************************************************************/

* ---- 1.1  Helper programs --------------------------------------------------

capture program drop normname
program define normname
    args newvar oldvar
    * same as the Python version: any run of whitespace (tabs, non-breaking
    * spaces too) -> one space, trimmed, Unicode-aware lower case. Plain
    * lower()/strtrim() miss those and split one horse-rider pair into two.
    gen `newvar' = ustrlower(ustrtrim(ustrregexra(`oldvar', "\s+", " ")))
end

* detailed breed (string "fine") from the normalized breed key + group
capture program drop finebreed
program define finebreed
    gen fine = ""
    replace fine = "Warmblood"   if breed_grp == 1
    replace fine = "Cross/other" if breed_grp == 4
    replace fine = "Pony/cob"    if breed_grp == 2
    replace fine = "Iberian"     if breed_grp == 2 & ustrregexm(bkey, "lusit|andalus|\bpre\b|p\.r\.e|spanish|iberian|lipiz|lippiz|lipizz|^lu$|^an$|^li$|pura raza")
    replace fine = "Friesian"    if breed_grp == 2 & ustrregexm(bkey, "fries|freis|^fr$|^frie$")
    replace fine = "Other"       if breed_grp == 3
    replace fine = "QH/Paint/App" if breed_grp == 3 & ustrregexm(bkey, "quarter|\bqh|paint|apha|appal|appy|appendix|apdx|appex|pinto|stock|mustang|^ap$|spotted|aqha")
    replace fine = "Morgan"      if breed_grp == 3 & ustrregexm(bkey, "morgan|^mo$")
    replace fine = "Arabian"     if breed_grp == 3 & ustrregexm(bkey, "arab|^ar$")
    replace fine = "Thoroughbred" if breed_grp == 3 & ustrregexm(bkey, "thorough|throughbred|thbred|\btb\b|ottb")
end


* ---- 1.2  Breed crosswalk ---------------------------------------------------
* (1 = warmblood, 2 = pony/Iberian/Friesian,
*     3 = TB/QH/Arabian/Morgan etc., 4 = crosses/other)
import delimited using "$raw/xwalks/`xwalk_file'", clear varnames(1) ///
    stringcols(1) encoding(utf-8)
normname bkey breed_key
drop if bkey == ""        // the crosswalk has a blank key; drop it so horses
                          // with no breed stay unmatched
duplicates drop bkey, force
keep bkey breed_grp
finebreed
tempfile xwalk
quietly save `xwalk'

* ---- 1.3  Source 1 results (breed on the record) ----------------------------
local files : dir "$raw/shows" files "`src1_glob'"
local files `"`files' "`src1_2026'""'
tempfile s1
local first 1
foreach f of local files {
    import delimited using "$raw/shows/`f'", clear varnames(1) ///
        stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
    keep show_id show_start class_name rider horse horse_breed total_pct judge*_name horse_age
    if `first' {
        quietly save `s1'
        local first 0
    }
    else {
        append using `s1'
        quietly save `s1', replace
    }
}
use `s1', clear
normname bkey horse_breed
merge m:1 bkey using `xwalk', keep(master match) nogen
gen src  = "s1"
gen show = "b" + show_id
gen date = date(show_start, "YMD")
gen pct  = real(subinstr(strtrim(total_pct), "%", "", .))
forvalues i = 1/7 {
    cap rename judge`i'_name j`i'
}
gen age = real(horse_age)
gen division = ""
keep src show date class_name rider horse breed_grp fine pct j* age division
quietly save `s1', replace
* names with a known breed, for matching source-2 horses
keep if !missing(breed_grp)
keep horse breed_grp fine
tempfile names_s1
quietly save `names_s1'

* ---- 1.4  Source 3 results + horse records (2026) ---------------------------
tempfile s3h s3r
local hf : dir "$raw/shows" files "`src3_horses'"
local first 1
foreach f of local hf {
    import delimited using "$raw/shows/`f'", clear varnames(1) stringcols(_all) ///
        encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
    keep show_id horse_name breed
    if `first' {
        quietly save `s3h'
        local first 0
    }
    else {
        append using `s3h'
        quietly save `s3h', replace
    }
}
use `s3h', clear
normname bkey breed
merge m:1 bkey using `xwalk', keep(master match) nogen
normname hk horse_name
quietly save `s3h', replace
preserve
keep if !missing(breed_grp)
keep horse_name breed_grp fine
rename horse_name horse
tempfile names_s3
quietly save `names_s3'
restore
bysort show_id hk: keep if _n == 1
keep show_id hk breed_grp fine
quietly save `s3h', replace

local rf : dir "$raw/shows" files "`src3_results'"
local first 1
foreach f of local rf {
    import delimited using "$raw/shows/`f'", clear varnames(1) stringcols(_all) ///
        encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
    keep show_id date class_name rider horse total division judge_e judge_h judge_c judge_m judge_b
    if `first' {
        quietly save `s3r'
        local first 0
    }
    else {
        append using `s3r'
        quietly save `s3r', replace
    }
}
use `s3r', clear
normname hk horse
merge m:1 show_id hk using `s3h', keep(master match) nogen
gen src  = "s3"
gen show = "a" + show_id
gen date2 = date(date, "YMD")
drop date
rename date2 date
gen pct = real(total)
local k 1
foreach v in judge_e judge_h judge_c judge_m judge_b {
    rename `v' j`k'
    local ++k
}
keep src show date class_name rider horse breed_grp fine pct j* division
quietly save `s3r', replace

* ---- 1.5  Public breed records -> name/breed pairs -----------------------------
tempfile names_reg
import delimited using "$raw/breeds/`breed_archive'", clear ///
    varnames(1) stringcols(_all) encoding(utf-8) bindquote(strict)
keep horse_name primary_breed
quietly save `names_reg'
import delimited using "$raw/breeds/`breed_current'", clear ///
    varnames(1) stringcols(_all) encoding(utf-8) bindquote(strict)
keep horse_name primary_breed
append using `names_reg'
normname bkey primary_breed
merge m:1 bkey using `xwalk', keep(master match) nogen
keep if !missing(breed_grp)
rename horse_name horse
keep horse breed_grp fine
quietly save `names_reg', replace

* ---- 1.6  Name -> breed map: keep names with ONE breed across sources --------
use `names_s1', clear
append using `names_s3' `names_reg'
normname hk horse
drop if hk == ""
* detailed breed by name: kept only if the name has one detailed breed
encode fine, gen(_f)
bysort hk: egen _fmin = min(_f)
bysort hk: egen _fmax = max(_f)
replace fine = "" if _fmin != _fmax
bysort hk: egen _min = min(breed_grp)
bysort hk: egen _max = max(breed_grp)
keep if _min == _max
bysort hk: keep if _n == 1
keep hk breed_grp fine
rename breed_grp grp_byname
rename fine fine_byname
tempfile namemap
quietly save `namemap'

* ---- 1.7  Source 2 results (no breed field: match by horse name) -------------
import delimited using "$raw/shows/`src2_file'", clear ///
    varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
normname hk horse
merge m:1 hk using `namemap', keep(master match) nogen
gen src  = "s2"
gen show = "c" + show_id
gen date = date(class_date, "MDY")
gen pct  = real(total)
rename grp_byname breed_grp
rename fine_byname fine
local k 1
foreach v in judge_b judge_c judge_e judge_h judge_m {
    rename `v' j`k'
    local ++k
}
keep src show date class_name rider horse breed_grp fine pct j* division

* ---- 1.8  Combine, levels, tests, judges; save -------------------------------
append using `s1' `s3r'
normname rk rider
normname hk horse
gen year = year(date)

* Expanded copy for A.4: all years, all levels and tests (national + FEI).
* Freestyles and youth/pony/para FEI tests are left out.
preserve
    gen cx = lower(class_name)
    gen xlev  = proper(ustrregexs(1)) if ustrregexm(cx, "(training|first|second|third|fourth) level,? test ([0-9])")
    gen xtest = ustrregexs(2)         if ustrregexm(cx, "(training|first|second|third|fourth) level,? test ([0-9])")
    gen byte bad = ustrregexm(cx, "freestyle|musical|kur|junior|young rider|children|pony|para|grade|intro|tot|western|eventing|special|u25|prelim|8 yr|developing")
    replace xlev = "PSG" if xlev == "" & !bad & ustrregexm(cx, "prix st|\bpsg\b")
    replace xlev = "I2"  if xlev == "" & !bad & ustrregexm(cx, "intermediate (ii|2)\b")
    replace xlev = "I1"  if xlev == "" & !bad & ustrregexm(cx, "intermediate (i|1|a|b)\b")
    replace xlev = "GP"  if xlev == "" & !bad & ustrregexm(cx, "grand prix")
    replace xtest = "fei" if xtest == "" & xlev != ""
    replace xtest = cond(xtest == "2", "9", cond(xtest == "3", "2", cond(xtest == "4", "3", xtest))) ///
        if xlev == "Second" & date < mdy(12, 1, 2014)
    keep src show date year rk hk breed_grp pct xlev xtest j?
    quietly save "$data/expanded_3src.dta", replace
restore

keep if year >= 2013 & !missing(year)     // all source-1 years; source 2 starts in 2019

gen cn = lower(class_name)
gen level = ustrregexs(1) if ustrregexm(cn, "(first|second|third|fourth) level,? test ([0-9])")
gen test  = real(ustrregexs(2)) if ustrregexm(cn, "(first|second|third|fourth) level,? test ([0-9])")
* Before Dec 1, 2014, Second Level had four tests and the MER-equivalent tests
* were 3 and 4: relabel them 2 and 3 (and the old Test 2 as 9) so "Test 2 or 3"
* picks the right tests everywhere below.
replace test = cond(test == 2, 9, cond(test == 3, 2, cond(test == 4, 3, test))) ///
    if level == "second" & date < mdy(12, 1, 2014)
* judges on the ride: count, and the name when there is exactly one
foreach v of varlist j? {
    replace `v' = strtrim(`v')
}
egen nj = rownonmiss(j?), strok
gen judge1 = ""
foreach v of varlist j? {
    replace judge1 = `v' if judge1 == "" & `v' != ""
}
gen byte mer = inlist(level, "second", "third", "fourth") & inlist(test, 2, 3)
replace level = proper(level)
quietly save "$data/all_rides.dta", replace

* MER-test ride file
keep if mer & inrange(pct, 30, 90)
duplicates drop date rk hk level test pct, force     // drops 103
label define grp 1 "Warmblood" 2 "Pony/Iberian/Friesian" ///
                 3 "TB/QH/Arab/Morgan etc" 4 "Cross/other"
label values breed_grp grp
gen byte pass = pct >= 63

quietly save "$data/mer_rides.dta", replace

* ---- 1.9  Prize-list fees, 2025 on (recognized, not cancelled) ---------------

import delimited using "$raw/fees/`fees2_file'", ///
    clear varnames(1) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
gen fshow = "b" + show_id + "_" + year
destring year, replace
keep fshow year line amounts
tempfile f2
quietly save `f2'

import delimited using "$raw/fees/`fees1_file'", ///
    clear varnames(1) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
keep if cancelled == "no" & likely_schooling == "no"
gen year = real(substr(start_date, 1, 4))
gen fshow = "a" + event_or_show_id
keep fshow year line amounts
append using `f2'
keep if year >= 2025
gen a = real(ustrregexs(0)) if ustrregexm(amounts, "^[^;, |]+")
quietly save "$data/fees.dta", replace



* ---- 1.10  Medalist score files (for A.4) -------------------------------------
* Every recognized test ridden by 2019-2026 bronze/silver/gold medalists.
* No breed field: horses are matched by name with the map from 1.6.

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
duplicates drop
drop if strpos(lower(class), "freestyle")
* "Last, First" -> "first last"
gen first = strtrim(substr(rider, strpos(rider, ",") + 1, .)) if strpos(rider, ",")
gen last  = cond(strpos(rider, ","), strtrim(substr(rider, 1, strpos(rider, ",") - 1)), strtrim(rider))
replace first = "" if missing(first)
gen rname = first + " " + last
normname rk rname
normname hk horse
merge m:1 hk using `namemap', keep(master match) nogen
rename grp_byname breed_grp
gen double date2 = date(ustrregexra(date, " - .*", ""), "MDY")
drop date
rename date2 date
gen year = year(date)
gen pct  = real(score)
gen xlev = ""
foreach L in Training First Second Third Fourth {
    replace xlev = "`L'" if strtrim(level) == "`L'"
}
replace xlev = "PSG" if inlist(strtrim(level), "Prix St. Georges", "Prix St Georges")
replace xlev = "I1"  if strtrim(level) == "Intermediate I"
replace xlev = "I2"  if strtrim(level) == "Intermediate II"
replace xlev = "GP"  if strtrim(level) == "Grand Prix"
gen xtest = strtrim(test) if inlist(xlev, "Training", "First", "Second", "Third", "Fourth")
replace xtest = "fei" if inlist(xlev, "PSG", "I1", "I2", "GP") & lower(strtrim(test)) == "regular"
replace xtest = cond(xtest == "2", "9", cond(xtest == "3", "2", cond(xtest == "4", "3", xtest))) ///
    if xlev == "Second" & date < mdy(12, 1, 2014)
gen src = "med"
gen show = "m" + record_id
* judges: "A. Name, B. Name" -> j1, j2, ...
split judges, parse(",") generate(j)
foreach v of varlist j? {
    replace `v' = strtrim(`v')
}
keep src show date year rk hk breed_grp pct xlev xtest j?
quietly save "$data/medalist_rides.dta", replace

*=============================================================================
*  RAW PULL: END
*=============================================================================


/******************************************************************************
  PART 2  ANALYSIS
******************************************************************************/

capture log close
log using "$logs/warmblood_mer.log", replace text

* Chart look, used by every chart below (cream background, Lora titles,
* Inter text, direct labels instead of legends, the takeaway in terracotta).
* On a Mac or PC with the Lora and Inter fonts installed; Stata falls back
* to its own fonts otherwise.
global BG    "246 243 235"
global INK   "36 43 38"
global GREY  "108 111 105"
global GRID  "235 229 216"
global RULE  "227 221 208"
global GREEN "67 136 97"
global TERRA "179 94 58"
global TERRA_LT "212 168 146"
global SAND  "223 205 150"
global GOLD  "178 140 69"
global CROSS "157 151 127"
global SRC   "Publicly posted results from select recognized shows, 2013-2026."
global GFRAME `"graphregion(color("$BG") margin(l=2 r=4 t=3 b=2)) plotregion(color("$BG") lcolor(none)) legend(off)"'
capture graph set window fontface "Inter"



/******************************************************************************
  A  DOES A WARMBLOOD REALLY SCORE HIGHER, OR ARE ITS RIDERS JUST BETTER?
******************************************************************************/

* ---- A.0  Sample ------------------------------------------------------------------
* Second-Fourth Level, Tests 2 and 3, scores 30-90%, 2013-2026.
* Expect: 52,770 tests (s1 38,656 / s2 10,375 / s3 3,739); breed known for 89% (s1),
*   74% (s2), 36% (s3)

use "$data/mer_rides.dta", clear
count
gen byte breed_known = !missing(breed_grp)
tabstat breed_known, by(src) stat(mean n) format(%4.2f)


* ---- A.1  How often each breed group reaches 63% -----------------------------------
* Expect (tests / share 63%+ / median): warmblood 27,775 / .55 / 63.6,
*   pony/Iberian/Friesian 6,927 / .44 / 62.4, cross 4,862 / .37 / 61.5,
*   TB/QH etc. 3,908 / .26 / 60.6

tabstat pass pct, by(breed_grp) stat(n mean p50) format(%9.3f) nototal
table level breed_grp, contents(mean pass) format(%9.3f)


* ---- A.2  Same rider, different horses ----------------------------------------------
* Riders who showed more than one breed group; rider FE + level-by-year FE,
* standard errors clustered by rider.
* Expect: 14,178 tests, 1,057 riders; vs. warmblood: pony etc. -0.96,
*         TB/QH -1.91 [-2.36, -1.46], cross -0.81

preserve
keep if !missing(breed_grp) & rk != ""
bysort rk breed_grp: gen byte _t = _n == 1
bysort rk: egen n_grp = total(_t)
keep if n_grp > 1
egen rider_n = group(rk)
egen ly = group(level year)
qui count
di "within-rider sample rows: " r(N) 
qui levelsof rider_n
di "riders: " r(r) 

cap which reghdfe
if _rc == 0 {
    reghdfe pct ib1.breed_grp, absorb(rider_n ly) vce(cluster rider_n)
}
else {
    areg pct ib1.breed_grp i.ly, absorb(rider_n) vce(cluster rider_n)
}
scalar GAP = -_b[3.breed_grp]      // TB/QH gap used in the money model
di "TB/QH same-rider gap: " %5.2f GAP 
restore


* ---- A.2b  All riders (not just riders who switched breeds) ------------------------
* Same model without rider FE, on every MER test with a known breed.
* Expect: 43,471 tests, 6,998 riders; vs. warmblood: pony etc. -1.23,
*         TB/QH -3.06 [-3.39, -2.72], cross -2.00
*   -> about 40% of the raw TB/QH gap is the rider (1 - 1.91/3.06 = 38%)

use "$data/mer_rides.dta", clear
keep if !missing(breed_grp) & rk != ""
egen rider_n = group(rk)
egen ly = group(level year)
reghdfe pct ib1.breed_grp, absorb(ly) vce(cluster rider_n)


* ---- A.3  Does the gap hold up? -------------------------------------------------------
* Expect (TB/QH vs. warmblood): main -1.91; breed on the record only (s1) -1.90;
*   + horse age -1.93; rider-by-year FE -1.51 [-2.21, -0.80]; Second -2.13,
*   Third -2.25, Fourth -0.96 (not significant); AA classes -2.87 (65 riders); Open -1.49

use "$data/mer_rides.dta", clear
keep if !missing(breed_grp) & rk != ""
gen cnl = lower(class_name)
gen dv = ""
replace dv = "AA"   if ustrregexm(lower(division), "amateur")
replace dv = "Open" if dv == "" & ustrregexm(lower(division), "open")
replace dv = "AA"   if src == "s1" & ustrregexm(cnl, "adult amateur|\baa\b") & !ustrregexm(cnl, "open")
replace dv = "Open" if src == "s1" & ustrregexm(cnl, "open") & !ustrregexm(cnl, "amateur|\baa\b|jr|junior|young")
replace age = . if !inrange(age, 3, 30)
egen ly = group(level year)
egen ry = group(rk year)
egen rider_n = group(rk)
tempfile rob
quietly save `rob'

cap program drop gapfe
program define gapfe
    args cond absorbvars label extra
    preserve
    keep if `cond'
    bysort rk breed_grp: gen byte _t = _n == 1
    bysort rk: egen n_grp = total(_t)
    keep if n_grp > 1
    di as txt _n "--- `label'"
    reghdfe pct ib1.breed_grp `extra', absorb(`absorbvars') vce(cluster rider_n)
    restore
end

gapfe "1"               "rider_n ly" "Main"
gapfe `"src == "s1""'  "rider_n ly" "Breed from horse record only"
use `rob', clear
gen agebin = irecode(age, 6, 9, 13, 17, 30)
gapfe `"src == "s1" & !missing(age)"' "rider_n ly" "Breed from horse record + horse age bins" "i.agebin"
gapfe "1"               "ry ly"      "Stricter: rider-by-year FE"
foreach L in Second Third Fourth {
    gapfe `"level == "`L'""' "rider_n ly" "`L' Level only"
}
gapfe `"dv == "AA""'    "rider_n ly" "AA classes only"
gapfe `"dv == "Open""'  "rider_n ly" "Open classes only"



* ---- A.4  More data: does the gap change? ------------------------------------------
* Compares 2019-26 only, all levels and tests (national + FEI), and the medalist score
* files. The same ride seen in two sources (same rider, horse, level, test and
* score within 7 days) is kept once, preferring the show-results row.
* Level FE here = level x test x year.
* Expect (TB/QH vs. warmblood; all riders / same rider [95%] / riders who switched):
*   0 main, MER tests 2013-26:              -2.96 / -1.91 [-2.38, -1.45] / 1,040
*   1 2019-26 only:                         -3.01 / -1.91 [-2.43, -1.39] /   780
*   2 all levels and tests:                 -2.92 / -1.79 [-1.99, -1.59] / 3,843
*   3 medalist files only, MER tests:       -2.27 / -2.33 [-2.78, -1.88] /   864
*   4 3 sources + medalist, MER tests:      -2.58 / -2.20 [-2.54, -1.85] / 1,724
*   5 everything (390,562 tests):           -2.76 / -1.88 [-2.07, -1.70] / 5,027
* (Row 0 differs slightly from A.2 because this de-duplication is stricter and
*  the level FE includes the test number.)

use "$data/expanded_3src.dta", clear
gen src3 = "three"
append using "$data/medalist_rides.dta"
replace src3 = "med" if src3 == ""
keep if xlev != "" & xtest != "" & inrange(pct, 30, 90) & rk != "" & !missing(date)
gen double p3 = round(pct, .001)
egen long pk = group(rk hk xlev xtest p3), missing
gen byte srank = src3 == "med"
sort pk date srank, stable
by pk: gen gapd = date - date[_n - 1]
drop if !missing(gapd) & gapd <= 7
gen byte mer = inlist(xlev, "Second", "Third", "Fourth") & inlist(xtest, "2", "3")
tempfile exp
quietly save `exp'

capture program drop gapspec
program define gapspec
    args cond label
    preserve
    quietly keep if `cond' & !missing(breed_grp)
    egen long rid = group(rk)
    egen long lty = group(xlev xtest year)
    display as text _n "--- `label': all riders"
    reghdfe pct ib1.breed_grp, absorb(lty) vce(cluster rid)
    bysort rk breed_grp: gen byte _t = _n == 1
    bysort rk: egen n_grp = total(_t)
    quietly keep if n_grp > 1
    display as text _n "--- `label': same rider"
    reghdfe pct ib1.breed_grp, absorb(rid lty) vce(cluster rid)
    restore
end

gapspec `"src3 == "three" & mer"'                "0 main (2013-2026)"
gapspec `"src3 == "three" & mer & year >= 2019"' "1 2019-2026 only"
gapspec `"src3 == "three""'                      "2 all levels and tests"
gapspec `"src3 == "med" & mer"'                  "3 medalist files only"
gapspec "mer"                                    "4 3 sources + medalist"
gapspec "1"                                      "5 everything"


* ---- A.5  Chart: is it the horse or the rider? (chart_gap.png) ------------------
* All-riders gap (grey) and same-rider gap (terracotta, with its 95% range) by
* detailed breed, from the two models in D.2.
* Expect: TB all riders -3.2, same rider -1.8; takeaway "about 1.8 points lower.
*   The rest of the 3.2-point gap is who's riding."

use "$data/mer_rides.dta", clear
keep if rk != ""
finenum
keep if !missing(fine_n)
egen rider_n = group(rk)
egen ly = group(level year)
quietly reghdfe pct ib1.fine_n, absorb(ly) vce(cluster rider_n)
matrix A = r(table)
bysort rk fine_n: gen byte _t = _n == 1
bysort rk: egen n_fine = total(_t)
quietly reghdfe pct ib1.fine_n if n_fine > 1, absorb(rider_n ly) vce(cluster rider_n)
matrix W = r(table)

clear
quietly set obs 8
gen b = _n + 1
foreach v in all same lo hi {
    gen double `v' = .
}
forvalues i = 2/9 {
    quietly replace all  = A[1, `i'] if b == `i'
    quietly replace same = W[1, `i'] if b == `i'
    quietly replace lo   = W[5, `i'] if b == `i'
    quietly replace hi   = W[6, `i'] if b == `i'
}
gen str20 name = ""
replace name = "Friesians*"        if b == 2
replace name = "Iberians"          if b == 3
replace name = "Ponies & cobs"     if b == 4
replace name = "Crosses & other"   if b == 5
replace name = "Morgans"           if b == 6
replace name = "Arabians"          if b == 7
replace name = "QHs, Paints, Apps" if b == 8
replace name = "Thoroughbreds"     if b == 9
gsort -all
gen y   = _N - _n + 1                     // top row = smallest all-riders gap
gen ylo = y - 0.24
gen lab = string(same, "%3.1f")
gen pos = cond(same >= all, 3, 9)
list name all same lo hi, noobs sep(0)

local yl
forvalues i = 1/`=_N' {
    local yl `yl' `=y[`i']' "`=name[`i']'"
}
quietly summarize all if b == 9
local tb_all = string(-r(mean), "%3.1f")
quietly summarize same if b == 9
local tb_same = string(-r(mean), "%3.1f")
quietly summarize all if y == 1
local ba = r(mean)
quietly summarize same if y == 1
local bs = r(mean)

twoway (rspike all same y, horizontal lcolor("$SAND") lwidth(vthick))                    ///
       (rspike lo hi ylo, horizontal lcolor("$TERRA_LT") lwidth(thin))                    ///
       (scatter y all, msymbol(O) mcolor("$GREY") mlcolor("$BG") msize(medlarge))         ///
       (scatter y same, msymbol(O) mcolor("$TERRA") mlcolor("$BG") msize(large)           ///
            mlabel(lab) mlabvposition(pos) mlabgap(1.5) mlabcolor("$TERRA")               ///
            mlabsize(medsmall))                                                          ///
       (pcarrowi -0.6 `=`ba'+0.25' -0.15 `=`ba'+0.03', lcolor("$GREY") mcolor("$GREY")  ///
            lwidth(thin) barbsize(1.2))                                                  ///
       (pcarrowi -0.6 `=`bs'+0.15' -0.15 `=`bs'+0.04', lcolor("$TERRA") mcolor("$TERRA") ///
            lwidth(thin) barbsize(1.2)),                                                 ///
    xline(0, lcolor("$GREEN") lwidth(medthick))                                          ///
    text(8.5 0.06 "{bf:warmbloods}", place(e) color("$GREEN") size(medsmall))            ///
    text(-0.8 `=`ba'+0.25' "{it:everyone who rides one}", place(e) color("$GREY") size(small)) ///
    text(-0.8 `=`bs'+0.15' "{it:same riders, other horses}", place(e) color("$TERRA") size(small)) ///
    ylabel(`yl', angle(0) noticks nogrid labcolor("$INK") labsize(medsmall))             ///
    yscale(range(-1.1 8.7) lcolor(none)) ytitle("")                                      ///
    xlabel(-4(1)0, grid glcolor("$GRID") labcolor("$GREY") noticks)                      ///
    xscale(range(-4.2 0.6) lcolor("$RULE")) xtitle("")                                   ///
    title(`"{fontface "Lora":Is it the horse or the rider? A bit of both.}"', size(vlarge) ///
          color("$INK") pos(11) justification(left) span)                              ///
    subtitle("Points below warmbloods on MER tests", size(medium) color("$GREY") pos(11) ///
          justification(left) span)                                                    ///
    note("$SRC Thin line: the range we're fairly sure of (95%).  *Friesians: small group.", ///
          size(vsmall) color("$GREY") pos(7) span)                                     ///
    caption(`"{fontface "Lora":Same rider on a TB: about `tb_same' points lower. The rest of the `tb_all'-point gap is who's riding.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                    ///
    $GFRAME xsize(12.8) ysize(7.2)
quietly graph export "$figs/chart_gap.png", replace width(1920)



/******************************************************************************
  B  SO HOW MANY MORE RIDES DOES THAT COST?
******************************************************************************/

* ---- B.1  Horse-rider pairs at a level, ride by ride ----------------------------
* Event = 3 passes (63%+) from 3 different judges, or 2 if one is a panel.
* Pairs that stop showing count as "not yet" (censored), not "failed".

* rider's average at the level below (all tests, any horse)
use "$data/all_rides.dta", clear
keep if !missing(level) & inrange(pct, 30, 90) & rk != ""
duplicates drop date rk hk level test pct, force
gen lvn = (level == "First") + 2*(level == "Second") + 3*(level == "Third") + 4*(level == "Fourth")
tempfile alllev
quietly save `alllev'
collapse (mean) prior_avg = pct, by(rk lvn)
replace lvn = lvn + 1
tempfile prior
quietly save `prior'

use `alllev', clear
keep if inlist(test, 2, 3) & inrange(lvn, 2, 4)
merge m:1 rk lvn using `prior', keep(master match) nogen

* order rides within pair (sort is stable so ties keep file order)
egen pair = group(rk hk level)
sort pair date test pct, stable     // same-day rides: lower test, then lower score first (as in Python)
by pair: gen k = _n
gen byte pass  = pct >= 63
gen byte panel = pass & nj >= 2
gen byte nojdg = pass & nj == 0
* single-judge passes count once per judge
gen byte single = pass & nj == 1
bysort pair judge1 single (k): gen byte newjudge = single & _n == 1
sort pair k
by pair: gen panel_cum = sum(panel)
by pair: gen ok_cum = sum(panel + newjudge + nojdg)
gen byte hit = (panel_cum >= 1 & ok_cum >= 2) | ok_cum >= 3
by pair: egen t_event = min(cond(hit, k, .))
* calendar time and shows (for B.4)
by pair: gen double d0 = date[1]
by pair: egen double d_event = min(cond(hit, date, .))
by pair: gen double d_last = date[_N]
bysort pair show (k): gen byte newshow = _n == 1
sort pair k
by pair: egen n_shows = total(newshow & (missing(d_event) | date <= d_event))
by pair: gen n_rides = _N
by pair: keep if _n == 1
gen time  = cond(missing(t_event), n_rides, t_event)
gen event = !missing(t_event)
quietly save "$data/km_pairs.dta", replace     // used again in C and D


* ---- B.2  Rides to the MER by breed group ----------------------------------------
* Expect medians: warmblood 5, pony/Iberian/Friesian 6, cross 10, TB/QH 14 rides
*   MER by ride 15: warmblood 85%, pony etc 73%, cross 58%, TB/QH 57%
* (breed group of the pair = breed on its first ride; 13,108 pairs with a known breed)
stset time, failure(event)
sts list, by(breed_grp) at(3 6 10 15) failure
stci, by(breed_grp) median


* ---- B.3  By the rider's average at the level below --------------------------------
* Expect medians (warmblood vs. TB/QH): 64%+ 4 vs. 9; 62-64% 7 vs. not reached
*   (37% by ride 15); 60-62% 10 vs. not reached (17% by ride 15)

gen pb = irecode(prior_avg, 60, 62, 64, 100) if !missing(prior_avg)
label define pb 0 "60 or less" 1 "60-62" 2 "62-64" 3 "64+"
label values pb pb
preserve
    keep if inlist(breed_grp, 1, 3)
    stci, by(pb breed_grp) median
    sts list, by(pb breed_grp) at(6 10 15) failure
restore



* ---- B.4  What about time? Months and shows to the MER ------------------------------
* Months from the pair's first MER test at the level to the ride that earned the
* MER; pairs that stopped showing are censored at their last ride.
* Expect (warmblood vs. TB/QH):
*   all riders: median 9.0 months vs. not reached (43% by 36 months)
*               MER by 6/12/24/36 months: WB .45/.60/.73/.79, TB/QH .12/.19/.33/.43
*   64%+ at the level below: 3.6 vs. 23.7 months
*   62-64%: 12.0 months vs. not reached (34% by 36 months)
*   shows to the MER (all riders): median 4 vs. 9
*   shows per year at the level (pairs with 3+ shows over 6+ months):
*               WB 3.7, TB/QH 3.4

use "$data/km_pairs.dta", clear
keep if inlist(breed_grp, 1, 3)
gen months = (cond(event, d_event, d_last) - d0) / 30.44
replace months = 0.001 if months == 0    // same-day MER: keep it (Stata drops time 0)
gen pb = irecode(prior_avg, 60, 62, 64, 100) if !missing(prior_avg)
stset months, failure(event)
stci, by(breed_grp) median
sts list, by(breed_grp) at(6 12 24 36) failure
preserve
    keep if inlist(pb, 2, 3)
    stci, by(pb breed_grp) median
    sts list, by(pb breed_grp) at(12 24 36) failure
restore
stset n_shows, failure(event)
stci, by(breed_grp) median

* shows per year while at the level
use "$data/all_rides.dta", clear
keep if mer & inrange(pct, 30, 90) & rk != "" & inlist(breed_grp, 1, 3)
bysort rk hk level show: keep if _n == 1
collapse (count) n = pct (min) d0 = date (max) d1 = date (first) breed_grp, by(rk hk level)
gen years = (d1 - d0) / 365.25
keep if n >= 3 & years >= 0.5
gen rate = n / years
tabstat rate, by(breed_grp) stat(median n) format(%4.1f)



* ---- B.5  Time to the MER at each level, by breed group --------------------------
* Share of pairs with the MER within 36 months (Kaplan-Meier), by level.
* Expect (warmblood / pony etc. / cross / TB-QH):
*   Second .79 / .70 / .64 / .46   (pairs 2,923 / 793 / 709 / 672)
*   Third  .78 / .76 / .49 / .40   (3,621 / 851 / 512 / 378)
*   Fourth .82 / .70 / .64 / .37   (1,869 / 410 / 226 / 144)
* Median months, warmblood: 7.8 / 9.9 / 9.5; median rides TB/QH: 13 / 15 / not reached

use "$data/km_pairs.dta", clear
keep if !missing(breed_grp)
gen months = (cond(event, d_event, d_last) - d0) / 30.44
replace months = 0.001 if months == 0    // same-day MER: keep it (Stata drops time 0)
foreach L in Second Third Fourth {
    display as text _n "--- `L' Level"
    preserve
        quietly keep if level == "`L'"
        stset months, failure(event)
        sts list, by(breed_grp) at(36) failure
        stci, by(breed_grp) median
        stset time, failure(event)
        stci, by(breed_grp) median
    restore
}



* ---- B.6  The road to Grand Prix: typical months at each level, by breed --------
* MER tests: Second-Fourth Tests 2/3; PSG, Inter I, Inter II (no youth, para,
* freestyle or Inter A/B); Grand Prix incl. Special. Per horse-rider pair and level,
* months from the first MER test there to the MER (Kaplan-Meier median). Where
* fewer than half got there, or fewer than 30 pairs, use the constant-hazard
* estimate ln(2) x months at risk / MERs earned (drawn dotted in the chart).
* Lines stop at a level where fewer than 5 pairs earned the MER.
* Expect (months; * = estimate):
*   warmblood  7.8 / 9.9 / 9.5 / 9.4 / 6.0 / 11.0 / 12.2    -> GP ~5.5 years
*   pony etc. 11.3 / 12.9 / 13.4 / 14.5 / 11.0 / 11.9 / 20.3 -> GP ~7.9 years
*   cross     33.4 / 38.4 / 16.0 / 36.2 / 15.4 / 15.1* / 45.1* -> GP ~16.6 years
*   TB/QH     38.8* / 48.1* / 44.3* / 50.1* -> PSG ~15 years; beyond: < 5 MERs

use "$data/all_rides.dta", clear
keep if inrange(pct, 30, 90) & rk != ""
gen cx = lower(class_name)
gen L = ""
replace L = proper(ustrregexs(1)) if ustrregexm(cx, "(second|third|fourth) level,? test ([23])\b")
gen byte youth = ustrregexm(cx, "freestyle|musical|kur|junior|young rider|children|pony|para|u25|16-25|developing|prelim|intro|8 yr|7 yr|6 yr|5 yr|4 yr|brentina|intermediate (a|b)\b|intermediate i[ -]?[ab]\b")
replace L = "PSG" if L == "" & !youth & ustrregexm(cx, "prix st|\bpsg\b") & !strpos(cx, "special")
replace L = "I2"  if L == "" & !youth & ustrregexm(cx, "intermediate (ii|2)\b") & !strpos(cx, "special")
replace L = "I1"  if L == "" & !youth & ustrregexm(cx, "intermediate (i|1)\b") & !strpos(cx, "special")
replace L = "GP"  if L == "" & !youth & ustrregexm(cx, "grand prix")
* (the Python version gives PSG priority over Inter II, Inter I and GP, as here)
keep if L != ""
duplicates drop date rk hk L class_name pct, force
egen long pair = group(rk hk L)
sort pair date class_name pct, stable     // same tie-break as Python
by pair: gen k = _n
gen byte pass   = pct >= 63
gen byte panel  = pass & nj >= 2
gen byte nojdg  = pass & nj == 0
gen byte single = pass & nj == 1
bysort pair judge1 single (k): gen byte newjudge = single & _n == 1
sort pair k
by pair: gen panel_cum = sum(panel)
by pair: gen ok_cum = sum(panel + newjudge + nojdg)
gen byte hit = (panel_cum >= 1 & ok_cum >= 2) | ok_cum >= 3
by pair: egen double d_event = min(cond(hit, date, .))
by pair: gen double d0 = date[1]
by pair: gen double d_last = date[_N]
by pair: keep if _n == 1
gen byte event = !missing(d_event)
gen months = (cond(event, d_event, d_last) - d0) / 30.44
replace months = 0.001 if months == 0    // same-day MER: keep it (Stata drops time 0)
keep if !missing(breed_grp)
tempfile p2gp
preserve
    clear
    quietly save `p2gp', emptyok
restore
foreach L in Second Third Fourth PSG I1 I2 GP {
    display as text _n "--- `L'"
    preserve
        quietly keep if L == "`L'"
        stset months, failure(event)
        stci, by(breed_grp) median
        sts generate S = s, by(breed_grp)
        * stop where the risk set gets tiny (fewer than 10 pairs still showing),
        * as in the Python version: a median past that point is not trusted
        bysort breed_grp (months): gen atrisk = _N - _n + 1
        bysort breed_grp months: replace atrisk = atrisk[1]
        by breed_grp: egen double tstop = min(cond(atrisk < 10, months, .))
        gen double mt = months if S <= 0.5 & _d & (months <= tstop | missing(tstop))
        * constant-hazard estimate (months at risk floored at half a month)
        gen double mr = max(months, 0.5)
        collapse (min) med = mt (sum) mr event (count) pairs = event, by(breed_grp)
        gen est = ln(2) * mr / event
        gen str6 L = "`L'"
        list breed_grp pairs event med est, noobs
        append using `p2gp'
        quietly save `p2gp', replace
    restore
}
use `p2gp', clear
quietly save "$data/path_to_gp.dta", replace     // used in B.8


* ---- B.7  Chart: rides to the MER (chart_survival.png) --------------------------
* Kaplan-Meier share of pairs with the MER by ride, as in B.2.
* Expect: half by ride 5 (warmblood) and 14 (TB/QH); 9 extra rides = about 4 more
*   show weekends (2 MER tests a show, 1.19 shows per weekend trip)

use "$data/km_pairs.dta", clear
keep if inlist(breed_grp, 1, 2, 3)
stset time, failure(event)
sts generate S = s, by(breed_grp)
gen F = 1 - S
keep if time <= 15
collapse (max) F, by(breed_grp time)
tempfile kmc
quietly save `kmc'
clear
quietly set obs 16
gen time = _n - 1
quietly expand 3
bysort time: gen breed_grp = _n
merge 1:1 breed_grp time using `kmc', keep(master match) nogen
sort breed_grp time
replace F = 0 if time == 0
by breed_grp: replace F = F[_n - 1] if missing(F)
forvalues g = 1/3 {
    quietly summarize time if breed_grp == `g' & F >= 0.5
    local m`g' = r(min)
    quietly summarize F if breed_grp == `g' & time == 15
    local f`g' = r(mean)
}
* weekends: 2 MER tests a show (assumed, as in C.1), shows per weekend trip from the data
showtrips
local extra = `m3' - `m1'
local xwk   = round(`extra' / (2 * SHOWS_PER_TRIP))
display as result "medians: WB `m1', pony etc `m2', TB/QH `m3';  extra rides `extra' = about `xwk' show weekends"

twoway (line F time if breed_grp == 2, connect(J) lcolor("$GOLD") lwidth(thick))           ///
       (line F time if breed_grp == 1, connect(J) lcolor("$GREEN") lwidth(vthick))         ///
       (line F time if breed_grp == 3, connect(J) lcolor("$TERRA") lwidth(vthick))         ///
       (scatteri 0.5 `m1', msymbol(O) mcolor("$GREEN") mlcolor("$BG") msize(medlarge))     ///
       (scatteri 0.5 `m3', msymbol(O) mcolor("$TERRA") mlcolor("$BG") msize(medlarge))     ///
       (pcarrowi 0.7 `=`m1'-1.9' 0.53 `=`m1'-0.12', lcolor("$GREEN") mcolor("$GREEN")    ///
            lwidth(thin) barbsize(1.2))                                                  ///
       (pcarrowi 0.24 `=`m3'-0.5' 0.47 `=`m3'+0.02', lcolor("$TERRA") mcolor("$TERRA")    ///
            lwidth(thin) barbsize(1.2)),                                                 ///
    yline(0.5, lpattern(dash) lcolor("$GREY") lwidth(thin))                              ///
    text(0.52 0.2 "{it:half of pairs}", place(ne) color("$GREY") size(small))            ///
    text(0.7 `=`m1'-2' "{it:ride `m1'}", place(w) color("$GREEN") size(medsmall))        ///
    text(0.22 `=`m3'-0.5' "{it:ride `m3'}", place(s) color("$TERRA") size(medsmall))     ///
    text(`f1' 15.2 "{bf:Warmbloods}", place(e) color("$GREEN") size(medsmall))           ///
    text(`=`f2'+0.05' 15.2 "{bf:Ponies, Iberians,}" "{bf:Friesians}", place(e)           ///
         color("$GOLD") size(medsmall) justification(left))                             ///
    text(`=`f3'-0.05' 15.2 "{bf:TBs, QHs,}" "{bf:Arabians}", place(e) color("$TERRA")    ///
         size(medsmall) justification(left))                                            ///
    ylabel(0 "0%" 0.25 "25%" 0.5 "50%" 0.75 "75%" 1 "100%", angle(0) grid                ///
           glcolor("$GRID") labcolor("$GREY") noticks)                                   ///
    yscale(range(0 1) lcolor(none)) ytitle("")                                           ///
    xlabel(0 5 10 15 "15 rides", nogrid labcolor("$GREY") noticks)                       ///
    xscale(range(0 17.6) lcolor("$RULE")) xtitle("")                                     ///
    title(`"{fontface "Lora":Warmbloods need `m1' tries. TBs and QHs need `m3'.}"',        ///
          size(vlarge) color("$INK") pos(11) justification(left) span)                  ///
    subtitle("Share of horse-rider pairs that have earned the MER, by MER-test rides at that level", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                 ///
    note("$SRC", size(vsmall) color("$GREY") pos(7) span)                                ///
    caption(`"{fontface "Lora":That's `extra' extra rides. At 2 tests a show, about `xwk' more show weekends. Per level.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                    ///
    $GFRAME xsize(12.8) ysize(7.2)
quietly graph export "$figs/chart_survival.png", replace width(1920)



* ---- B.8  Chart: the road to Grand Prix (chart_path_to_gp.png) ------------------
* Steps = B.6's months per level, added up; dotted where B.6 used the estimate.
* Dashed line = PSG-ready (Fourth Level MER earned).
* Expect: PSG-ready warmblood 2 1/2 years, pony etc. 3, TB/QH 11;
*   GP: warmblood ~5 1/2, pony etc. ~8; TB/QH through PSG ~15;
*   when the warmblood pair reaches GP the TB/QH pair is on Third Level (log only)
*   Chart draws warmbloods, ponies etc. and TB/QH; crosses are in the log only.

use "$data/path_to_gp.dta", clear
gen lv = 0*(L == "Second") + 1*(L == "Third") + 2*(L == "Fourth") + 3*(L == "PSG") ///
       + 4*(L == "I1") + 5*(L == "I2") + 6*(L == "GP")
sort breed_grp lv
by breed_grp: gen stop = sum(event < 5)            // fewer than 5 MERs: stop the line
keep if stop == 0
gen byte solid = !missing(med) & pairs >= 30
gen double d = cond(solid, med, est) / 12
by breed_grp: gen double x1 = sum(d)
gen double x0 = x1 - d
gen y  = lv + cond(breed_grp == 1, 0.08, cond(breed_grp == 2, 0, cond(breed_grp == 4, -0.05, -0.1)))
by breed_grp: gen yp = cond(_n == 1, y, y[_n - 1])
list breed_grp L solid d x1, noobs sepby(breed_grp)

capture program drop halfyr
program define halfyr, rclass
    args v
    local h = round(`v' * 2)                  // nearest half year
    local s = string(floor(`h' / 2)) + cond(mod(`h', 2), "½", "")
    return local s "`s'"
end
forvalues g = 1/4 {
    quietly summarize x1 if breed_grp == `g'
    local e`g' = r(max)
    quietly summarize y if breed_grp == `g' & x1 >= `e`g'' - 1e-6
    local ey`g' = r(mean)
    halfyr `e`g''
    local h`g' "`r(s)'"
}
* PSG-ready = Fourth Level MER earned (end of the Fourth step)
forvalues g = 1/4 {
    quietly summarize x1 if breed_grp == `g' & lv == 2
    local p`g' = r(mean)
    halfyr `p`g''
    local ph`g' "`r(s)'"
}
quietly summarize lv if breed_grp == 3 & x0 <= `e1' & x1 > `e1'
local lvtb = r(mean)
local lvname : word `=`lvtb' + 1' of Second Third Fourth PSG "Inter I" "Inter II" "Grand Prix"
display as result "when the warmblood pair reaches GP, the TB/QH pair is on `lvname'"
quietly summarize x0 if breed_grp == 3 & lv == 2
local a = r(mean)
quietly summarize x1 if breed_grp == 3 & lv == 2
local bb = r(mean)

local c1 "$GREEN"
local c2 "$GOLD"
local c3 "$TERRA"
local c4 "$CROSS"
local w1 "vthick"
local w2 "thick"
local w3 "vthick"
local w4 "medthick"
local plots
foreach g in 2 1 3 {                       // crosses (4) are in the log, not drawn
    foreach s in 1 0 {
        quietly count if breed_grp == `g' & solid == `s'
        if r(N) == 0 continue
        local lp = cond(`s', "solid", "shortdash")
        local plots `"`plots' (pcspike y x0 y x1 if breed_grp == `g' & solid == `s', lcolor("`c`g''") lwidth(`w`g'') lpattern(`lp'))"'
        local plots `"`plots' (pcspike yp x0 y x0 if breed_grp == `g' & solid == `s', lcolor("`c`g''") lwidth(`w`g'') lpattern(`lp'))"'
    }
}

twoway `plots'                                                                            ///
       (pci 2.5 0 2.5 17, lcolor("$GREY") lpattern(dash) lwidth(thin))                    ///
       (scatteri 2.5 `p1', msymbol(O) mcolor("$GREEN") mlcolor("$BG") msize(medium))      ///
       (scatteri 2.5 `p2', msymbol(O) mcolor("$GOLD") mlcolor("$BG") msize(medium))       ///
       (scatteri 2.5 `p3', msymbol(O) mcolor("$TERRA") mlcolor("$BG") msize(medium)),     ///
    text(2.42 16.95 "{it:can show PSG}", place(sw) color("$GREY") size(small))            ///
    text(2.62 `=`p1'-0.25' "{bf:`ph1' yrs}", place(nw) color("$GREEN") size(small))      ///
    text(2.38 `=`p3'+0.25' "{bf:`ph3' yrs}", place(se) color("$TERRA") size(small))      ///
    text(2.38 `=`p2'+0.25' "{bf:`ph2' yrs}", place(se) color("$GOLD") size(small))       ///
    text(`=`ey1'+0.3' `=`e1'+0.3' "{bf:Warmbloods: about `h1' years}", place(e)        ///
         color("$GREEN") size(medsmall))                                                 ///
    text(`=`ey2'-0.25' `=`e2'+0.3' "{bf:Ponies, Iberians, Friesians: about `h2'}", place(e) ///
         color("$GOLD") size(medsmall))                                                  ///
    text(3.66 7 "{bf:TBs, QHs, Arabians: about `h3' years just to finish PSG}", place(e) ///
         color("$TERRA") size(small))                                                 ///
    text(3.3 7 "{it:too few went further to say}", place(e) color("$GREY") size(small)) ///
    text(0.35 8.2 "{it:dotted = our best guess, because most pairs never got there}", place(e) ///
         color("$GREY") size(small))                                                     ///
    ylabel(0 "Second" 1 "Third" 2 "Fourth" 3 "PSG" 4 "Inter I" 5 "Inter II" 6 "Grand Prix", ///
           angle(0) grid glcolor("$GRID") labcolor("$INK") labsize(medsmall) noticks)   ///
    yscale(range(-0.55 7.2) lcolor(none)) ytitle("")                                     ///
    xlabel(0 5 10 15 "15 years", nogrid labcolor("$GREY") noticks)                       ///
    xscale(range(0 17) lcolor("$RULE")) xtitle("")                                     ///
    title(`"{fontface "Lora":How long is the road to Grand Prix?}"', size(vlarge)        ///
          color("$INK") pos(11) justification(left) span)                              ///
    subtitle("Typical years to earn the MER at each level, starting at Second Level",    ///
          size(medium) color("$GREY") pos(11) justification(left) span)                 ///
    note("$SRC Each step is a typical (median) horse-rider pair; adding them up is a rough guide.", ///
          size(vsmall) color("$GREY") pos(7) span)                                     ///
    caption(`"{fontface "Lora":Ready to show PSG in about `ph1' years on a warmblood. On a TB/QH, about `ph3'.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                    ///
    $GFRAME xsize(12.8) ysize(7.2)
quietly graph export "$figs/chart_path_to_gp.png", replace width(1920)

* ---- B.9  Chart: how long does it take to earn the MER? (chart_time.png) -------
* Kaplan-Meier share of pairs with the MER by months since their first MER test
* at the level, as in B.4. Left: all riders. Right: riders who averaged 64%+ at
* the level below.
* Expect: all riders: warmblood half by 9 months, TB/QH only 43% by 3 years;
*   64%+: warmblood half by 3 1/2 months, TB/QH half by 2 years

local H = uchar(189)
foreach p in all 64 {
    use "$data/km_pairs.dta", clear
    quietly keep if inlist(breed_grp, 1, 3)
    gen months = (cond(event, d_event, d_last) - d0) / 30.44
replace months = 0.001 if months == 0    // same-day MER: keep it (Stata drops time 0)
    gen pb = irecode(prior_avg, 60, 62, 64, 100) if !missing(prior_avg)
    if "`p'" == "64" quietly keep if pb == 3
    quietly stset months, failure(event)
    sts generate S = s, by(breed_grp)
    gen F = 1 - S
    quietly keep if months <= 36 & _d
    keep breed_grp months F
    foreach g in 1 3 {
        quietly summarize months if breed_grp == `g' & F >= 0.5 & !missing(F)
        local m`g' = r(min)
        quietly summarize F if breed_grp == `g'
        local f`g' = r(max)
        * label: nearest half month under a year, else years
        if `m`g'' < . {
            if `m`g'' < 12 {
                local h = round(`m`g'' * 2) / 2
                local t`g' = "half by " + string(floor(`h')) + cond(`h' > floor(`h'), "`H'", "") + " months"
            }
            else local t`g' = "half by " + string(round(`m`g'' / 12)) + " years"
        }
        else local t`g' = "only " + string(round(`f`g'' * 100)) + "% by 3 years"
    }
    * steps start at 0 and run to 36 months
    local n = _N
    quietly set obs `=`n' + 4'
    quietly replace breed_grp = cond(_n <= `n' + 2, 1, 3) in `=`n' + 1'/l
    quietly replace months = cond(mod(_n - `n', 2), 0, 36) in `=`n' + 1'/l
    quietly replace F = cond(months == 0, 0, cond(breed_grp == 1, `f1', `f3')) in `=`n' + 1'/l
    sort breed_grp months F
    local med
    local lab
    if `m1' < . {
        local med `"`med' (pci 0 `m1' 0.5 `m1', lcolor("$GREEN") lpattern(dot) lwidth(thin))"'
        local lab `"`lab' text(0.44 `=`m1' + 0.8' "{bf:`t1'}", place(e) color("$GREEN") size(medsmall))"'
    }
    if `m3' < . {
        local med `"`med' (pci 0 `m3' 0.5 `m3', lcolor("$TERRA") lpattern(dot) lwidth(thin))"'
        local lab `"`lab' text(0.56 `=`m3' - 0.8' "{bf:`t3'}", place(w) color("$TERRA") size(medsmall))"'
    }
    else local lab `"`lab' text(`=`f3' - 0.2' 35.5 "{bf:`t3'}", place(w) color("$TERRA") size(medsmall))"'
    if "`p'" == "all" {
        local lab `"`lab' text(0.78 17 "{it:{bf:warmbloods}}", place(e) color("$GREEN") size(medsmall))"'
        local lab `"`lab' text(0.12 13 "{it:{bf:TBs, QHs, Arabians}}", place(e) color("$TERRA") size(medsmall))"'
        local ttl "All riders"
    }
    else local ttl "Riders who scored 64%+ at the level below"
    twoway (line F months if breed_grp == 1, connect(J) lcolor("$GREEN") lwidth(thick))      ///
           (line F months if breed_grp == 3, connect(J) lcolor("$TERRA") lwidth(thick))      ///
           `med',                                                                          ///
        yline(0.5, lpattern(dash) lcolor("$GREY") lwidth(thin)) `lab'                      ///
        ylabel(0 "0%" 0.2 "20%" 0.4 "40%" 0.6 "60%" 0.8 "80%" 1 "100%", angle(0) grid       ///
               glcolor("$GRID") labcolor("$GREY") noticks) yscale(range(0 1) lcolor(none)) ytitle("") ///
        xlabel(0 6 12 18 24 30 36 "36 mo", nogrid labcolor("$GREY") noticks)              ///
        xscale(range(0 36) lcolor("$RULE")) xtitle("")                                     ///
        title("{bf:`ttl'}", size(medium) color("$INK") pos(11) justification(left))      ///
        $GFRAME name(t`p', replace) nodraw
}
graph combine tall t64, cols(2)                                                           ///
    title(`"{fontface "Lora":How long does it take to earn the MER?}"', size(vlarge)     ///
          color("$INK") pos(11) justification(left) span)                                ///
    subtitle("Share of horse-rider pairs with the MER, by months since their first MER test at that level", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                   ///
    note("$SRC", size(vsmall) color("$GREY") pos(7) span)                                  ///
    caption(`"{fontface "Lora":Months on a warmblood. Years on a TB or QH. And that's per level.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                      ///
    graphregion(color("$BG") margin(l=2 r=4 t=3 b=2)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/chart_time.png", replace width(1920)


* ---- B.10  Robustness: Cox proportional hazards instead of Kaplan-Meier --------
* Same horse-rider pairs as B.2. Hazard ratio (HR) = how fast a pair earns the
* MER per ride relative to warmbloods (1 = same, 0.5 = half as fast). The post
* uses Kaplan-Meier, which does not assume proportional hazards; the TB/QH
* hazard ratio rises with ride number (see the windows below), so Cox is a check.
* Expect HR for TB/QH/Arabian (pony etc. / cross in brackets):
*   1 breed only                                 0.26   (0.68 / 0.44)
*   2 stratified by level                        0.26   (0.68 / 0.45)
*   3 + rider's avg at level below, by level x start year
*                                                0.32   (0.83 / 0.59); HR 1.28 per point
*   4 same rider (stratified by rider)           0.27   (0.74 / 0.59)
*   5 same rider x level                         0.25   (0.74 / 0.58)
*   windows (model 1): rides 1-5 0.22, 6-10 0.38, 11-20 0.64
*   pairs 13,108 (MERs 2,779); model 3: 9,488; models 4-5: 3,912
* Intervals here are clustered by rider, so a bit wider than model-based ones.
* Only 14 TB/QH pairs were still at risk at ride 14 (see B.2's sts list).

use "$data/km_pairs.dta", clear
keep if inrange(breed_grp, 1, 4)
egen long rider_n = group(rk)
egen lvl = group(level)
gen y0 = year(d0)
egen ly = group(level y0)
gen prior_c = prior_avg - 63
stset time, failure(event)
stcox ib1.breed_grp, efron vce(cluster rider_n) nolog
estat phtest, detail
stcox ib1.breed_grp, strata(lvl) efron vce(cluster rider_n) nolog
stcox ib1.breed_grp prior_c, strata(ly) efron vce(cluster rider_n) nolog
preserve
    bysort rk breed_grp: gen byte _first = _n == 1
    bysort rk: egen n_grp = total(_first)
    keep if n_grp > 1
    egen long rl = group(rk level)
    stcox ib1.breed_grp, strata(rider_n) efron vce(cluster rider_n) nolog
    stcox ib1.breed_grp, strata(rl) efron vce(cluster rider_n) nolog
restore
* does the TB/QH gap change with ride number? (pairs still trying at the window start)
foreach w in "1 5" "6 10" "11 20" {
    tokenize `w'
    display as text _n "--- rides `1'-`2'"
    quietly stset time, failure(event) enter(time `=`1' - 1') exit(time `2')
    stcox ib1.breed_grp, efron nolog
}
* TB/QH risk set by ride
stset time, failure(event)
sts list if breed_grp == 3, at(8 10 12 14 16)



/******************************************************************************
  C  SHOW ME THE MONEY!
******************************************************************************/

* Recent data only: 2025-26 fees and 2025-26 shows.


* ---- C.1  MER tests per show, shows per weekend ------------------------------------
* Per rider-horse-show with at least one MER test, 2025-26. The cost model ASSUMES
* 2 MER tests per show (riders actually averaged 1.44); shows per weekend trip
* come from the data (program showtrips, top of file).
* Expect: 1.44 MER tests per show (observed); 2 classes per show (median);
*   1.19 shows per weekend trip; 1.66 MER tests per trip (observed)

use "$data/all_rides.dta", clear
keep if inrange(pct, 30, 90) & rk != "" & hk != "" & year >= 2025
gen byte mer_ride = mer
collapse (sum) mer_rides = mer_ride (count) classes = pct, by(show rk hk)
keep if mer_rides > 0
quietly summarize mer_rides
scalar MER_PER_SHOW = round(r(mean), 0.01)
quietly summarize classes, detail
scalar CLASSES_PER_SHOW = r(p50)
display as result "MER tests per show: " MER_PER_SHOW "   classes per show (median): " CLASSES_PER_SHOW
scalar TPS = 2                          // ASSUMPTION: MER tests per show (per day)
showtrips


* ---- C.2  Fees per show -----------------------------------------------------------------
* Class fee = median over class-fee lines. Other fees = highest matching amount
* per show, then the median across shows.
* Expect: class \$55, stall \$180, office \$45, drug \$23, shavings \$12/bag,
*         grounds/facility \$40

use "$data/fees.dta", clear
* class fee
keep if ustrregexm(line, "(?i)(second|third|fourth) level,? test") & ustrlen(line) < 90 ///
      & inrange(a, 20, 150)
quietly summarize a, detail
scalar CLASS = r(p50)
display as result "class fee median: " CLASS

* per-show fees: program fee_median name "regex" lo hi
cap program drop fee_median
program define fee_median
    args name pat lo hi
    preserve
    keep if ustrregexm(line, "(?i)`pat'") & inrange(a, `lo', `hi')
    collapse (max) a, by(fshow)
    quietly summarize a, detail
    scalar `name' = r(p50)
    di as res %-10s "`name'" "  shows: " r(N) "  median: " r(p50)
    restore
end
use "$data/fees.dta", clear
fee_median STALL   "stall"                                  100 800
fee_median OFFICE  "office fee"                              10 150
fee_median DRUG    "drug|medication"                         10  40
fee_median SHAV    "shavings"                                 8  30
fee_median GROUNDS "grounds fee|facility fee|haul.?in"       10 150


* ---- C.3  Cost of one show ------------------------------------------------------------
* ASSUMPTIONS (not in the data): 3 bags of shavings; \$500 per weekend trip for
* hauling, coaching and a hotel; 2 MER tests per show (C.1); 3 MERs from Second
* Level to PSG (Second, Third, Fourth). Fees are paid per show, even when two
* shows share a weekend; travel is paid per weekend (SHOWS_PER_TRIP shows).
* Expect: \$434 in fees per show; \$427 per MER ride (\$217 fees + \$210 travel)

scalar BAGS   = 3
scalar TRAVEL = 500
scalar LEVELS = 3
scalar FEES   = STALL + OFFICE + DRUG + GROUNDS + SHAV*BAGS + CLASS*CLASSES_PER_SHOW
scalar PER_RIDE = FEES / TPS + TRAVEL / (TPS * SHOWS_PER_TRIP)    // one MER ride, one level
display as result "fees per show: " %5.0f FEES "   per MER ride: " %5.0f PER_RIDE ///
    " (fees " %4.0f FEES / TPS ", travel " %4.0f TRAVEL / (TPS * SHOWS_PER_TRIP) ")"


* ---- C.4  Extra cost to PSG, TB/QH vs. warmblood --------------------------------------
* Extra rides per level = TB/QH median rides - warmblood median rides; shows =
* rides / 2; weekends = shows / SHOWS_PER_TRIP; cost = extra rides x C.3 x 3 levels.
* A median not reached by ride 15 counts as 16 (a lower bound).
* Expect:          wb  tb   extra shows/level  weekends/level  fees     all in
*   All riders      5  14   4.5                3.8             \$5.9k   \$11.5k
*   Scored 64%+     4   9   2.5                2.1             \$3.3k    \$6.4k
*   Scored 62-64%   7  16+  4.5+               3.8+            \$5.9k+  \$11.5k+
*   Scored 60-62%  10  16+  (only 17% of TB/QH pairs by ride 15)

use "$data/km_pairs.dta", clear
keep if inlist(breed_grp, 1, 3)
gen pb = irecode(prior_avg, 60, 62, 64, 100) if !missing(prior_avg)
expand 2, generate(dup)
replace pb = 9 if dup                       // 9 = all riders
drop if missing(pb) | pb == 0
stset time, failure(event)
sts generate S = s, by(pb breed_grp)
gen med = time if S <= 0.5 & time <= 15 & _d
gen S15 = S if time <= 15
collapse (min) med S15, by(pb breed_grp)
reshape wide med S15, i(pb) j(breed_grp)
gen byte censored = missing(med3)
gen tb = cond(censored, 16, med3)
gen wb = cond(missing(med1), 16, med1)
gen share15 = 1 - S153
gen shows  = (tb - wb) / TPS
gen wkends = shows / SHOWS_PER_TRIP
gen fees   = shows * FEES * LEVELS
gen travel = wkends * TRAVEL * LEVELS
gen allin  = fees + travel
format shows wkends %4.1f
format fees travel allin %8.0fc
format share15 %4.2f
list pb wb tb censored share15 shows wkends fees allin, noobs sep(0)


* ---- C.5  Numbers for the money chart (D.4) ---------------------------------------
* The post's money chart is by breed (D.4); it also quotes the TB/QH extra cost
* for riders at 64%+ and 62-64% at the level below, kept here.
* Expect: 64%+ \$6.4k extra (median rides 4 vs. 9); 62-64% at least \$11.5k

quietly summarize allin if pb == 3
scalar ALLIN_64 = r(mean)
quietly summarize wb if pb == 3
scalar WB64 = r(mean)                   // median rides, warmblood, 64%+ (for D.4)
quietly summarize tb if pb == 3
scalar TB64 = r(mean)                   // median rides, TB/QH, 64%+
quietly summarize allin if pb == 2
scalar ALLIN_62 = r(mean)
display as result "TB/QH extra cost to PSG: 64%+ " %7.0fc ALLIN_64 "   62-64% at least " %7.0fc ALLIN_62



/******************************************************************************
  D  ARE ALL NON-WARMBLOODS THE SAME?
******************************************************************************/

* The same steps as A and B, with nine detailed breeds instead of four groups.
* Detailed breed comes from the breed name (helper finebreed in Part 1).


* ---- D.1  How often each breed reaches 63% ---------------------------------------
* Expect (rides / share 63%+): warmblood 27,774 / .55, Friesian 859 / .48,
*   Iberian 4,059 / .42, pony/cob 2,005 / .48, cross/other 4,862 / .37,
*   Morgan 646 / .31, Arabian 729 / .26, QH/Paint/App 882 / .23, TB 1,576 / .25
use "$data/mer_rides.dta", clear
keep if rk != ""
finenum
tabstat pass pct if !missing(fine_n), by(fine_n) stat(n mean p50) format(%9.3f) nototal



* ---- D.2  Same-rider gap by detailed breed ----------------------------------------
* Riders with 2+ detailed breeds; rider FE + level-by-year FE; clustered by rider.
* Expect (vs. warmblood): Friesian -0.62 [-1.28, 0.05], Iberian -1.04,
*   pony/cob -0.99, cross -0.81, Morgan -1.87, Arabian -1.45,
*   QH/Paint/App -2.68 [-3.59, -1.76], TB -1.76 [-2.49, -1.04]
* QH vs. TB: the intervals overlap; the test below should not reject.
keep if !missing(fine_n)
bysort rk fine_n: gen byte _t = _n == 1
bysort rk: egen n_fine = total(_t)
keep if n_fine > 1
egen rider_n = group(rk)
egen ly = group(level year)
cap which reghdfe
if _rc == 0 {
    reghdfe pct ib1.fine_n, absorb(rider_n ly) vce(cluster rider_n)
}
else {
    areg pct ib1.fine_n i.ly, absorb(rider_n) vce(cluster rider_n)
}
test 8.fine_n = 9.fine_n      // QH vs TB: not significantly different

* All riders by detailed breed (no rider FE).
* Expect: Friesian -0.79, Iberian -1.45, pony/cob -0.95, cross -2.00, Morgan -2.36,
*   Arabian -3.44, QH/Paint/App -3.24, TB -3.18
use "$data/mer_rides.dta", clear
keep if rk != ""
finenum
keep if !missing(fine_n)
egen rider_n = group(rk)
egen ly = group(level year)
reghdfe pct ib1.fine_n, absorb(ly) vce(cluster rider_n)


* ---- D.3  Rides to the MER and extra cost to PSG by detailed breed --------------
* Expect medians: warmblood 5, Friesian 9, Iberian 7, pony/cob 5, cross 10,
*   Morgan 14, Arabian 15+, QH/Paint/App 15+, TB 13
* Expect extra cost to PSG vs. warmblood (C.3 costs): Iberian \$2.6k, pony \$0,
*   Friesian \$5.1k, cross \$6.4k, TB \$10.2k, Morgan \$11.5k,
*   not reached: at least \$14.1k
use "$data/km_pairs.dta", clear
finenum
keep if !missing(fine_n)
stset time, failure(event)
sts list, by(fine_n) at(6 15) failure
stci, by(fine_n) median
* extra cost = (breed median - warmblood median) x cost per MER ride (C.3) x 3
* levels; a median not reached by ride 15 counts as 16 (a lower bound)
foreach m in 5 7 9 13 14 16 {
    display as result "median `m' rides: extra cost to PSG " %8.0fc (`m' - 5) * PER_RIDE * LEVELS
}


* ---- D.4  Chart: can you just buy your way out of it? (chart_money.png) --------
* Show costs to earn the MERs from Second Level to PSG, by detailed breed:
* median rides (D.3) x 3 levels, at 2 MER tests a show. Fees are per show and
* travel per weekend trip (C.3); the two are stacked. A median not reached by ride
* 15 counts as 16 (a lower bound, drawn as a dashed open box). Top row: warmbloods,
* the baseline; left column: difference vs. warmblood. Next to each bar: the total
* and the number of shows (median rides / 2 x 3 levels).
* Expect (shows, total, vs. warmblood): warmblood 8, \$6k; ponies 8, \$6k, \$0;
*   Iberians 11, \$9k, +\$3k; Friesians 14, \$12k, +\$5k; crosses 15, \$13k, +\$6k;
*   TBs 20, \$17k, +\$10k; Morgans 21, \$18k, +\$12k;
*   Arabians and QHs 24+, at least \$21k, +\$14k+.
*   Takeaway: a TB costs about \$10k more in shows than a warmblood.

local D = char(36)
use "$data/km_pairs.dta", clear
finenum
keep if !missing(fine_n)
stset time, failure(event)
sts generate S = s, by(fine_n)
gen mt = time if S <= 0.5 & _d & time <= 15
collapse (min) med = mt, by(fine_n)
gen byte lower = missing(med)
gen m      = cond(lower, 16, med)
gen fees   = m / TPS * FEES * LEVELS
gen travel = m / (TPS * SHOWS_PER_TRIP) * TRAVEL * LEVELS
gen shows  = fees + travel
gen nshows = floor(m / TPS * LEVELS + 0.5)
gen ext    = shows + cond(lower, 2000, 0)
gen zero   = 0
gen str20 name = ""
replace name = "Warmbloods"        if fine_n == 1
replace name = "Friesians*"        if fine_n == 2
replace name = "Iberians"          if fine_n == 3
replace name = "Ponies & cobs"     if fine_n == 4
replace name = "Crosses & other"   if fine_n == 5
replace name = "Morgans"           if fine_n == 6
replace name = "Arabians"          if fine_n == 7
replace name = "QHs, Paints, Apps" if fine_n == 8
replace name = "Thoroughbreds"     if fine_n == 9
quietly summarize shows if fine_n == 1
local wbs = r(mean)
quietly summarize fees if fine_n == 1
local wbf = r(mean)
quietly summarize shows if fine_n == 9
local tbx = string(round((r(mean) - `wbs') / 1000), "%2.0f")
gen d = round((shows - `wbs') / 1000)
gen dlab = cond(d == 0, "`D'0", "+`D'" + string(d, "%2.0f") + "k") + cond(lower, "+", "")
* warmblood on top, then the cheapest breed down to the most expensive
gen double sk = cond(fine_n == 1, -1, shows)
sort sk fine_n
gen y = _N - _n
replace y = _N - 1 + 0.15 if fine_n == 1
gen lab = "{bf:" + cond(lower, "at least ", "") + "`D'" + string(round(shows / 1000), "%2.0f") + "k}  " ///
        + string(nshows) + cond(lower, "+", "") + " shows"
gen xl = ext + 400
gen xd = -900
list name med nshows fees travel shows dlab, noobs sep(0)
quietly summarize y if fine_n == 1
local yw = r(mean)
local yl
forvalues i = 1/`=_N' {
    local yl `yl' `=y[`i']' "`=name[`i']'"
}
local spt = string(SHOWS_PER_TRIP, "%3.1f")

twoway (rbar zero fees y, horizontal barwidth(0.58) fcolor("$TERRA") lwidth(none))         ///
       (rbar fees shows y, horizontal barwidth(0.58) fcolor("$SAND") lwidth(none))         ///
       (rbar shows ext y if lower, horizontal barwidth(0.58) fcolor("$BG") lcolor("$SAND") ///
            lpattern(dash) lwidth(medthin))                                              ///
       (scatter y xl, msymbol(none) mlabel(lab) mlabpos(3) mlabgap(0) mlabcolor("$INK")   ///
            mlabsize(medsmall))                                                          ///
       (scatter y xd if fine_n != 1 & d != 0, msymbol(none) mlabel(dlab) mlabpos(9)      ///
            mlabgap(0) mlabcolor("$TERRA") mlabsize(medsmall))                           ///
       (scatter y xd if fine_n != 1 & d == 0, msymbol(none) mlabel(dlab) mlabpos(9)      ///
            mlabgap(0) mlabcolor("$GREY") mlabsize(medsmall))                            ///
       (pci -0.6 `wbs' `=`yw'+0.35' `wbs', lcolor("$GREEN") lpattern(dash) lwidth(thin)),  ///
    yline(`=`yw'-0.55', lcolor("$RULE") lwidth(thin))                                     ///
    text(`yw' `=`wbf'/2' "{bf:fees}", color(white) size(small))                           ///
    text(`yw' `=`wbf'+(`wbs'-`wbf')/2' "travel*", color("$INK") size(small))              ///
    text(`yw' -900 "{it:{bf:baseline}}", place(w) color("$GREEN") size(medsmall))        ///
    text(`=`yw'+0.7' -900 "vs. warmblood", place(w) color("$GREY") size(small))          ///
    ylabel(`yl', angle(0) noticks nogrid labcolor("$INK") labsize(medsmall))             ///
    yscale(range(-0.6 `=`yw'+0.8') lcolor(none)) ytitle("")                              ///
    xlabel(0 "`D'0k" 10000 "`D'10k" 20000 "`D'20k" 30000 "`D'30k", grid                  ///
           glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(-7000 34000) lcolor(none)) xtitle("") ///
    title(`"{fontface "Lora":Can you just buy your way out of it?}"', size(vlarge)      ///
          color("$INK") pos(11) justification(left) span)                              ///
    subtitle("Show costs to earn the MERs from Second Level to PSG (fees and travel), by breed", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                 ///
    note("Assumes 2 MER tests per show and `spt' shows per weekend. Fees are paid per show; *travel (hauling, coaching, hotel; assumed `D'500) per weekend. Friesians: small group." ///
         "$SRC Show fees are 2025-26 only.", size(vsmall) color("$GREY") pos(7) span)   ///
    caption(`"{fontface "Lora":A TB costs about `D'`tbx'k more in shows than a warmblood. The warmblood itself? Likely `D'30k+ more.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                    ///
    $GFRAME xsize(12.8) ysize(7.6)
quietly graph export "$figs/chart_money.png", replace width(1920)





/******************************************************************************
  APPENDIX  WHAT IF WE FOLLOW THE RIDER, NOT THE HORSE-RIDER PAIR?
******************************************************************************/

* The MER belongs to the rider, so here each rider at a level is followed across
* ALL their horses. A rider's breed = the breed group of every horse they used
* up to the MER (or their last ride); riders who mixed groups, or rode a horse of
* unknown breed, have no group. Data: the expanded files from A.4 (same
* de-duplication), MER tests 2013-2026, national levels only for the prior average.
* Costs: (TB/QH median - warmblood median) x cost per MER ride (C.3) x 3 levels;
* a median not reached by ride 15 counts as 16 (a lower bound).
* Expect (median MER rides WB vs. TB/QH; months WB vs. TB/QH; extra cost to PSG):
*   show results, pairs:   all 5 vs 13; 9.6 vs 36+ months (42% by 36); \$10.2k
*                          64%+ 4 vs 10; 62-64% 6 vs 15+; 60-62% 9 vs 15+
*                          (13, not B.2's 14: this uses A.4's stricter de-duplication)
*   show results, riders:  all 5 vs 12; 13.8 vs 36+ months (42% by 36); \$9.0k
*                          64%+ 4 vs 8 (\$5.1k); 62-64% 6 vs 8 (\$2.6k);
*                          60-62% 8 vs 15+
*   + medalist files, pairs:  all 5 vs 11 (\$7.7k); 64%+ 4 vs 7; 62-64% 6 vs 11
*   + medalist files, riders: all 6 vs 10 (\$5.1k); 11.5 vs 25.6 months;
*                          64%+ 4 vs 7; 62-64% 7 vs 10; 60-62% 10 vs 12
*   16% of riders switched horses at a level before the MER (or their last ride);
*   24% once the medalist files are added.
* Medalist files over-represent riders who succeeded, so those rows are optimistic.

use "$data/expanded_3src.dta", clear
gen src3 = "three"
append using "$data/medalist_rides.dta"
replace src3 = "med" if src3 == ""
keep if xlev != "" & xtest != "" & inrange(pct, 30, 90) & rk != "" & !missing(date)
gen double p3 = round(pct, .001)
egen long pk = group(rk hk xlev xtest p3), missing
gen byte srank = src3 == "med"
sort pk date srank, stable
by pk: gen gapd = date - date[_n - 1]
drop if !missing(gapd) & gapd <= 7
keep if inlist(xlev, "First", "Second", "Third", "Fourth")
gen lvn = (xlev == "First") + 2*(xlev == "Second") + 3*(xlev == "Third") + 4*(xlev == "Fourth")
tempfile ax
quietly save `ax'
collapse (mean) prior_avg = pct, by(rk lvn)
replace lvn = lvn + 1
tempfile axprior
quietly save `axprior'
use `ax', clear
keep if inrange(lvn, 2, 4) & inlist(xtest, "2", "3")
merge m:1 rk lvn using `axprior', keep(master match) nogen
foreach v of varlist j? {
    replace `v' = strtrim(`v')
}
egen nj = rownonmiss(j?), strok
gen judge1 = ""
foreach v of varlist j? {
    replace judge1 = `v' if judge1 == "" & `v' != ""
}
quietly save `ax', replace

capture program drop kmunit
program define kmunit
    args unitvars cond label tag
    preserve
    quietly keep if `cond'
    egen long unit = group(`unitvars')
    sort unit date srank, stable
    by unit: gen k = _n
    gen byte pass   = pct >= 63
    gen byte panel  = pass & nj >= 2
    gen byte nojdg  = pass & nj == 0
    gen byte single = pass & nj == 1
    bysort unit judge1 single (k): gen byte newjudge = single & _n == 1
    sort unit k
    by unit: gen panel_cum = sum(panel)
    by unit: gen ok_cum = sum(panel + newjudge + nojdg)
    gen byte hit = (panel_cum >= 1 & ok_cum >= 2) | ok_cum >= 3
    by unit: egen t_event = min(cond(hit, k, .))
    gen byte used = k <= cond(missing(t_event), ., t_event)
    * breed of the unit: one group across every horse used
    by unit: egen gmin = min(cond(used, breed_grp, .))
    by unit: egen gmax = max(cond(used, breed_grp, .))
    by unit: egen gmiss = max(used & missing(breed_grp))
    gen grp = gmin if gmin == gmax & !gmiss
    by unit: egen double d_event = min(cond(hit, date, .))
    by unit: gen double d0 = date[1]
    by unit: gen double d_last = date[_N]
    by unit: egen nh = total(used & hk != hk[_n - 1] & _n > 1)
    by unit: gen n_rides = _N
    by unit: keep if _n == 1
    gen time   = cond(missing(t_event), n_rides, t_event)
    gen event  = !missing(t_event)
    gen months = (cond(event, d_event, d_last) - d0) / 30.44
replace months = 0.001 if months == 0    // same-day MER: keep it (Stata drops time 0)
    gen pb = irecode(prior_avg, 60, 62, 64, 100) if !missing(prior_avg)
    display as text _n "=== `label'"
    quietly count if nh > 0
    display as result "units that switched horses before the MER: " %4.2f r(N) / _N
    keep if inlist(grp, 1, 3)
    stset time, failure(event)
    stci, by(grp) median
    sts list, by(grp) at(15) failure
    * medians for the appendix chart (16 = not reached by ride 15)
    sts generate S = s, by(grp)
    foreach g in 1 3 {
        quietly summarize time if grp == `g' & S <= 0.5 & _d & time <= 15
        scalar `tag'_`g' = cond(r(N) == 0, 16, r(min))
    }
    stci if inlist(pb, 1, 2, 3), by(pb grp) median
    stset months, failure(event)
    stci, by(grp) median
    sts list, by(grp) at(36) failure
    restore
end

use `ax', clear
kmunit "rk hk xlev" `"src3 == "three""' "show results, horse-rider pairs"     AP
kmunit "rk xlev"    `"src3 == "three""' "show results, riders (any horse)"     AR
kmunit "rk hk xlev" "1"                 "+ medalist files, horse-rider pairs"  MP
kmunit "rk xlev"    "1"                 "+ medalist files, riders (any horse)" MR


* ---- Appendix chart: what if we follow the rider? (chart_appendix.png) ---------
* Median MER rides at a level, warmblood vs. TB/QH/Arabian, for three ways of
* counting; extra show cost to PSG = extra rides x C.3 per MER ride x 3 levels.
* Expect: horse-rider pair 5 vs 13, +\$10k; rider on any horse 5 vs 12,
*   +\$9k; rider + medal riders' records 6 vs 10, +\$5k.
*   Takeaway: "Let riders switch horses and the gap shrinks. It doesn't close."

local D = char(36)
clear
quietly set obs 3
gen y = 3 - _n
gen str40 name = ""
replace name = "Following the horse-rider pair (the post)" in 1
replace name = "Following the rider, any horse" in 2
replace name = "Rider, + medal riders' records" in 3
gen wb = .
gen tb = .
local i 1
foreach t in AP AR MR {                 // MP (pairs + medalist files) is in the log only
    quietly replace wb = `t'_1 in `i'
    quietly replace tb = `t'_3 in `i'
    local ++i
}
gen extra = (tb - wb) * PER_RIDE * LEVELS
gen clab  = "+`D'" + string(round(extra / 1000), "%2.0f") + "k"
gen wl = string(wb)
gen tl = string(tb) + cond(tb >= 16, "+", "")
gen xc = 17.3
list name wb tb extra, noobs sep(0)
local yl
forvalues i = 1/3 {
    local yl `yl' `=y[`i']' "`=name[`i']'"
}
twoway (pcspike y wb y tb, lcolor("$GRID") lwidth(vvthick))                              ///
       (scatter y wb, msymbol(O) msize(large) mcolor("$GREEN") mlabel(wl) mlabpos(12)    ///
            mlabcolor("$GREEN") mlabsize(medsmall))                                      ///
       (scatter y tb, msymbol(O) msize(large) mcolor("$TERRA") mlabel(tl) mlabpos(12)    ///
            mlabcolor("$TERRA") mlabsize(medsmall))                                      ///
       (scatter y xc, msymbol(none) mlabel(clab) mlabpos(3) mlabgap(0) mlabcolor("$TERRA") ///
            mlabsize(large)),                                                            ///
    text(2.55 `=wb[1]' "{it:warmblood}", color("$GREEN") size(small))                    ///
    text(2.55 `=tb[1]' "{it:TB, QH, Arabian}", color("$TERRA") size(small))              ///
    text(2.62 17.3 "extra show cost" "to PSG on a TB/QH", place(e) color("$GREY") size(small) ///
         justification(left))                                                            ///
    text(-0.5 8 "{it:medal riders are the ones who made it,}"                            ///
         "{it:so this row looks rosier than it is}", color("$GREY") size(small))         ///
    ylabel(`yl', angle(0) noticks nogrid labcolor("$INK") labsize(medsmall))             ///
    yscale(range(-0.9 2.9) lcolor(none)) ytitle("")                                      ///
    xlabel(0 5 10 15 "15 rides", grid glcolor("$GRID") labcolor("$GREY") noticks)       ///
    xscale(range(0 22.5) lcolor("$RULE")) xtitle("")                                     ///
    title(`"{fontface "Lora":What if we follow the rider, not the horse?}"', size(vlarge) ///
          color("$INK") pos(11) justification(left) span)                              ///
    subtitle("Rides it took half of riders to earn the MER at a level, Second to Fourth", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                 ///
    note("Extra cost = extra rides x 3 levels, at 2 MER tests a show, `D'`=string(FEES, "%3.0f")' fees per show, `D'500 travel per weekend (`=string(SHOWS_PER_TRIP, "%3.1f")' shows)." ///
         "$SRC", size(vsmall) color("$GREY") pos(7) span)                              ///
    caption(`"{fontface "Lora":Let riders switch horses and the gap shrinks. It doesn't close.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                    ///
    $GFRAME xsize(12.8) ysize(7.2)
quietly graph export "$figs/chart_appendix.png", replace width(1920)

log close
