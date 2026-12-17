/******************************************************************************
  DATA DRIVEN DRESSAGE: WHERE ARE THE SHOW DESERTS?
  (REPLICATION FILE)

  Part of what a show costs is where you live: how many recognized shows you
  can drive to, and how far you have to haul. This file counts, for every
  county in the lower 48, the show weekends within 100 miles and the miles to
  the nearest one; weights counties by horses (USDA farm census); prices one
  MER (entries + driving) by county; and checks whether show deserts are
  growing (2013-2026).

  The post, in order, and where each number comes from:
      1  Are you in a show desert?   1_shows_and_miles.png (S.5; S.1 numbers,
                                     H horse and people weights)
                                     1_drivable_shows.png (S.4) = top map only
      2  What does an MER cost?      2_mer_cost.png (1.10 regional fees, G)
      3  Are show deserts getting    3_over_time.png (D)
         worse over time?
  Also made, not in the current post: 4_one_weekend.png (A, B: can you get the
  MER in one trip?), appendix_travel_cost_map.png (S.3),
  appendix_mer_map_towns.png (C.3), appendix_mer_map_county.png (C.5), the
  breed-show check (F) and the rider-award bounds (S.2, E; dropped from the
  post because awards don't cover all competitors).

  The analysis runs in this order:
      S  Show deserts: show weekends within 100 miles and miles to the nearest
         show, by county (charts 1)
      A  How many judges does a show weekend have at each level?
      B  Can you get the MER in one weekend? (the panel shortcut)
      C  Miles to three different judges (from show towns, then every county)
      G  What does an MER cost where you live? (entries + travel, chart 2)
      H  Weighting counties by horses (USDA 2022) and by people (Census)
      D  Is it getting worse? Show locations 2013-2026 (chart 3)
      E  Rider awards by state (not in the post)
      F  Breed-restricted shows added back (not in the post)

  HOW TO RUN
      Set global root (and outroot, if different) below and run the file.
      The raw downloads are read in PART 1 only (the RAW PULL block, which
      holds the only file names). Plain Stata 16; no packages to install.

  FOLDERS
      In raw:
        shows/                       recognized-show results (three sources)
        where are competitions/      the 2013-2025 competition list and the
                                     2025-2028 competition calendar
        rider awards/                rider awards by state (E)
        costs - prize lists/         prize-list fees (1.10)
        xwalks/                      xwalk_city_latlon.csv, xwalk_complist_city_latlon.csv,
                                     xwalk_county_centroids.csv, xwalk_show_location.csv,
                                     us_states_outline.csv,
                                     usda_census2022_horses_by_county.csv (H),
                                     county_population_census_2010s.csv (H)
      In outroot (NOT the synced root):
        output/showdesert/           this do-file's own folder (made by the file):
          data/       rides.dta, events.dta, counties_show.dta,
                      counties_mercost.dta, counties_weighted.dta,
                      region_fees.dta, comps_over_time.dta (and helpers)
          figures/    the charts (.png)
          logs/       show_desert.log
      After the log closes, outputs are copied to the synced output folder
      (see the end of the file).

  DEFINITIONS
    Season        the 2026 competition year: shows starting Oct 1, 2025
                  through Sep 30, 2026. Cancelled shows dropped.
    Show weekend  calendar competitions in the same town whose dates touch
                  (Show I and Show II on Sat/Sun = one weekend). Breed-
                  restricted shows left out (back in only in F). AK, HI out.
    Drivable      a show weekend within 100 straight-line miles of the county
                  center (about 120 road miles, 2 to 2.5 hours with a trailer).
                  4 show weekends = about a season's worth.
    Show desert   a county with no show weekend within 100 miles.
    MER           63%+ on Test 2 or 3 at the level from 3 different judges,
                  or 2 if one is a panel (a ride with 2+ judges).
    MER cost      a typical pair needs 6 MER rides (14 on a TB/QH), from the
                  warmblood post: 2 MER tests a show, 1.19 shows a weekend.
                  The rider takes the nearest show weekends until they have
                  enough weekends AND 3 judges (or a panel); a weekend with no
                  posted results counts as 1 new judge.
                  Entries = USDF-region median prize-list fee per show.
                  Travel  = $1 a mile round trip (a bit above the 2026 IRS rate
                  of 72.5 cents, for the trailer) + $300 hotel if over 75 miles.
    Judges        keyed by last name (lowercase, letters only), so the same
                  judge lines up across the three sources.
    Miles         straight-line (great circle) from the county center.

  Each section lists the numbers it should reproduce ("Expect:").
******************************************************************************/

clear all
set more off
version 16

* >>> CHANGE THIS LINE to your own folder <<<
global root  "."
global raw   "$root/raw"          // raw files = the raw/ folder inside root (do not set raw anywhere else)
* Outputs go OUTSIDE the root (root = where the raw files sync), so nothing
* written by this file sits in, or prints, the synced folder's path.
* Every do-file gets its own output folder: output/<post>/ with data/, figures/
* and logs/. The folders are created below if they do not exist yet.
global outroot "."         // <-- where outputs and logs go
global post  "showdesert"                      // <-- name of this post's folder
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

* season and distances used everywhere below
global S0    = mdy(10, 1, 2025)
global S1    = mdy(9, 30, 2026)
global NEAR  = 250                 // "within reach" radius, miles
* travel cost of a show weekend (a guess, not data; change to your own):
* haul $1 a mile, round trip, plus 2 hotel nights ($300) if over 75 miles away
global PERMILE = 1
global HOTEL   = 300
global HOTELMI = 75
global NSHOWS  = 4                 // show weekends in a season
* 0 = leave breed-restricted shows out (the post); 1 = keep them (appendix
* check: rerun the whole file with 1 to get the MER line of the appendix table)
global BREED   = 0


*=============================================================================
*  RAW PULL: START
*  Everything from here to "RAW PULL: END" reads the raw downloads and builds
*  the .dta files in data/. It is the only part with folder paths and file
*  names. Once the .dta files exist you can delete this whole block, and the
*  rest of the file still runs.
*=============================================================================

* Downloaded files
local src1_files    `""source1_2025.csv" "source1_2026.csv""'
local src2_file     "source2_2019_2026.csv"
local src3_results  "source3_results_2026.csv"
local cal_file      "competition_calendar_2025_2028.csv"
local latlon_file   "xwalk_city_latlon.csv"
local showloc_file  "xwalk_show_location.csv"
local outline_file  "us_states_outline.csv"
local county_file   "xwalk_county_centroids.csv"
local comp_file     "competition_list_2013_2025.csv"
local comp_latlon   "xwalk_complist_city_latlon.csv"
local awards_file   "rider_awards_1974_2026.csv"
local fees1_file    "source1_fees_2017_2027.csv"
local fees2_file    "source2_fees_2019_2026.csv"
local horses_file   "usda_census2022_horses_by_county.csv"
local pop_file      "county_population_census_2010s.csv"


/******************************************************************************
  PART 1  BUILD THE DATA
******************************************************************************/

* ---- 1.1  Helper programs --------------------------------------------------

* any run of whitespace -> one space, trimmed, Unicode-aware lower case
capture program drop normname
program define normname
    args newvar oldvar
    gen `newvar' = ustrlower(ustrtrim(ustrregexra(`oldvar', "\s+", " ")))
end

* judge key: last word of the name, lower case, letters only ("Jane Smith" -> "smith")
capture program drop judgekey
program define judgekey
    args v
    replace `v' = ustrtrim(`v')
    replace `v' = ustrregexra(`v', "^.*\s", "")
    replace `v' = ustrregexra(ustrlower(`v'), "[^a-z]", "")
end

* location key: the calendar's "Town, ST" with all spaces taken out, lower case
capture program drop lockey
program define lockey
    args newvar oldvar
    gen `newvar' = ustrlower(ustrregexra(`oldvar', "\s", ""))
end

* ---- 1.2  Source 1 results (2025 and 2026 files) ------------------------------
tempfile s1
local first 1
foreach f of local src1_files {
    import delimited using "$raw/shows/`f'", clear varnames(1) ///
        stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
    * the 2026 file and the older files name the competition number differently (same numbering)
    capture confirm variable comp_no
    if !_rc gen compno = real(comp_no)
    else    gen compno = real(competition_id)
    keep show_id show_start class_day class_name rider horse total_pct compno judge?_name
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
gen src   = "source1"
gen sid   = show_id
gen start = date(show_start, "YMD")
gen date  = date(class_day, "YMD")
gen pct   = real(subinstr(strtrim(total_pct), "%", "", .))
gen cn    = class_name
forvalues i = 1/7 {
    rename judge`i'_name j`i'
}
keep src sid start date cn rider horse pct compno j?
quietly save `s1', replace

* ---- 1.3  Source 2 results ---------------------------------------------------
import delimited using "$raw/shows/`src2_file'", clear ///
    varnames(1) case(lower) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
gen src  = "source2"
gen sid  = show_id
gen date = date(class_date, "MDY")
bysort sid: egen start = min(date)
gen pct  = real(total)
gen cn   = class_name
gen compno = .
local k 1
foreach v in judge_b judge_c judge_e judge_h judge_m {
    rename `v' j`k'
    local ++k
}
keep src sid start date cn rider horse pct compno j?
tempfile s2
quietly save `s2'

* ---- 1.4  Source 3 results (2026) --------------------------------------------
* The "test" field names the test actually ridden (it fills in Test of Choice
* classes); fall back to the class name when it is blank.
import delimited using "$raw/shows/`src3_results'", clear varnames(1) stringcols(_all) ///
    encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
gen src   = "source3"
gen sid   = show_id
gen start = date(show_start, "YMD")
gen date2 = date(date, "YMD")
drop date
rename date2 date
gen pct   = real(total)
gen cn    = cond(strtrim(test) != "", test, class_name)
gen compno = real(comp_no)
local k 1
foreach v in judge_e judge_h judge_c judge_m judge_b {
    rename `v' j`k'
    local ++k
}
keep src sid start date cn rider horse pct compno j?

* ---- 1.5  Combine; season; levels and tests; judges ----------------------------
append using `s1' `s2'
format start date %td
keep if inrange(start, $S0, $S1)
gen show = src + "_" + sid + "_" + string(start, "%tdCCYYNNDD")

* Level and test. Class names come in many shapes ("Second Level, Test 3",
* "Second 3", "Third Level - Test 3", "2nd Level Test 2 Open/Q"), so the
* pattern takes a level word, an optional "level", an optional dash/comma,
* an optional "test", then the test number.
gen cnl = ustrlower(cn)
gen level = ustrregexs(1) if ustrregexm(cnl, "\b(training|first|second|third|fourth|1st|2nd|3rd|4th)\s*(level)?\s*[,:\-\u2013]?\s*(test)?\s*([1-4])\b")
gen test  = real(ustrregexs(4)) if ustrregexm(cnl, "\b(training|first|second|third|fourth|1st|2nd|3rd|4th)\s*(level)?\s*[,:\-\u2013]?\s*(test)?\s*([1-4])\b")
replace level = "second" if level == "2nd"
replace level = "third"  if level == "3rd"
replace level = "fourth" if level == "4th"
replace level = "first"  if level == "1st"
replace level = "" if ustrregexm(cnl, "freestyle|musical|pas de|equitation|seat|quadrille|western|eventing|para|grade|in.hand|materiale|dshb")
replace test = . if level == ""
gen byte mer = inlist(level, "second", "third", "fourth") & inlist(test, 2, 3)

foreach v of varlist j? {
    judgekey `v'
}
egen nj = rownonmiss(j?), strok
gen judge1 = ""
foreach v of varlist j? {
    replace judge1 = `v' if judge1 == "" & `v' != ""
}
normname rk rider
normname hk horse
compress
quietly save "$data/rides.dta", replace

* ---- 1.6  Competition calendar -> show weekends (events) -----------------------
import delimited using "$raw/xwalks/`latlon_file'", clear varnames(1) ///
    stringcols(1) encoding(utf-8) bindquote(strict)
lockey lk location
keep lk lat lon
* a few towns are listed twice ("Oxford, PA" and "Oxford , PA"): same
* place once the spaces are taken out, so keep one row per town
duplicates drop lk, force
tempfile latlon
quietly save `latlon'

import delimited using "$raw/where are competitions/`cal_file'", clear varnames(1) ///
    stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
keep if competition_year == "2026"
drop if ustrregexm(ustrlower(competition_name), "cancel")
* breed-restricted shows (Arabian, Morgan, ...) aren't open to every horse:
* left out of the post, kept for the appendix (events_breed.dta)
gen byte breed = ustrregexm(ustrlower(competition_name), "restricted to")
gen sd = date(start_date, "MDY")
gen ed = date(end_date, "MDY")
format sd ed %td
gen compno = real(comp_no)
lockey lk location
gen region = real(region_no)
merge m:1 lk using `latlon', keep(master match) nogen
tempfile calall
quietly save `calall'
* Expect: 44 breed-restricted competitions in 31 towns
count if breed
preserve
    keep if breed
    bysort lk: keep if _n == 1
    count
restore

* one show weekend = same town, dates touching (next start <= latest end + 1 day)
capture program drop mkevents
program define mkevents
    sort lk sd compno
    by lk: gen double cmax = ed if _n == 1
    by lk: replace cmax = max(cmax[_n - 1], ed) if _n > 1
    by lk: gen byte newev = _n == 1 | sd > cmax[_n - 1] + 1
    gen event = sum(newev)
    drop cmax newev
end

* with breed shows (appendix); Expect 538 show weekends
use `calall', clear
mkevents
collapse (firstnm) location state region lat lon (min) sd (max) ed, by(event lk)
count
quietly save "$data/events_breed.dta", replace

* the post (breed shows out unless BREED = 1); Expect 497 show weekends
use `calall', clear
if $BREED == 0 drop if breed
mkevents
quietly save "$data/calendar.dta", replace
collapse (firstnm) location state region lat lon (min) sd (max) ed, by(event lk)
count
quietly save "$data/events.dta", replace

* ---- 1.7  Results shows -> show weekends -----------------------------------------
import delimited using "$raw/xwalks/`showloc_file'", clear varnames(1) ///
    stringcols(_all) encoding(utf-8) bindquote(strict)
drop if strtrim(location) == ""
rename source src
rename show_id sid
lockey lk location
keep src sid lk
tempfile showloc
quietly save `showloc'

use "$data/rides.dta", clear
collapse (min) start d0 = date (max) d1 = date (firstnm) compno, by(show src sid)

* (a) by competition number, if the calendar dates are within 3 days
preserve
    keep if !missing(compno)
    joinby compno using "$data/calendar.dta"
    keep if sd <= d1 + 3 & ed >= d0 - 3
    bysort show (sd): keep if _n == 1
    keep show event
    tempfile m1
    quietly save `m1'
restore
merge 1:1 show using `m1', nogen
* (b) the rest: by town from the crosswalk, dates within 1 day
preserve
    keep if missing(event)
    drop event
    merge m:1 src sid using `showloc', keep(match) nogen
    joinby lk using "$data/calendar.dta"
    keep if sd <= d1 + 1 & ed >= d0 - 1
    bysort show (sd): keep if _n == 1
    keep show event
    rename event event2
    tempfile m2
    quietly save `m2'
restore
merge 1:1 show using `m2', nogen
replace event = event2 if missing(event)
drop event2
keep show src event
quietly save "$data/shows.dta", replace

* ---- 1.8  State outlines for the map; county centers -------------------------------
import delimited using "$raw/xwalks/`outline_file'", clear varnames(1) encoding(utf-8)
gen long order = _n
quietly save "$data/outline.dta", replace
import delimited using "$raw/xwalks/`county_file'", clear varnames(1) stringcols(1 2) encoding(utf-8) bindquote(strict)
gen long cid = _n                     // county id, used by S, C.4 and D
quietly save "$data/counties.dta", replace

* ---- 1.9  All competitions over time (2013-2026) and rider awards by state ----------
* 2013-2024 from the competition list, 2025-2026 from the competition calendar
* (both: not cancelled, not breed-restricted). The list's city field sometimes
* carries a prefix ("A ", "SPECIAL COMPETITION ", "Regional "); the lat/lon
* crosswalk is keyed by the raw city and state as they appear in the file.
import delimited using "$raw/xwalks/`comp_latlon'", clear varnames(1) stringcols(1 2) encoding(utf-8) bindquote(strict)
tempfile ull
quietly save `ull'
import delimited using "$raw/where are competitions/`comp_file'", clear varnames(1) ///
    stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
keep if canceled == "no" & city != ""
merge m:1 city state using `ull', keep(match) nogen
gen sd = date(start_date, "MDY")
gen yr = year(sd)
keep if yr <= 2024
keep yr state lat lon
tempfile c1
quietly save `c1'
import delimited using "$raw/where are competitions/`cal_file'", clear varnames(1) ///
    stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
drop if ustrregexm(ustrlower(competition_name), "cancel|restricted to")
lockey lk location
merge m:1 lk using `latlon', keep(match) nogen
gen sd = date(start_date, "MDY")
gen yr = year(sd)
keep if inrange(yr, 2025, 2026)
gen state2 = strtrim(state)
drop state
rename state2 state
keep yr state lat lon
append using `c1'
drop if inlist(state, "AK", "HI")
quietly save "$data/comps_over_time.dta", replace

import delimited using "$raw/rider awards/`awards_file'", clear varnames(1) stringcols(_all) encoding(utf-8)
gen yr = year(date(award_date, "MDY"))
keep if yr >= 2017 & state != ""
collapse (count) awards = yr, by(state)
quietly save "$data/awards_state.dta", replace

* ---- 1.10  Show fees by USDF region (prize lists, 2025 on) ----------------------
* Per show: class fee (median of its Second-Fourth Level test lines) and the
* highest stall, office, drug, shavings and grounds fee. Only shows with a class
* fee line; a show needs 3+ of the 6 parts known, the rest are filled with the
* national median. Fee per show = stall + office + drug + grounds + 3 bags of
* shavings + 2 classes (same as the warmblood post).
* Expect: national medians class $55, stall $150, office $45, drug $23,
*   shavings $12, grounds $40. Regional median fee per show (shows):
*   1 $384 (39), 2 $381 (19), 3 $389 (31), 4 $434 (8), 5 $604 (3),
*   6 $413 (11), 7 $407 (2), 8 $426 (29), 9 $348 (19)
import delimited using "$raw/costs - prize lists/`fees2_file'", ///
    clear varnames(1) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
gen fshow = "b" + show_id + "_" + year
destring year, replace
gen state = ustrregexs(1) if ustrregexm(series, "\[[^,\]]*,\s*([A-Z][A-Z])\]")
keep fshow year state line amounts
tempfile f2
quietly save `f2'
import delimited using "$raw/costs - prize lists/`fees1_file'", ///
    clear varnames(1) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
keep if cancelled == "no" & likely_schooling == "no"
gen year = real(substr(start_date, 1, 4))
* one show = organizer + show id + start date (show ids repeat across organizers)
gen fshow = "a" + organizer_id + "_" + event_or_show_id + "_" + start_date
gen state = ustrregexs(1) if ustrregexm(location, ",\s*([A-Z][A-Z])(\s+[0-9]{5})?\s*$")
keep fshow year state line amounts
append using `f2'
keep if year >= 2025
gen a = real(ustrregexs(0)) if ustrregexm(amounts, "^[^;, |]+")
quietly save "$data/fee_lines.dta", replace
* class fee per show
keep if ustrregexm(line, "(?i)(second|third|fourth) level,? test") & ustrlen(line) < 90 & inrange(a, 20, 150)
collapse (median) fclass = a, by(fshow)
quietly save "$data/fee_shows.dta", replace
* the other fees: highest matching amount per show
capture program drop showfee
program define showfee
    args v pat lo hi
    use "$data/fee_lines.dta", clear
    keep if ustrregexm(line, "(?i)`pat'") & inrange(a, `lo', `hi')
    collapse (max) f`v' = a, by(fshow)
    merge 1:1 fshow using "$data/fee_shows.dta", keep(using match) nogen
    quietly save "$data/fee_shows.dta", replace
end
showfee stall   "stall"                                100 800
showfee office  "office fee"                            10 150
showfee drug    "drug|medication"                       10  40
showfee shav    "shavings"                               8  30
showfee grounds "grounds fee|facility fee|haul.?in"     10 150
use "$data/fee_lines.dta", clear
keep if state != ""
bysort fshow: keep if _n == 1
keep fshow state
merge 1:1 fshow using "$data/fee_shows.dta", keep(using match) nogen
egen nknown = rownonmiss(fclass fstall foffice fdrug fshav fgrounds)
foreach v in class stall office drug shav grounds {
    quietly summarize f`v', detail
    display as result "national median `v': " r(p50)
    replace f`v' = r(p50) if missing(f`v')
}
gen double fee = fstall + foffice + fdrug + fgrounds + 3 * fshav + 2 * fclass
keep if nknown >= 3 & state != ""
tempfile fstate
quietly save `fstate'
* state -> USDF region. Written out (from the 2025-2028 calendar, where every
* state has one region; ND, SD, DE, RI, DC have no calendar shows and are set by hand)
* so the regions don't depend on how the calendar file is read.
clear
input str2 state byte region
"AK" 6
"AL" 3
"AR" 9
"AZ" 5
"CA" 7
"CO" 5
"CT" 8
"DC" 1
"DE" 1
"FL" 3
"GA" 3
"HI" 7
"IA" 4
"ID" 6
"IL" 2
"IN" 2
"KS" 4
"KY" 2
"LA" 9
"MA" 8
"MD" 1
"ME" 8
"MI" 2
"MN" 4
"MO" 4
"MS" 9
"MT" 6
"NC" 1
"ND" 4
"NE" 4
"NH" 8
"NJ" 1
"NM" 5
"NV" 7
"NY" 8
"OH" 2
"OK" 9
"OR" 6
"PA" 1
"RI" 8
"SC" 3
"SD" 4
"TN" 3
"TX" 9
"UT" 5
"VA" 1
"VT" 8
"WA" 6
"WI" 2
"WV" 2
"WY" 5
end
tempfile streg
quietly save `streg'
use `fstate', clear
merge m:1 state using `streg', keep(master match) nogen
drop if missing(region)
tab state region
collapse (median) rfee = fee (count) rshows = fee, by(region)
list, noobs clean
quietly save "$data/region_fees.dta", replace

*=============================================================================
*  RAW PULL: END
*=============================================================================


/******************************************************************************
  PART 2  ANALYSIS
******************************************************************************/

capture log close
log using "$logs/show_desert.log", replace text

* Chart look (same as the other posts)
global BG    "246 243 235"
global INK   "36 43 38"
global GREY  "108 111 105"
global GRID  "235 229 216"
global RULE  "227 221 208"
global BORDER "214 207 191"
global GREEN "67 136 97"
global TERRA "179 94 58"
global SAND  "223 205 150"
global GOLD  "178 140 69"
global SRC   "Publicly posted results from recognized shows, Oct 2025-Sep 2026 season."
global GFRAME `"graphregion(color("$BG") margin(l=2 r=4 t=3 b=2)) plotregion(color("$BG") lcolor(none)) legend(off)"'
capture graph set window fontface "Inter"


/******************************************************************************
  S  THE SHOW DESERT: HOW FAR, AND WHAT DOES THE DRIVE COST?
******************************************************************************/
* Every lower-48 county center x every show weekend on the season's calendar
* (open shows; breed-restricted shows are in F). For each county:
*   near    miles to the nearest show weekend
*   w100    show weekends within 100 miles ("drivable", about a 2-hour haul)
*   w150    show weekends within 150 miles
*   cost4   travel for a season of $NSHOWS show weekends at the $NSHOWS nearest
*           ($PERMILE a mile round trip, + $HOTEL if over $HOTELMI miles)

capture program drop showdesert
program define showdesert
    args evfile outfile
    use "`evfile'", clear
    drop if inlist(state, "AK", "HI")
    keep event lat lon
    rename (lat lon) (elat elon)
    tempfile evs
    quietly save `evs'
    use "$data/counties.dta", clear
        cross using `evs'
    gen double miles = 3958.8 * 2 * asin(sqrt( sin((elat - lat) * _pi / 360)^2 +       ///
        cos(lat * _pi / 180) * cos(elat * _pi / 180) * sin((elon - lon) * _pi / 360)^2 ))
    gen double cost = 2 * miles * $PERMILE + cond(miles > $HOTELMI, $HOTEL, 0)
    bysort cid (miles): gen int k = _n
    gen double c4 = cost if k <= $NSHOWS
    gen byte w100 = miles <= 100
    gen byte w150 = miles <= 150
    collapse (min) near = miles (sum) w100 w150 cost4 = c4, by(cid state county lat lon)
    quietly save "`outfile'", replace
end

* ---- S.1  Miles and travel cost by county ---------------------------------------
* Expect (3,107 counties): nearest show median 72 miles; within 50 miles 33%;
*   over 150 miles 14.5%; over 250 miles 4%; no show weekend within 100 miles 32%
*   travel for a 4-show season: median about $1,770; under $500 27%;
*   $500-2,000 33%; over $2,000 40%
*   Montana: median county 121 miles, about $3,030; North Dakota 356 miles
*   Show weekends within 100 miles (489 in the lower 48): 4+ 47%; 1-3 21%;
*   none 32%; state medians FL 28, NJ 43, MT/ND/SD/KS/NE/WY/NM/NV/AR/LA/MI 0.
*   Within 150 miles: none 14.5%, 1-3 14.5%
showdesert "$data/events.dta" "$data/counties_show.dta"
use "$data/counties_show.dta", clear
count
summarize near, detail
foreach c in "near <= 50" "near > 150" "near > 250" "w100 == 0" "w100 >= 1 & w100 <= 3" "w100 >= 4" "w150 == 0" "w150 >= 1 & w150 <= 3" "cost4 < 500" "cost4 >= 500 & cost4 <= 2000" "cost4 > 2000" {
    quietly count if `c'
    display as result "`c': " %5.3f r(N) / _N
}
summarize cost4, detail
* by state, most expensive first
preserve
    collapse (median) near w100 cost4 (count) counties = cid, by(state)
    gsort -cost4
    format near cost4 %6.0f
    list in 1/12, noobs clean
restore

* ---- S.2  Riders (worst case: spread evenly over their state's counties) --------
* Expect: 4+ show weekends within 100 miles 66%; none 19%;
*   within 50 miles of a show 50%; travel under $500 46%;
*   travel over $2,000 24% (an upper bound: riders cluster near show towns)
merge m:1 state using "$data/awards_state.dta", keep(master match) nogen
replace awards = 0 if missing(awards)
bysort state: gen double w = awards / _N
quietly summarize w
replace w = w / r(sum)
foreach c in "w100 >= 4" "w100 == 0" "near <= 50" "cost4 < 500" "cost4 > 2000" {
    quietly summarize w if `c'
    display as result "riders, `c': " %5.3f r(sum)
}

* ---- S.3  Chart: are you in a show desert? (appendix_travel_cost_map.png) --------------
capture program drop albers
program define albers
    args x y lon lat
    local p1 = 29.5 * _pi / 180
    local p2 = 45.5 * _pi / 180
    local l0 = 37.5 * _pi / 180
    local n  = (sin(`p1') + sin(`p2')) / 2
    local C  = cos(`p1')^2 + 2 * `n' * sin(`p1')
    local r0 = sqrt(`C' - 2 * `n' * sin(`l0')) / `n'
    gen double `x' = sqrt(`C' - 2*`n'*sin(`lat'*_pi/180)) / `n' * sin(`n' * (`lon' + 96) * _pi / 180)
    gen double `y' = `r0' - sqrt(`C' - 2*`n'*sin(`lat'*_pi/180)) / `n' * cos(`n' * (`lon' + 96) * _pi / 180)
end

use "$data/counties_show.dta", clear
gen bin = cond(cost4 < 500, 1, cond(cost4 <= 2000, 2, 3))
forvalues b = 1/3 {
    quietly count if bin == `b'
    local pb`b' = round(100 * r(N) / _N)
}
append using "$data/outline.dta"
albers x y lon lat
sort segment order
twoway (scatter y x if bin == 1, msymbol(o) msize(vsmall) mcolor("$GREEN") mlwidth(none))      ///
       (scatter y x if bin == 2, msymbol(o) msize(vsmall) mcolor("$SAND") mlwidth(none))       ///
       (scatter y x if bin == 3, msymbol(o) msize(vsmall) mcolor("$TERRA") mlwidth(none))      ///
       (line y x if !missing(segment), cmissing(n) lcolor("$BORDER") lwidth(vthin)),            ///
    aspectratio(0.45) yscale(off range(-0.21 0.25)) xscale(off range(-0.38 0.62)) ylabel(none) xlabel(none) ytitle("") xtitle("") ///
    text(0.20 0.40 "{bf:under \$500}" "{it:`pb1'% of counties}", color("$GREEN") place(e) size(small) justification(left)) ///
    text(0.12 0.40 "{bf:\$500-2,000}" "{it:`pb2'% of counties}", color("$GOLD") place(e) size(small) justification(left)) ///
    text(0.04 0.40 "{bf:over \$2,000}" "{it:`pb3'% of counties}", color("$TERRA") place(e) size(small) justification(left)) ///
    text(-0.06 0.40 "{it:Counties aren't riders: most riders}" "{it:live near the cities that host shows.}", color("$GREY") place(e) size(vsmall) justification(left)) ///
    title(`"{fontface "Lora":Are you in a show desert?}"', size(vlarge)                       ///
          color("$INK") pos(11) justification(left) span)                                   ///
    subtitle("Every county in the lower 48, colored by the travel cost of a season of 4 show weekends at the nearest shows", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                     ///
    note("Travel only (entries not included): \$1 per mile hauling, round trip, plus \$300 for 2 hotel nights when the show is over 75 miles away." ///
         "Dot = county center; straight-line miles. Recognized open shows on the Oct 2025-Sep 2026 calendar; breed-restricted shows left out.", ///
          size(vsmall) color("$GREY") pos(7) span)                                         ///
    caption(`"{fontface "Lora":On the Plains and in the Mountain West, getting to shows can cost more than entering them.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                        ///
    $GFRAME xsize(12.8) ysize(7.2)
quietly graph export "$figs/appendix_travel_cost_map.png", replace width(1920)

* ---- S.4  Chart: how many shows can you drive to? (1_drivable_shows.png) --------
use "$data/counties_show.dta", clear
gen bin = cond(w100 >= 4, 1, cond(w100 >= 1, 2, 3))
forvalues b = 1/3 {
    quietly count if bin == `b'
    local pb`b' = round(100 * r(N) / _N)
}
append using "$data/outline.dta"
albers x y lon lat
sort segment order
twoway (scatter y x if bin == 1, msymbol(o) msize(vsmall) mcolor("$GREEN") mlwidth(none))      ///
       (scatter y x if bin == 2, msymbol(o) msize(vsmall) mcolor("$SAND") mlwidth(none))       ///
       (scatter y x if bin == 3, msymbol(o) msize(vsmall) mcolor("$TERRA") mlwidth(none))      ///
       (line y x if !missing(segment), cmissing(n) lcolor("$BORDER") lwidth(vthin)),            ///
    aspectratio(0.45) yscale(off range(-0.21 0.25)) xscale(off range(-0.38 0.62)) ylabel(none) xlabel(none) ytitle("") xtitle("") ///
    text(0.20 0.40 "{bf:4 or more}" "{it:`pb1'% of counties}", color("$GREEN") place(e) size(small) justification(left)) ///
    text(0.12 0.40 "{bf:1 to 3}" "{it:`pb2'% of counties}", color("$GOLD") place(e) size(small) justification(left)) ///
    text(0.04 0.40 "{bf:none}" "{it:`pb3'% of counties}", color("$TERRA") place(e) size(small) justification(left)) ///
    text(-0.06 0.40 "{it:4 show weekends is}" "{it:about a season's worth.}", color("$GREY") place(e) size(vsmall) justification(left)) ///
    title(`"{fontface "Lora":How many shows can you drive to?}"', size(vlarge)                ///
          color("$INK") pos(11) justification(left) span)                                   ///
    subtitle("Every county in the lower 48, colored by the number of recognized show weekends within 100 miles (about a 2-hour haul)", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                     ///
    note("100 straight-line miles is about 120 road miles, or 2 to 2.5 hours with a trailer. Dot = county center." ///
         "Recognized open shows on the Oct 2025-Sep 2026 calendar (489 show weekends in the lower 48); breed-restricted shows left out.", ///
          size(vsmall) color("$GREY") pos(7) span)                                         ///
    caption(`"{fontface "Lora":Half of counties have a season's worth of shows nearby. A third have none.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                        ///
    $GFRAME xsize(12.8) ysize(7.2)
quietly graph export "$figs/1_drivable_shows.png", replace width(1920)

* ---- S.5  Chart: shows AND miles, stacked (1_shows_and_miles.png) ---------
*   Top map: show weekends within 100 miles (as S.4). Bottom map: miles to the
*   nearest show weekend. The bottom map is the same counties moved 0.55 down.
*   Expect: within 100 mi 47/21/32%; nearest <50 33%, 50-100 35%, 100-150 18%, >150 14%
use "$data/counties_show.dta", clear
gen bin  = cond(w100 >= 4, 1, cond(w100 >= 1, 2, 3))
gen mbin = cond(near < 50, 1, cond(near <= 100, 2, cond(near <= 150, 3, 4)))
forvalues b = 1/3 {
    quietly count if bin == `b'
    local pb`b' = round(100 * r(N) / _N)
}
forvalues b = 1/4 {
    quietly count if mbin == `b'
    local pm`b' = round(100 * r(N) / _N)
}
append using "$data/outline.dta"
albers x y lon lat
gen double y2 = y - 0.55
sort segment order
twoway (scatter y x  if bin == 1,  msymbol(o) msize(vsmall) mcolor("$GREEN") mlwidth(none))     ///
       (scatter y x  if bin == 2,  msymbol(o) msize(vsmall) mcolor("$SAND") mlwidth(none))      ///
       (scatter y x  if bin == 3,  msymbol(o) msize(vsmall) mcolor("$TERRA") mlwidth(none))     ///
       (scatter y2 x if mbin == 1, msymbol(o) msize(vsmall) mcolor("$GREEN") mlwidth(none))     ///
       (scatter y2 x if mbin == 2, msymbol(o) msize(vsmall) mcolor("$SAND") mlwidth(none))      ///
       (scatter y2 x if mbin == 3, msymbol(o) msize(vsmall) mcolor("$TERRA") mlwidth(none))     ///
       (scatter y2 x if mbin == 4, msymbol(o) msize(vsmall) mcolor("110 49 32") mlwidth(none))  ///
       (line y x  if !missing(segment), cmissing(n) lcolor("$BORDER") lwidth(vthin))          ///
       (line y2 x if !missing(segment), cmissing(n) lcolor("$BORDER") lwidth(vthin)),         ///
    aspectratio(0.95) yscale(off range(-0.80 0.30)) xscale(off range(-0.40 0.70)) ylabel(none) xlabel(none) ytitle("") xtitle("") ///
    text(0.29 -0.38 "{bf:How many show weekends are within 100 miles?}", color("$INK") place(e) size(medsmall)) ///
    text(-0.26 -0.38 "{bf:How far is the nearest show?}", color("$INK") place(e) size(medsmall)) ///
    text(0.18 0.45 "{bf:4 or more}" "{it:`pb1'% of counties}", color("$GREEN") place(e) size(small) justification(left)) ///
    text(0.10 0.45 "{bf:1 to 3}" "{it:`pb2'% of counties}", color("$GOLD") place(e) size(small) justification(left)) ///
    text(0.02 0.45 "{bf:none}" "{it:`pb3'% of counties}", color("$TERRA") place(e) size(small) justification(left)) ///
    text(-0.37 0.45 "{bf:under 50 miles}" "{it:`pm1'% of counties}", color("$GREEN") place(e) size(small) justification(left)) ///
    text(-0.45 0.45 "{bf:50 to 100 miles}" "{it:`pm2'% of counties}", color("$GOLD") place(e) size(small) justification(left)) ///
    text(-0.53 0.45 "{bf:100 to 150 miles}" "{it:`pm3'% of counties}", color("$TERRA") place(e) size(small) justification(left)) ///
    text(-0.61 0.45 "{bf:over 150 miles}" "{it:`pm4'% of counties}", color("110 49 32") place(e) size(small) justification(left)) ///
    title(`"{fontface "Lora":Are you in a show desert?}"', size(vlarge)                       ///
          color("$INK") pos(11) justification(left) span)                                   ///
    subtitle("Every county in the lower 48: how many show weekends are within 100 miles, and how far is the nearest one", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                     ///
    note("Straight-line miles from the county center (about 1/5 shorter than the drive). Recognized open shows on the Oct 2025-Sep 2026 calendar" ///
         "(489 show weekends in the lower 48); breed-restricted shows left out. 4 show weekends is about a season's worth.", ///
          size(vsmall) color("$GREY") pos(7) span)                                         ///
    caption(`"{fontface "Lora":A third of counties have no show within 100 miles, mostly on the Plains and in the West.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                        ///
    $GFRAME xsize(12.8) ysize(13)
quietly graph export "$figs/1_shows_and_miles.png", replace width(1920)


/******************************************************************************
  A  HOW MANY SHOW WEEKENDS HAVE A PANEL, OR THREE JUDGES?
******************************************************************************/

* ---- A.1  Coverage ------------------------------------------------------------------
* Expect: 522 results shows in the season, 513 matched to a show weekend
*   (the rest are breed-restricted shows); 497 show weekends on the calendar,
*   366 (74%) with posted results

use "$data/shows.dta", clear
count
count if !missing(event)
use "$data/events.dta", clear
merge 1:m event using "$data/shows.dta", keepusing(event) keep(master match)
gen byte covered = _merge == 3
drop _merge
bysort event: keep if _n == 1
count
tab covered
tab region covered, row nofreq
keep event covered
quietly save "$data/covered.dta", replace

* ---- A.2  MER rides in the season ----------------------------------------------------
* Expect: 10,837 MER-test rides; 11.4% judged by a panel (2+ judges)

use "$data/rides.dta", clear
keep if mer & inrange(pct, 30, 90)
merge m:1 show using "$data/shows.dta", keep(match) nogen keepusing(event)
drop if missing(event)
duplicates drop date rk hk level test pct, force
gen byte panelride = nj >= 2
count
summarize panelride
quietly save "$data/mer_season.dta", replace

* ---- A.3  Judge setup per show weekend and level ------------------------------------
* 1 judge / 2 judges / 3+ judges across the weekend's MER tests at that level,
* or a panel (any MER ride at that level with 2+ judges).
* Expect (Second / Third / Fourth):
*   one judge     32% / 34% / 36%
*   two judges    38% / 40% / 39%
*   three or more 15% / 14% / 13%
*   a panel       16% / 12% / 13%   (55 / 39 / 40 weekends)

use "$data/mer_season.dta", clear
keep event level j? nj
gen long r = _n
reshape long j, i(r) j(slot)
drop if j == ""
bysort event level j: keep if _n == 1
collapse (count) njud = slot, by(event level)
tempfile nj
quietly save `nj'
use "$data/mer_season.dta", clear
collapse (max) panel = panelride, by(event level)
merge 1:1 event level using `nj', nogen
replace njud = 0 if missing(njud)
gen cat = cond(panel, 4, cond(njud >= 3, 3, cond(njud == 2, 2, 1)))
label define cat 1 "1 judge" 2 "2 judges" 3 "3+ judges" 4 "Panel"
label values cat cat
quietly save "$data/event_level.dta", replace
tab level cat, row
tab cat


/******************************************************************************
  B  WHAT CAN ONE SHOW WEEKEND GET YOU?
******************************************************************************/

* ---- B.1  Riders who finished the MER from one weekend alone ------------------------
* Per rider, level and show weekend: did that weekend's 63%+ scores meet the
* rule on their own? Panel passes count once each; single-judge passes count
* once per different judge. Done = 3 counted, or 2 with at least one panel.
* Expect, riders with 2+ scores of 63%+ that weekend (N, share done):
*   1 judge 153, 0%   2 judges 580, 0%   3+ judges 428, 17.8%   panel 357, 75.4%
* Expect, all riders at the weekend: 3+ judges 4.6%, panel 20.2%

use "$data/mer_season.dta", clear
gen byte pass = pct >= 63
gen byte ppanel  = pass & nj >= 2
gen byte psingle = pass & nj == 1
bysort rk level event judge1 psingle: gen byte newj = psingle & _n == 1
collapse (count) rides = pct (sum) passes = pass npanel = ppanel nsingle = newj, by(rk level event)
gen ok = npanel + nsingle
gen byte done = (npanel >= 1 & ok >= 2) | ok >= 3
merge m:1 event level using "$data/event_level.dta", keep(match) nogen keepusing(cat)
tabstat done if passes >= 2, by(cat) statistics(n mean)
tabstat done, by(cat) statistics(n mean)

* numbers for the chart
forvalues c = 1/4 {
    quietly summarize done if passes >= 2 & cat == `c'
    local done`c' = round(100 * r(mean))
}
use "$data/event_level.dta", clear
forvalues c = 1/4 {
    quietly count if cat == `c'
    local n`c' = r(N)
}
quietly count
forvalues c = 1/4 {
    local sh`c' = round(100 * `n`c'' / r(N))
}

* ---- B.2  Chart: can you get the MER in one weekend? (4_one_weekend.png) ------
* 10 dots per row, filled = riders (out of 10) who finished that weekend.
clear
quietly set obs 30
gen row = ceil(_n / 10)                      // 1 panel, 2 three+ judges, 3 one/two judges
gen x   = _n - 10 * (row - 1)
gen y   = 4 - row
gen p   = cond(row == 1, `done4', cond(row == 2, `done3', 0))
gen byte filled = x <= round(p / 10)
local r1 = round(`done4' / 10)
local r2 = round(`done3' / 10)
twoway (scatter y x if !filled, msymbol(Oh) msize(huge) mcolor("214 207 191"))             ///
       (scatter y x if filled & row == 1, msymbol(O) msize(huge) mcolor("$GREEN"))           ///
       (scatter y x if filled & row == 2, msymbol(O) msize(huge) mcolor("$SAND")),           ///
    text(3.4 0.6 "If the show had a panel at your level", place(e) color("$INK") size(medium)) ///
    text(2.4 0.6 "If it had 3+ different judges at your level", place(e) color("$INK") size(medium)) ///
    text(1.4 0.6 "If it had only 1 or 2 judges at your level", place(e) color("$INK") size(medium)) ///
    text(3 11 `"{fontface "Lora":about `r1' of 10 (`done4'%)}"', place(e) color("$GREEN") size(medlarge)) ///
    text(2 11 `"{fontface "Lora":about `r2' of 10 (`done3'%)}"', place(e) color("$GOLD") size(medlarge)) ///
    text(1 11 `"{fontface "Lora":none: not enough judges to finish}"', place(e) color("$GREY") size(medlarge)) ///
    ylabel(none) yscale(range(0.6 3.7) off) xlabel(none) xscale(range(0.5 20) off) ytitle("") xtitle("") ///
    title(`"{fontface "Lora":Can you get the MER in one weekend?}"', size(vlarge)            ///
          color("$INK") pos(11) justification(left) span)                                   ///
    subtitle("Out of 10 riders who scored 63%+ twice at the same show weekend, how many had the MER done by Sunday?", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                     ///
    note("$SRC Second-Fourth Level MER tests. A panel = 2+ judges on the same ride.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":A panel isn't required. But it's the only real one-weekend shortcut.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                        ///
    $GFRAME xsize(12.8) ysize(7.2)
quietly graph export "$figs/4_one_weekend.png", replace width(1920)


/******************************************************************************
  C  HOW FAR DO YOU DRIVE TO RIDE UNDER THREE DIFFERENT JUDGES?
******************************************************************************/

* ---- C.1  Towns x show weekends: miles apart ----------------------------------------
* Towns = places that hosted a show weekend in the season (lower 48).
* Expect: 166 towns (AK/HI dropped)

use "$data/events.dta", clear
drop if inlist(state, "AK", "HI")
merge 1:1 event using "$data/covered.dta", nogen keep(master match)
keep event lat lon covered
rename (lat lon) (elat elon)
tempfile ev
quietly save `ev'
use "$data/events.dta", clear
drop if inlist(state, "AK", "HI")
bysort lk (event): gen weekends = _N
by lk: keep if _n == 1
keep lk location state region lat lon weekends
quietly save "$data/venues.dta", replace
count
cross using `ev'
* great-circle miles
gen double miles = 3958.8 * 2 * asin(sqrt( sin((elat - lat) * _pi / 360)^2 +           ///
    cos(lat * _pi / 180) * cos(elat * _pi / 180) * sin((elon - lon) * _pi / 360)^2 ))
quietly save "$data/pairs.dta", replace

* ---- C.2  Miles to the nearest panel, per level -------------------------------------
* miles_L     nearest show weekend with a panel at level L (from posted results)
* milesgen_L  same, but pretending every show weekend with no posted results
*             had a panel too (the most generous case)
* Expect (Second / Third / Fourth):
*   median miles to nearest panel    98 / 117 / 93
*   towns over 250 miles             16 / 22 / 28   (of 166)
*   still over 150 if every unseen show had a panel   17 / 19 / 21
*   median different judges within 250 miles   40 / 38 / 35;  towns with < 3:  1 / 1 / 2
* Miles to ride under 3 different judges, or to a panel ("reach"):
*   median 0 / 0 / 8; within 50 miles 139 / 135 / 124 towns;
*   50-150 miles 23 / 26 / 32;  over 150 miles 4 / 5 / 10
*   median MER show weekends within 100 miles 8 / 8 / 8; towns with < 3: 31 / 32 / 37

foreach L in second third fourth {
    use "$data/event_level.dta", clear
    keep if level == "`L'"
    keep event panel
    tempfile pl
    quietly save `pl'

    use "$data/pairs.dta", clear
    merge m:1 event using `pl', keep(master match) nogen
    replace panel = 0 if missing(panel)
    gen double mp  = miles if panel
    gen double mpg = miles if panel | !covered
    gen byte p250  = panel & miles <= $NEAR
    collapse (min) miles_`L' = mp milesgen_`L' = mpg (sum) panels250_`L' = p250, by(lk)
    tempfile d
    quietly save `d'

    * different judges at this level at show weekends within 250 miles
    use "$data/mer_season.dta", clear
    keep if level == "`L'"
    keep event j?
    gen long r = _n
    reshape long j, i(r) j(slot)
    drop if j == ""
    bysort event j: keep if _n == 1
    keep event j
    tempfile ej
    quietly save `ej'
    use "$data/pairs.dta", clear
    keep if miles <= $NEAR
    keep lk event
    joinby event using `ej'
    bysort lk j: keep if _n == 1
    collapse (count) judges250_`L' = event, by(lk)
    merge 1:1 lk using `d', nogen
    tempfile d
    quietly save `d', replace

    * miles to the third different judge: each judge's nearest show weekend,
    * then the third-smallest of those distances (all season, this level)
    use "$data/pairs.dta", clear
    keep lk event miles
    joinby event using `ej'
    collapse (min) miles, by(lk j)
    sort lk miles
    by lk: gen double judge3_`L' = miles[3]
    by lk: keep if _n == 1
    keep lk judge3_`L'
    merge 1:1 lk using `d', nogen

    * show weekends with MER tests at this level within 100 miles
    preserve
        use "$data/event_level.dta", clear
        keep if level == "`L'"
        keep event
        gen byte hasmer = 1
        tempfile hm
        quietly save `hm'
        use "$data/pairs.dta", clear
        merge m:1 event using `hm', keep(master match) nogen
        gen byte w100 = hasmer == 1 & miles <= 100
        collapse (sum) wk100_`L' = w100, by(lk)
        tempfile w
        quietly save `w'
    restore
    merge 1:1 lk using `w', nogen

    * reach = drive to 3 different judges, or to a panel (2 scores do there)
    gen double reach_`L' = min(judge3_`L', miles_`L')

    merge 1:1 lk using "$data/venues.dta", nogen
    replace judges250_`L' = 0 if missing(judges250_`L')
    quietly save "$data/venues.dta", replace

    display as result _n "---- `L' level ----"
    summarize miles_`L', detail
    count if miles_`L' > 250
    count if miles_`L' > 150
    count if milesgen_`L' > 150
    count if panels250_`L' == 0
    summarize judges250_`L', detail
    count if judges250_`L' < 3
    summarize reach_`L', detail
    count if reach_`L' <= 50
    count if reach_`L' > 50 & reach_`L' <= 150
    count if reach_`L' > 150
    summarize wk100_`L', detail
    count if wk100_`L' < 3
}

* the towns furthest from three different judges (Third Level)
* Expect, over 150 miles: Santa Fe NM 271, Bozeman MT 204, Grand Junction CO 181,
*   Pensacola FL 177, Kalispell MT 151
use "$data/venues.dta", clear
gsort -reach_third
format miles_* milesgen_* judge3_* reach_* %5.0f
list location reach_second reach_third reach_fourth judge3_third miles_third wk100_third ///
    if reach_third > 100, noobs clean
gen bin = cond(reach_third <= 50, 1, cond(reach_third <= 150, 2, 3))
tab bin

* ---- C.3  Chart: miles to three judges, by town (appendix_mer_map_towns.png) -----------
* (albers is defined in S.3)
use "$data/venues.dta", clear
gen bin = cond(reach_third <= 50, 1, cond(reach_third <= 150, 2, 3))
forvalues b = 1/3 {
    quietly count if bin == `b'
    local nb`b' = r(N)
}
quietly count
local ntown = r(N)
gen lab = ""
foreach t in "Kalispell, MT" "Bozeman, MT" "Santa Fe, NM" "Grand Junction, CO" "Pensacola, FL" {
    replace lab = substr("`t'", 1, strpos("`t'", ",") - 1) if ustrregexra(location, "\s+,", ",") == "`t'"
}
append using "$data/outline.dta"
albers x y lon lat
sort segment order
twoway (line y x if !missing(segment), cmissing(n) lcolor("$BORDER") lwidth(vthin))            ///
       (scatter y x if bin == 1, msymbol(O) msize(small) mcolor("$GREEN") mlcolor("$BG"))      ///
       (scatter y x if bin == 2, msymbol(O) msize(small) mcolor("$SAND") mlcolor("$BG"))       ///
       (scatter y x if bin == 3, msymbol(O) msize(small) mcolor("$TERRA") mlcolor("$BG")       ///
            mlabel(lab) mlabpos(3) mlabcolor("$TERRA") mlabsize(small)),                     ///
    aspectratio(0.45) yscale(off range(-0.21 0.25)) xscale(off range(-0.38 0.62)) ylabel(none) xlabel(none) ytitle("") xtitle("") ///
    text(0.20 0.40 "{bf:within 50 miles}" "{it:`nb1' of `ntown' towns}", color("$GREEN") place(e) size(small) justification(left)) ///
    text(0.12 0.40 "{bf:50-150 miles}" "{it:`nb2' of `ntown' towns}", color("$GOLD") place(e) size(small) justification(left)) ///
    text(0.04 0.40 "{bf:over 150 miles}" "{it:`nb3' of `ntown' towns}", color("$TERRA") place(e) size(small) justification(left)) ///
    title(`"{fontface "Lora":Is there an MER desert near you?}"', size(vlarge)                ///
          color("$INK") pos(11) justification(left) span)                                   ///
    subtitle("Each town that hosts shows, colored by how far you'd drive to ride under 3 different judges in a season", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                     ///
    note("Third Level shown; Second and Fourth look alike. A panel counts as reaching it (2 scores do). Some sand dots sit near shows with no posted results." "$SRC", ///
          size(vsmall) color("$GREY") pos(7) span)                                         ///
    caption(`"{fontface "Lora":Almost nowhere. For most riders, three judges are a short drive away.}"',                     ///
          size(medium) color("$TERRA") pos(7) span)                                        ///
    $GFRAME xsize(12.8) ysize(7.2)
quietly graph export "$figs/appendix_mer_map_towns.png", replace width(1920)

* ---- C.4  The rural rider: the same from every county center ----------------------
* Expect (Third Level, 3,107 counties): median 89 miles; within 50 miles 24%;
*   50-150 miles 57%; over 150 miles 20%; over 250 miles 5.6%;
*   median MER show weekends within 100 miles 2; no weekend within 100 miles 35%
*   Montana: every county 109+ miles, median 226
*   (post, section 4: 20% of counties are 150+ miles from three judges or a
*   panel, versus 14.5% from any show at all, S.1)
*   With BREED = 1: over 150 miles 19.3%
use "$data/event_level.dta", clear
keep if level == "third"
keep event panel
tempfile pl3
quietly save `pl3'
use "$data/mer_season.dta", clear
keep if level == "third"
keep event j?
gen long r = _n
reshape long j, i(r) j(slot)
drop if j == ""
bysort event j: keep if _n == 1
keep event j
tempfile ej3
quietly save `ej3'

use "$data/counties.dta", clear
cross using `ev'
gen double miles = 3958.8 * 2 * asin(sqrt( sin((elat - lat) * _pi / 360)^2 +           ///
    cos(lat * _pi / 180) * cos(elat * _pi / 180) * sin((elon - lon) * _pi / 360)^2 ))
keep cid event miles
merge m:1 event using `pl3', keep(master match)
gen byte hasmer = _merge == 3
drop _merge
replace panel = 0 if missing(panel)
gen double mp  = miles if panel
gen byte  w100 = hasmer & miles <= 100
tempfile cpairs
quietly save `cpairs'
collapse (min) panel_mi = mp (sum) wk100 = w100, by(cid)
tempfile c1
quietly save `c1'
use `cpairs', clear
keep cid event miles
joinby event using `ej3'
collapse (min) miles, by(cid j)
sort cid miles
by cid: gen double judge3 = miles[3]
by cid: keep if _n == 1
keep cid judge3
merge 1:1 cid using `c1', nogen
merge 1:1 cid using "$data/counties.dta", nogen
gen double reach = min(judge3, panel_mi)
quietly save "$data/counties_reach.dta", replace
count
summarize reach, detail
gen bin = cond(reach <= 50, 1, cond(reach <= 150, 2, 3))
tab bin
count if reach > 250
summarize wk100, detail
count if wk100 == 0
summarize reach if state == "MT", detail
tab state if bin == 3, sort

* ---- C.5  Chart: miles to three judges, by county (appendix_mer_map_county.png) ------------------------------
use "$data/counties_reach.dta", clear
gen bin = cond(reach <= 50, 1, cond(reach <= 150, 2, 3))
forvalues b = 1/3 {
    quietly count if bin == `b'
    local pb`b' = round(100 * r(N) / _N)
}
append using "$data/outline.dta"
albers x y lon lat
sort segment order
twoway (scatter y x if bin == 1, msymbol(o) msize(vsmall) mcolor("$GREEN") mlwidth(none))      ///
       (scatter y x if bin == 2, msymbol(o) msize(vsmall) mcolor("$SAND") mlwidth(none))       ///
       (scatter y x if bin == 3, msymbol(o) msize(vsmall) mcolor("$TERRA") mlwidth(none))      ///
       (line y x if !missing(segment), cmissing(n) lcolor("$BORDER") lwidth(vthin)),            ///
    aspectratio(0.45) yscale(off range(-0.21 0.25)) xscale(off range(-0.38 0.62)) ylabel(none) xlabel(none) ytitle("") xtitle("") ///
    text(0.20 0.40 "{bf:within 50 miles}" "{it:`pb1'% of counties}", color("$GREEN") place(e) size(small) justification(left)) ///
    text(0.12 0.40 "{bf:50-150 miles}" "{it:`pb2'% of counties}", color("$GOLD") place(e) size(small) justification(left)) ///
    text(0.04 0.40 "{bf:over 150 miles}" "{it:`pb3'% of counties}", color("$TERRA") place(e) size(small) justification(left)) ///
    text(-0.06 0.40 "{it:Counties aren't riders: most riders}" "{it:likely live near the cities that host shows.}", color("$GREY") place(e) size(vsmall) justification(left)) ///
    title(`"{fontface "Lora":Is there an MER desert near you?}"', size(vlarge)                ///
          color("$INK") pos(11) justification(left) span)                                   ///
    subtitle("Every county in the lower 48, colored by how far you'd drive to ride under 3 different judges in a season", ///
          size(medium) color("$GREY") pos(11) justification(left) span)                     ///
    note("Third Level shown; Second and Fourth look alike. A panel counts as reaching it (2 scores do). Dot = county center; straight-line miles." "$SRC", ///
          size(vsmall) color("$GREY") pos(7) span)                                         ///
    caption(`"{fontface "Lora":In town, three judges are close. In the rural West and Plains, they're a road trip.}"', ///
          size(medium) color("$TERRA") pos(7) span)                                        ///
    $GFRAME xsize(12.8) ysize(7.2)
quietly graph export "$figs/appendix_mer_map_county.png", replace width(1920)

/******************************************************************************
  G  WHAT DOES AN MER COST WHERE YOU LIVE?  (post section 4, 4_mer_cost.png)
******************************************************************************/
* For every county: send a rider to the nearest show weekends, in order of
* distance, until they have (a) enough weekends for their MER rides and (b) 3
* different judges at Third Level, or a panel. Then add up entries and travel.
*   rides needed  6 for a typical pair, 14 for a harder horse (TB/QH), from the
*                 warmblood post; 2 MER tests a show, 1.19 shows a weekend trip
*   weekends      at least ceil(rides / 2 / 1.19): 3 (typical) or 6 (harder)
*   entries       max(rides / 2, weekends x 1.19) shows x the average fee of
*                 the weekends used (each at its USDF region's fee, 1.10;
*                 $434 if the region is unknown)
*   travel        S.1's cost per weekend, summed over the weekends used
* Weekends with no posted results: judges unknown, so each counts as one new
* judge. Ties (same town, several weekends) go to the earlier weekend.
* Expect (3,107 counties), typical rider, one level: median $2,670 (entries
*   $1,390, travel $1,210); 10th-90th percentile $1,560-3,860; an extra weekend
*   just to find a third judge in 4.9% of counties. Harder horse: median $5,620.
*   Three levels, typical rider: about $8,000 (3 x median).
*   Typical county by state (typical / harder): NJ 1,520 / 3,050; FL 1,680 / 3,390;
*   CA 1,800 / 3,600; TX 2,780 / 5,760; CO 3,630 / 7,420; KS 3,240 / 6,560;
*   MT 3,610 / 7,970; ND 4,600 / 9,400
global RIDES_TYP  = 6
global RIDES_HARD = 14
global SPW        = 1.19
global FEE        = 434

use "$data/events.dta", clear
drop if inlist(state, "AK", "HI")
merge 1:1 event using "$data/covered.dta", nogen keep(master match)
replace covered = 0 if missing(covered)
merge m:1 region using "$data/region_fees.dta", keep(master match) nogen keepusing(rfee)
gen double efee = cond(missing(rfee), $FEE, rfee)     // each show at its region's fees
keep event lat lon covered efee
rename (lat lon) (elat elon)
tempfile gev
quietly save `gev'
* judges at Third Level per weekend, plus one placeholder judge per unseen weekend
use "$data/mer_season.dta", clear
keep if level == "third"
keep event j?
gen long r = _n
reshape long j, i(r) j(slot)
drop if j == ""
bysort event j: keep if _n == 1
keep event j
tempfile gj
quietly save `gj'
use `gev', clear
keep if !covered
gen j = "unseen_" + string(event)
keep event j
append using `gj'
quietly save `gj', replace
* weekends with a Third Level panel
use "$data/event_level.dta", clear
keep if level == "third" & panel == 1
keep event
gen byte gpanel = 1
tempfile gpl
quietly save `gpl'

* county x weekend, ranked by distance
use "$data/counties.dta", clear
cross using `gev'
gen double miles = 3958.8 * 2 * asin(sqrt( sin((elat - lat) * _pi / 360)^2 +           ///
    cos(lat * _pi / 180) * cos(elat * _pi / 180) * sin((elon - lon) * _pi / 360)^2 ))
gen double cost = 2 * miles * $PERMILE + cond(miles > $HOTELMI, $HOTEL, 0)
sort cid miles event
by cid: gen int k = _n
by cid: gen double cumcost = sum(cost)
by cid: gen double cumfee  = sum(efee)
keep cid state event k cumcost cumfee
tempfile gp
quietly save `gp'
* rank at which the 3rd different judge first shows up
joinby event using `gj'
collapse (min) k, by(cid j)
sort cid k j
by cid: gen int k3 = k[3]
by cid: keep if _n == 1
keep cid k3
tempfile g3
quietly save `g3'
* rank of the first panel weekend
use `gp', clear
merge m:1 event using `gpl', keep(master match) nogen
gen int kp = k if gpanel == 1
collapse (min) kpan = kp, by(cid state)
merge 1:1 cid using `g3', nogen
gen int kjudge = min(k3, kpan)
tempfile gk
quietly save `gk'
use `gp', clear
keep cid k cumcost cumfee
tempfile gc
quietly save `gc'

use `gk', clear
foreach s in typ hard {
    local R = cond("`s'" == "typ", $RIDES_TYP, $RIDES_HARD)
    gen int k = max(ceil(`R' / 2 / $SPW), kjudge)
    gen byte extra_`s' = k > ceil(`R' / 2 / $SPW)
    merge 1:1 cid k using `gc', keep(master match) nogen
    rename (k cumcost cumfee) (wk_`s' travel_`s' cumfee_`s')
    gen double fees_`s'  = max(`R' / 2, wk_`s' * $SPW) * cumfee_`s' / wk_`s'
    gen double total_`s' = fees_`s' + travel_`s'
}
quietly save "$data/counties_mercost.dta", replace
summarize total_typ fees_typ travel_typ total_hard, detail
summarize extra_typ
_pctile total_typ, p(10 90)
display as result "10th / 90th percentile: " %6.0f r(r1) "  " %6.0f r(r2)
quietly summarize total_typ, detail
display as result "three levels, typical rider: " %7.0f 3 * r(p50)
preserve
    collapse (median) fees_typ travel_typ total_typ total_hard, by(state)
    format fees_typ travel_typ total_typ total_hard %7.0f
    list if inlist(state, "NJ", "FL", "CA", "TX", "CO", "KS", "MT", "ND"), noobs clean
restore

* ---- G.2  Chart: what does an MER cost where you live? (2_mer_cost.png) ---------
* All 48 states and DC, cheapest first. Entries = the state's median entries;
* travel = median total minus that (so the bar adds up to the median total).
* Text sizes are one step smaller than the 7.2-inch-tall charts: Stata scales
* text with the graph, and this one is 17 inches tall.
* Expect: DC 1,460, NJ 1,520 ... SD 4,050, NM 4,290, ND 4,600
local D = char(36)
collapse (median) fees_typ total_typ total_hard, by(state)
gsort -total_typ state
gen y = _n
gen zero = 0
gen xl = total_typ + 60
gen xh = 6350
gen lab  = "`D'" + string(round(total_typ, 10), "%9.0fc")
gen labh = "`D'" + string(round(total_hard, 10), "%9.0fc")
gen str20 name = state
foreach p in "AL Alabama" "AZ Arizona" "AR Arkansas" "CA California" "CO Colorado" "CT Connecticut" ///
    "DE Delaware" "DC Washington DC" "FL Florida" "GA Georgia" "ID Idaho" "IL Illinois" "IN Indiana" ///
    "IA Iowa" "KS Kansas" "KY Kentucky" "LA Louisiana" "ME Maine" "MD Maryland" "MA Massachusetts"   ///
    "MI Michigan" "MN Minnesota" "MS Mississippi" "MO Missouri" "MT Montana" "NE Nebraska" "NV Nevada" ///
    "NH New Hampshire" "NJ New Jersey" "NM New Mexico" "NY New York" "NC North Carolina"             ///
    "ND North Dakota" "OH Ohio" "OK Oklahoma" "OR Oregon" "PA Pennsylvania" "RI Rhode Island"        ///
    "SC South Carolina" "SD South Dakota" "TN Tennessee" "TX Texas" "UT Utah" "VT Vermont"           ///
    "VA Virginia" "WA Washington" "WV West Virginia" "WI Wisconsin" "WY Wyoming" {
    replace name = substr("`p'", 4, .) if state == substr("`p'", 1, 2)
}
list state fees_typ total_typ total_hard, noobs clean
local yl
forvalues i = 1/`=_N' {
    local yl `yl' `=y[`i']' "`=name[`i']'"
}
local ytop = _N + 1.3
twoway (rbar zero fees_typ y, horizontal barwidth(0.66) fcolor("$TERRA") lwidth(none))         ///
       (rbar fees_typ total_typ y, horizontal barwidth(0.66) fcolor("$SAND") lwidth(none))     ///
       (scatter y xl, msymbol(none) mlabel(lab) mlabpos(3) mlabgap(0) mlabcolor("$INK") mlabsize(tiny)) ///
       (scatter y xh, msymbol(none) mlabel(labh) mlabpos(9) mlabgap(0) mlabcolor("$GREY") mlabsize(tiny)), ///
    text(1 `=fees_typ[1]/2' "entries", color(white) size(tiny))                             ///
    text(1 `=fees_typ[1]+(total_typ[1]-fees_typ[1])/2' "travel", color("$INK") size(tiny))  ///
    text(`ytop' 6350 "{it:harder horse (about 14 rides)}", place(w) color("$GREY") size(tiny)) ///
    ylabel(`yl', angle(0) noticks nogrid labcolor("$INK") labsize(tiny)) yscale(range(0.4 `=_N+1.8') lcolor(none)) ytitle("") ///
    xlabel(none) xscale(range(0 6600) off) xtitle("")                                           ///
    title(`"{fontface "Lora":What does an MER cost where you live?}"', size(large)           ///
          color("$INK") pos(11) justification(left) span)                                    ///
    subtitle("Entries and travel to earn one MER (one level), typical county in each state",  ///
          size(small) color("$GREY") pos(11) justification(left) span)                      ///
    note("Typical rider: about 6 MER rides, 3 show weekends (1.2 shows each), at the nearest shows that add up to 3 different judges or a panel." ///
         "Entries at the typical fees in each show's USDF region (`D'350-600 a show, from 2025-26 prize lists; a guess where shows are few)." ///
         "Travel `D'1 a mile round trip, plus `D'300 hotel over 75 miles. Median county in each state. Recognized open shows, Oct 2025-Sep 2026." ///
         "New Hampshire and Kentucky: the typical county needs a 4th weekend to find a third judge.", ///
          size(tiny) color("$GREY") pos(7) span)                                          ///
    caption(`"{fontface "Lora":Entries differ a little by region. The drive is what turns a `D'1,500 MER into a `D'4,600 one.}"', ///
          size(small) color("$TERRA") pos(7) span)                                         ///
    $GFRAME xsize(12.8) ysize(17)
quietly graph export "$figs/2_mer_cost.png", replace width(1920)


/******************************************************************************
  H  WEIGHTING COUNTIES BY HORSES AND BY PEOPLE
******************************************************************************/
* Counties treat an empty ranch county like a suburb. Here each county is
* weighted by its horses (2022 USDA Census of Agriculture, horses and ponies on
* farms; the 39 suppressed "(D)" counties get their state's median) or by its
* people. Counties are matched by state and name (accents and "County",
* "Parish" etc. dropped; Saint -> St).
* Expect: horses in counties with 4+ show weekends within 100 miles 56%, none
*   25%; people 78% / 9%. One MER, typical rider: horse-weighted median about
*   $2,270 (harder horse $5,110); median travel share about 0.32. Texas about
*   270,000 horses.
capture program drop ckey
program define ckey
    args newvar oldvar
    gen `newvar' = ustrlower(ustrregexra(ustrnormalize(`oldvar', "nfd"), "\p{M}", ""))
    replace `newvar' = ustrregexra(`newvar', "\b(county|parish|borough|census area|municipality)\b", "")
    replace `newvar' = subinstr(`newvar', "saint", "st", .)
    replace `newvar' = subinstr(`newvar', "st.", "st", .)
    replace `newvar' = ustrregexra(`newvar', "[^a-z]", "")
end
* state names -> postal codes
clear
input str20 sname str2 state
"alabama" "AL"
"arizona" "AZ"
"arkansas" "AR"
"california" "CA"
"colorado" "CO"
"connecticut" "CT"
"delaware" "DE"
"district of columbia" "DC"
"florida" "FL"
"georgia" "GA"
"idaho" "ID"
"illinois" "IL"
"indiana" "IN"
"iowa" "IA"
"kansas" "KS"
"kentucky" "KY"
"louisiana" "LA"
"maine" "ME"
"maryland" "MD"
"massachusetts" "MA"
"michigan" "MI"
"minnesota" "MN"
"mississippi" "MS"
"missouri" "MO"
"montana" "MT"
"nebraska" "NE"
"nevada" "NV"
"new hampshire" "NH"
"new jersey" "NJ"
"new mexico" "NM"
"new york" "NY"
"north carolina" "NC"
"north dakota" "ND"
"ohio" "OH"
"oklahoma" "OK"
"oregon" "OR"
"pennsylvania" "PA"
"rhode island" "RI"
"south carolina" "SC"
"south dakota" "SD"
"tennessee" "TN"
"texas" "TX"
"utah" "UT"
"vermont" "VT"
"virginia" "VA"
"washington" "WA"
"west virginia" "WV"
"wisconsin" "WI"
"wyoming" "WY"
end
tempfile stnames
quietly save `stnames'

* horses
import delimited using "$raw/xwalks/`horses_file'", clear varnames(1) stringcols(_all) encoding(utf-8) bindquote(strict)
gen sname = ustrlower(state)
drop state
merge m:1 sname using `stnames', keep(match) nogen
gen double horses = real(subinstr(value, ",", "", .))
bysort state: egen double hmed = median(horses)
replace horses = hmed if missing(horses)
ckey k county
collapse (sum) horses, by(state k)
tempfile hk
quietly save `hk'
* people
import delimited using "$raw/xwalks/`pop_file'", clear varnames(1) encoding(utf-8) bindquote(strict)
gen sname = ustrlower(stname)
merge m:1 sname using `stnames', keep(match) nogen
ckey k ctyname
collapse (sum) people = tot_pop, by(state k)
tempfile pk
quietly save `pk'

use "$data/counties_show.dta", clear
ckey k county
merge m:1 state k using `hk', keep(master match) nogen
merge m:1 state k using `pk', keep(master match) nogen
replace horses = 0 if missing(horses)
replace people = 0 if missing(people)
merge 1:1 cid using "$data/counties_mercost.dta", nogen keepusing(total_typ total_hard travel_typ)
quietly save "$data/counties_weighted.dta", replace
count if horses > 0
gen byte none100 = w100 == 0
gen byte four100 = w100 >= 4
gen double tshare = travel_typ / total_typ
foreach wt in horses people {
    display as result _n "---- weighted by `wt' ----"
    summarize none100 four100 [aw = `wt']
    _pctile total_typ [aw = `wt'], p(50)
    display as result "median MER cost, typical rider: " %6.0f r(r1)
    _pctile total_hard [aw = `wt'], p(50)
    display as result "median MER cost, harder horse:  " %6.0f r(r1)
    _pctile tshare [aw = `wt'], p(50)
    display as result "median travel share: " %4.2f r(r1)
}
preserve
    collapse (sum) horses, by(state)
    gsort -horses
    list in 1/6, noobs clean
restore


/******************************************************************************
  D  IS IT GETTING WORSE? SHOWS OVER TIME, 2013-2026
******************************************************************************/
* Show locations only (judges need results, which are thin before ~2021).
* Per year: competitions, towns hosting them, and how far the typical county
* is from its nearest show. The list changes in 2025 (competition list -> competition calendar).
* Expect: competitions about 690-730 a year (2020: 390); towns 188 (2013),
*   185-194 in 2013-2019, 166-175 in 2021-2026 (166 in 2026); median county
*   about 67-72 miles every year but 2020 (88); counties with no show within
*   100 miles 29% (2013) to 32% (2026), 44% in 2020

use "$data/comps_over_time.dta", clear
gen double tla = round(lat, 0.01)
gen double tlo = round(lon, 0.01)
egen town = group(tla tlo)
bysort yr town: gen byte newtown = _n == 1
preserve
    collapse (count) comps = lat (sum) towns = newtown, by(yr)
    tempfile cnt
    quietly save `cnt'
restore
keep if newtown
keep yr lat lon
rename (lat lon) (tlat tlon)
tempfile tw
quietly save `tw'
use "$data/counties.dta", clear
cross using `tw'
gen double miles = 3958.8 * 2 * asin(sqrt( sin((tlat - lat) * _pi / 360)^2 +           ///
    cos(lat * _pi / 180) * cos(tlat * _pi / 180) * sin((tlon - lon) * _pi / 360)^2 ))
collapse (min) near = miles, by(yr cid)
gen byte over100 = near > 100
collapse (median) county_median_mi = near (mean) over100, by(yr)
merge 1:1 yr using `cnt', nogen
format county_median_mi %4.0f
format over100 %4.2f
list yr comps towns county_median_mi over100, noobs clean

* ---- D.2  Chart: is the desert growing? (3_over_time.png) ----------------------
gen pct100 = 100 * over100
quietly summarize towns if yr == 2013
local t13 = r(mean)
quietly summarize towns if yr == 2026
local t26 = r(mean)
quietly summarize pct100 if yr == 2013
local p13 = round(r(mean))
quietly summarize pct100 if yr == 2026
local p26 = round(r(mean))
twoway (connected towns yr if yr != 2020, lcolor("$GREEN") mcolor("$GREEN") lwidth(thick) msize(small)) ///
       (scatter towns yr if yr == 2020, msymbol(Oh) mcolor("$GREEN")),                              ///
    xline(2024.5, lpattern(dot) lcolor("$RULE"))                                                    ///
    text(`=`t13'+10' 2013 "`t13'", color("$GREEN") size(medium))                                   ///
    text(`=`t26'+10' 2026 "`t26'", color("$GREEN") size(medium))                                   ///
    text(109 2020.3 "{it:2020 (COVID)}", place(e) color("$GREY") size(small))                       ///
    ylabel(0(50)200, angle(0) grid glcolor("$GRID") labcolor("$GREY") noticks) yscale(lcolor(none)) ytitle("") ///
    xlabel(2013 2016 2019 2022 2026, labcolor("$GREY") noticks) xscale(lcolor("$RULE")) xtitle("")  ///
    title("{bf:Towns hosting at least one show}", size(medium) color("$INK") pos(11) justification(left)) ///
    $GFRAME name(g1, replace) nodraw
twoway (connected pct100 yr if yr != 2020, lcolor("$TERRA") mcolor("$TERRA") lwidth(thick) msize(small)) ///
       (scatter pct100 yr if yr == 2020, msymbol(Oh) mcolor("$TERRA")),                             ///
    xline(2024.5, lpattern(dot) lcolor("$RULE"))                                                    ///
    text(`=`p13'+3' 2013 "`p13'%", color("$TERRA") size(medium))                                   ///
    text(`=`p26'+3' 2026 "`p26'%", color("$TERRA") size(medium))                                   ///
    text(44 2020.3 "{it:2020 (COVID)}", place(e) color("$GREY") size(small))                        ///
    ylabel(0 "0%" 10 "10%" 20 "20%" 30 "30%" 40 "40%", angle(0) grid glcolor("$GRID") labcolor("$GREY") noticks) ///
    yscale(range(0 45) lcolor(none)) ytitle("")                                                     ///
    xlabel(2013 2016 2019 2022 2026, labcolor("$GREY") noticks) xscale(lcolor("$RULE")) xtitle("")  ///
    title("{bf:Counties with no show within 100 miles}", size(medium) color("$INK") pos(11) justification(left)) ///
    $GFRAME name(g2, replace) nodraw
graph combine g1 g2, rows(1)                                                                        ///
    title(`"{fontface "Lora":Is the desert growing?}"', size(vlarge) color("$INK") pos(11) justification(left) span) ///
    subtitle("Recognized shows in the lower 48, 2013-2026", size(medium) color("$GREY") pos(11) justification(left) span) ///
    note("2013-2024: competition list; 2025-26: competition calendar (dotted line), so read the last step with care. Breed-restricted and cancelled shows left out.", ///
         size(vsmall) color("$GREY") pos(7) span)                                                  ///
    caption(`"{fontface "Lora":Same number of shows, held in fewer places. The rural gap was always there.}"', ///
         size(medium) color("$TERRA") pos(7) span)                                                 ///
    graphregion(color("$BG")) xsize(12.8) ysize(7.2)
quietly graph export "$figs/3_over_time.png", replace width(1920)

* the states that lost the most (towns hosting shows)
use "$data/comps_over_time.dta", clear
gen double tla = round(lat, 0.01)
gen double tlo = round(lon, 0.01)
bysort state yr tla tlo: keep if _n == 1
collapse (count) towns = lat, by(state yr)
list if inlist(state, "MT", "KS", "NE", "WY", "NM", "VT"), noobs sepby(state)


/******************************************************************************
  E  WHERE DO RIDERS LIVE? (not in the post)
******************************************************************************/
* The only rider locations in the data are states (rider awards since
* 2017, as a stand-in for where competitive riders live). Two bounds:
*   worst case: riders spread evenly over their state's counties
*   best case:  riders live in the towns that host shows (C.2)
* Expect (Third Level): worst case 11% of riders are 150+ miles from three
*   judges, 50% 50-150, 39% within 50; only about 1% of riders live in the
*   five states where the typical county is 150+ miles out (MT ND SD NM WY)

use "$data/counties_reach.dta", clear
gen byte far  = reach > 150
gen byte mid  = reach > 50 & reach <= 150
gen byte near = reach <= 50
collapse (mean) far mid near (median) med = reach, by(state)
merge 1:1 state using "$data/awards_state.dta", keep(master match) nogen
replace awards = 0 if missing(awards)
quietly summarize awards
local tot = r(sum)
foreach v in far mid near {
    gen double w_`v' = `v' * awards
    quietly summarize w_`v'
    display as result "riders `v' (worst case): " %4.3f r(sum) / `tot'
}
quietly summarize awards if med > 150
display as result "share of riders in states where the typical county is 150+ miles out: " %4.3f r(sum) / `tot'
gsort -far
format far mid near %4.2f
format med %4.0f
list state far med awards in 1/15, noobs clean

/******************************************************************************
  F  BREED SHOWS ADDED BACK (not in the post)
******************************************************************************/
* S.1 again, with breed-restricted shows added back (events_breed.dta).
* Expect: 538 show weekends (497 without; 530 vs 489 in the lower 48);
*   counties with 4+ show weekends within 100 miles 49% (47%); within 50 miles of a show
*   35% (33%); over 150 miles 13.5% (14.5%); travel for a 4-show season,
*   median county, about $1,570 ($1,770)
* The MER line of the appendix table (19% vs 20%) needs a full rerun with
* global BREED = 1 (see C.4).
showdesert "$data/events_breed.dta" "$data/counties_show_breed.dta"
use "$data/counties_show_breed.dta", clear
foreach c in "w100 >= 4" "near <= 50" "near > 150" {
    quietly count if `c'
    display as result "with breed shows, `c': " %5.3f r(N) / _N
}
summarize cost4, detail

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
