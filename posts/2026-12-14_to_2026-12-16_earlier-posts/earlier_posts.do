/******************************************************************************
  DATA DRIVEN DRESSAGE: MEDALIST POSTS (REPLICATION FILE)

  Reproduces the numbers in these posts:
      G  Part 1: The new MER rule: how high is the bar? The data on judges
      A  Looking at the median scores of AA, juniors and open riders
      B  Are amateur scores really lower than open?
      C  When do riders move up? Do they go back?
      D  The MER's non-warmblood tax: does your horse's breed matter?
      E  Parts 2-4: How many gold, silver and bronze medalists meet the MER?
      F  Part 5: Amateurs vs. open riders

  HOW TO RUN
      Set global root below. The file reads three prepared datasets from
      root/data and writes its log to root/data/output.

  ONE-TIME SETUP
      ssc install ftools
      ssc install reghdfe
      ssc install estout

  DATA (in root/data)
    medalist_tests.dta  one row per test ridden by a 2019-2026 medalist
      rider_id     rider identifier            medal       highest medal
      medal_date   date of that medal          day, yr     show date, year
      row          original row order (breaks ties on the same day)
      lev, levnum  level (1 Training ... 9 Grand Prix); merlev = level for
                   the MER (Junior = Third, Young Rider = Fourth)
      test, tst    test name (tst lowercase); freestyle = freestyle test
      sc           score (%)                   mer_ok      test counts for MER
      horse, hkey  horse name, simplified name for matching
      judge_names  judge(s); n_judges = number of judges on the panel
      show_name    competition
      st           rider type at the test (A/J/O), first class-name rule
      last_jr2, to_open2  last junior-only day, first open-only day (st2 rule)
      breed, bgrp, breed_match  breed, breed group, match status
    judge_list.dta   judge, license (r, R or S)
    judge_scores.dta judges' own rides: judge, license, row, day, yr, comp,
                     levnum, lev, test, ok (counts for MER), sc,
                     judge_names, jstr, n_judges, jname

  Scores are in percentage points (62% vs. 63% = 1 point).
  Each section lists the numbers it should reproduce ("Expect:").
******************************************************************************/

clear all
set more off

* >>> CHANGE THIS LINE to your own folder <<<
global root  "."
global data  "$root/data"
global out   "$root/data/output"
capture mkdir "$out"

/******************************************************************************
  PART 2  ANALYSIS
******************************************************************************/

capture log close
log using "$out/medalists.log", replace text



/******************************************************************************
  A  MEDIAN SCORES OF AA, JUNIORS AND OPEN RIDERS
******************************************************************************/

* Rider type is set at the time of each test, using the class-name rule
* (st2): junior up to the rider's last junior/young rider class,
* open from their switch to Open-only classes, adult amateur otherwise.
* (This post used st2; the regression and breed posts use st.)


* ---- A.0  Sample -----------------------------------------------------------------
* Standard tests (no freestyles), Training to Grand Prix, scores 30-90%.
* Expect: 415,816 tests: AA 213,385, junior 112,889, open 89,542

use "$data/medalist_tests.dta", clear
keep if !missing(levnum, day) & inrange(sc, 30, 90) & !freestyle
replace st = cond(!missing(last_jr2) & day <= last_jr2, "J",                    ///
             cond(!missing(to_open2) & day >= to_open2, "O", "A"))
count
tab st


* ---- A.1  Median score by level ---------------------------------------------------
* Expect (AA / junior / open), as in the post's median chart:
*   Training 64.5 / 65.5 / 67.2      First 63.7 / 64.9 / 66.1
*   Second   62.1 / 63.3 / 64.0      Third 61.5 / 63.3 / 63.2
*   Fourth   61.6 / 63.6 / 63.2      PSG   60.9 / 63.7 / 63.2
*   Inter I  62.6 / 64.6 / 64.1      Inter II 62.1 / 63.7 / 63.7
*   Grand Prix 60.7 / 63.1 / 62.2

foreach s in A J O {
    display as text _n "Rider type `s' (A = AA, J = junior, O = open)"
    tabstat sc if st == "`s'", by(levnum) stat(median n) format(%5.1f) nototal
}


* ---- A.2  How much the groups overlap ----------------------------------------
* Share of all tests at 63%+ and under 60%.
* Expect: 63%+  AA 46%, junior 61%, open 61%
*         <60%  AA 29%, junior 19%, open 18%

gen byte at63   = sc >= 63
gen byte under60 = sc < 60
tabstat at63 under60, by(st) stat(mean) format(%5.3f)
* Dotted lines on the chart: median of all tests. Expect AA 62.5, junior 64.3, open 64.3
tabstat sc, by(st) stat(median n) format(%5.1f)


* ---- A.3  A random AA test vs. a random open test ---------------------------
* How often the AA test scores higher, from the ranks of all AA and open
* tests (ties count as half).
* Expect: about 4 in 10 (39.3 out of 100)

preserve
    keep if inlist(st, "A", "O")
    egen double rk = rank(sc)
    quietly count if st == "A"
    local nA = r(N)
    quietly count if st == "O"
    local nO = r(N)
    quietly summarize rk if st == "A"
    local U = r(sum) - `nA' * (`nA' + 1) / 2
    display as result "AA test higher: " %4.1f 100 * `U' / (`nA' * `nO') " times out of 100"
restore


* ---- A.4  Scores rise the longer riders stay at a level ----------------------
* Second to Fourth, same rider + same horse + same level. Average of the
* first 3 months vs. later windows (2+ tests in each). Rider type is the
* one at the pair's first test.
* Expect (AA): +0.5 at 6-12 months (2,693 pairs), +0.8 at 1-2 years
*              (2,465), +1.3 at 2-4 years (1,144)
*        Junior: +0.65, +1.04, +1.58    Open: +0.74, +0.86, +0.99
*        3-6 months (median post chart 3): AA +0.08 (2,413 pairs), junior +0.16 (1,345),
*        open +0.08 (789)

keep if inrange(levnum, 3, 5) & hkey != ""
egen long pair = group(rider_id hkey levnum)
sort pair day row
by pair: gen double months = (day - day[1]) / 30.44
by pair: gen st0 = st[1]

tempfile base
quietly save `base'

foreach w in "3 6" "6 12" "12 24" "24 48" {
    local lo : word 1 of `w'
    local hi : word 2 of `w'
    use `base', clear
    gen byte win = cond(months < 3, 0, cond(months >= `lo' & months < `hi', 1, .))
    drop if missing(win)
    collapse (mean) m = sc (count) n = sc, by(pair win st0)
    keep if n >= 2
    drop n
    reshape wide m, i(pair st0) j(win)
    keep if !missing(m0, m1)
    gen double gain = m1 - m0
    display as text _n "Months `lo'-`hi':"
    tabstat gain, by(st0) stat(mean n) format(%5.2f)
}


/******************************************************************************
  B  ARE AMATEUR SCORES REALLY LOWER THAN OPEN?
******************************************************************************/

* Each rider's tests are grouped together (standard errors clustered by rider).


* ---- B.0  Sample -----------------------------------------------------------------
* Expect: 415,816 tests

use "$data/medalist_tests.dta", clear
keep if !missing(levnum, day) & inrange(sc, 30, 90) & !freestyle
egen long rid = group(rider_id)
gen byte aa   = st == "A"
gen byte jr   = st == "J"
gen byte open = st == "O"
label variable aa "AA"
label variable jr "Jr/YR"
label variable open "Open"
count


* ---- B.1  One regression per level --------------------------------------------
* Score on AA and junior (open = 0), same year. Open is the reference group.
* Tables show p-values in parentheses.
* Expect (AA vs open, p):
*   Training -1.54 (<.001)   First -1.54 (<.001)   Second -1.25 (<.001)
*   Third    -1.40 (<.001)   Fourth -1.29 (<.001)  PSG    -1.76 (<.001)
*   Inter I  -1.22 (<.001)   Inter II -1.31 (<.001) Grand Prix -0.91 (.006)
* Expect (junior vs open):
*   Training -0.78  First -0.40  Second +0.04 (not significant)  Third +0.39
*   Fourth +0.81  PSG +1.00  Inter I +0.61  Inter II +0.79  Grand Prix +2.37

eststo clear
forvalues L = 1/9 {
    quietly eststo lev`L': reghdfe sc aa jr if levnum == `L', ///
        absorb(yr) vce(cluster rid)
}
esttab lev1 lev2 lev3 lev4 lev5, b(2) p(3) star(* .05 ** .01 *** .001) ///
    keep(aa jr) label mtitles("Training" "First" "Second" "Third" "Fourth")
esttab lev6 lev7 lev8 lev9, b(2) p(3) star(* .05 ** .01 *** .001)       ///
    keep(aa jr) label mtitles("PSG" "Inter I" "Inter II" "Grand Prix")


* ---- B.2  All levels together ---------------------------------------------------
* Same comparison, also comparing within each level.
* Expect: AA -1.41 (p<.001); junior +0.10 (p=.42, not significant)

reghdfe sc aa jr, absorb(levnum yr) vce(cluster rid)


* ---- B.3  Same rider ------------------------------------------------------------
* Compares each rider with themselves (rider fixed effect), so only riders
* who rode as both AA and open (or junior) count. AA is the reference here.
* Expect: open -0.20 (the same rider did not score higher after switching
*         to open); junior -0.37

reghdfe sc open jr, absorb(levnum yr rid) vce(cluster rid)


/******************************************************************************
  C  MOVING UP AND GOING BACK
******************************************************************************/

* A "step" is a rider's first test at a level (e.g. Third) after riding the
* level below (Second). "Before" = tests at the lower level before that day;
* "went back" = any test at the lower level after that day.
* Rider type is the one on the day they moved up (st2).


* ---- C.0  Sample and one row per rider per step up -------------------------------
* Standard tests (no freestyles), Training to Grand Prix, with a score.

use "$data/medalist_tests.dta", clear
keep if !missing(levnum, day, sc) & !freestyle
* when did the rider first show each horse (any level)?
bysort rider_id hkey: egen double horse_first = min(day)
tempfile R
quietly save "`R'"

* first day at each level -> the step up from the level below
collapse (min) f = day (max) last_jr2 to_open2, by(rider_id levnum)
gen byte lo = levnum - 1
drop if lo < 1
keep rider_id lo f last_jr2 to_open2
tempfile S
quietly save "`S'"

* tests at the lower level, with the day the rider moved up
use "`R'", clear
gen byte lo = levnum
merge m:1 rider_id lo using "`S'", keep(match) nogen
gen byte before   = day < f
gen byte after    = day > f
gen byte b63      = before & sc >= 63
gen byte back_old = after & horse_first <= f
gen byte back_new = after & horse_first >  f

* median of the last two tests before moving up (= their average)
bysort rider_id lo before (day row): gen int from_end = _N - _n + 1
gen double last2 = sc if before & from_end <= 2

collapse (sum) n_before = before n63 = b63 (max) back = after b_old = back_old ///
    b_new = back_new (mean) last2 (first) f last_jr2 to_open2, by(rider_id lo)
keep if n_before >= 1
label values lo levnum

* rider type on the day they moved up
gen type = cond(!missing(last_jr2) & f <= last_jr2, "Junior",        ///
           cond(!missing(to_open2) & f >= to_open2, "Open", "AA"))

tempfile steps
quietly save "`steps'"

* Expect riders per step:
*   Training 2,356  First 3,946  Second 4,083  Third 3,277  Fourth 2,451
*   PSG 1,538  Inter I 569  Inter II 426   (labelled by the level they left)
tab lo


* ---- C.1  Scores before moving up -----------------------------------------------
* Median of the last two tests at the lower level; share of riders in each band;
* share who never scored 63% at that level before moving up.
* Expect (from Second up): typical median about 62.5%; about 1 in 4 at 65%+;
*   a bit under half at 63%+ (Second 44, Third 46, Fourth 46, PSG 44,
*   Inter I 67, Inter II 48); about 1 in 5 never scored 63% (Second 21,
*   Third 18, Fourth 20, PSG 20, Inter I 9, Inter II 28)
*   Bands (under 60 / 60-63 / 63-65 / 65+), e.g. Second 23 / 33 / 22 / 22

gen byte band1 = last2 < 60
gen byte band2 = last2 >= 60 & last2 < 63
gen byte band3 = last2 >= 63 & last2 < 65
gen byte band4 = last2 >= 65
gen byte at63  = last2 >= 63
gen byte zero63 = n63 == 0
tabstat last2, by(lo) stat(median) format(%5.1f)
tabstat band1 band2 band3 band4 at63 zero63, by(lo) stat(mean) format(%4.2f)


* ---- C.2  Going back, and on which horse ---------------------------------------
* Expect went back: Training 73%, First 68%, Second 53%, Third 58%,
*   Fourth 52%, PSG 62%, Inter I 47%, Inter II 52%
* Among riders who went back (horse they already had / different / some of each):
*   Training 24/37/39  First 31/36/33  Second 42/33/26  Third 40/29/30
*   Fourth 46/26/28  PSG 48/18/34  Inter I 49/24/27  Inter II 69/12/19

tabstat back, by(lo) stat(mean) format(%4.2f)
gen byte same_horse = b_old & !b_new if back
gen byte diff_horse = !b_old & b_new if back
gen byte some_each  = b_old & b_new  if back
tabstat same_horse diff_horse some_each, by(lo) stat(mean) format(%4.2f)


* ---- C.3  The 63% scores (MER) before moving up, later, or never ---------------
* At the level they left (Second and up): did they have the MER in the
* 8 years before moving up? If not, did they earn it there afterwards?
* MER = two 63%+ scores on the counted tests with one from a panel,
*       or 63%+ from three different judges.
* Expect (had it / got it later / never), share of all riders who moved up:
*   Second 22/16/62  Third 31/19/50  Fourth 20/19/61  PSG 42/17/41
*   Inter I 66/9/25  Inter II 32/16/52

use "$data/medalist_tests.dta", clear
keep if mer_ok & sc >= 63 & !missing(day, merlev) & inrange(merlev, 3, 8)
gen byte lo = merlev
gen jname = ustrtrim(subinstr(judge_names, ",", "", .)) if n_judges == 1
keep rider_id lo day n_judges jname
tempfile Q
quietly save "`Q'"

use "`steps'", clear
keep if lo >= 3
keep rider_id lo f
joinby rider_id lo using "`Q'", unmatched(master)

* "had": 63%+ tests in the 8 years before moving up;  "later": after
gen byte in_had   = day < f & day >= f - 2922
gen byte in_later = day > f & !missing(day)
foreach w in had later {
    bysort rider_id lo: egen n_`w'   = total(in_`w')
    bysort rider_id lo: egen pan_`w' = max(in_`w' & n_judges >= 2)
    gen key = jname if in_`w' & n_judges == 1
    bysort rider_id lo key: gen byte first = _n == 1 & key != ""
    bysort rider_id lo: egen nj_`w' = total(first)
    drop key first
    gen byte q_`w' = (n_`w' >= 2 & pan_`w') | nj_`w' >= 3
}
bysort rider_id lo: keep if _n == 1
gen byte had   = q_had
gen byte later = !q_had & q_later
gen byte never = !q_had & !q_later
keep rider_id lo had later never
merge 1:1 rider_id lo using "`steps'", nogen
tabstat had later never if lo >= 3, by(lo) stat(mean n) format(%4.2f)
quietly save "`steps'", replace


* ---- C.4  AA vs. open vs. junior -----------------------------------------------
* Expect went back (AA / open / junior):
*   Training 67/64/83  First 63/62/81  Second 49/47/71  Third 54/49/78
*   Fourth 48/44/72  PSG 58/52/82  Inter I 44/41/64  Inter II 50/42/79
* Expect never got the 63% scores (AA / open / junior):
*   Second 66/71/43  Third 55/62/22  Fourth 66/76/29  PSG 44/48/23
*   Inter I 26/28/17  Inter II 56/56/36

foreach t in AA Open Junior {
    display as text _n "`t'"
    tabstat back if type == "`t'", by(lo) stat(mean n) format(%4.2f)
    tabstat never if type == "`t'" & lo >= 3, by(lo) stat(mean) format(%4.2f)
}


* ---- C.5  Skipping levels ---------------------------------------------------------
* Skipped = first test at the level above came before any test at this level.
* Only riders whose records show them riding below the skipped level first.
* Expect skipped (came back and rode it later):
*   First 2% (96%)  Second 9% (87%)  Third 3% (80%)  Fourth 6% (88%)
*   PSG 2% (79%)  Inter I 10% (55%)  Inter II 46% (27%)
* Expect skipped, AA / open / junior:
*   First 2/2/3  Second 7/7/14  Third 3/2/6  Fourth 5/6/10
*   PSG 2/0/4  Inter I 11/9/11  Inter II 40/51/49

use "$data/medalist_tests.dta", clear
keep if !missing(levnum, day) & !freestyle
preserve
    collapse (max) ljr = last_jr2 top = to_open2, by(rider_id)
    tempfile rtype
    quietly save "`rtype'"
restore
collapse (min) first = day, by(rider_id levnum)
reshape wide first, i(rider_id) j(levnum)
merge 1:1 rider_id using "`rtype'", nogen

forvalues L = 2/8 {
    preserve
        local up = `L' + 1
        local dn = `L' - 1
        gen double f = first`up'
        egen double below = rowmin(first1-first`dn')
        keep if !missing(f) & below < f
        gen byte skipped = missing(first`L') | first`L' > f
        gen byte rode_later = skipped & !missing(first`L') if skipped
        gen type = cond(!missing(ljr) & f <= ljr, "Junior",                  ///
                   cond(!missing(top) & f >= top, "Open", "AA"))
        display as text _n "Skipped `: label levnum `L''"
        tabstat skipped rode_later, stat(mean n) format(%4.2f)
        tabstat skipped, by(type) stat(mean n) format(%4.2f)
    restore
}


/******************************************************************************
  D  BREED
******************************************************************************/

* Breed is matched to each horse by name; horses whose name is shared by
* horses of different breeds are left unmatched (breed_match).


* ---- D.0  Sample --------------------------------------------------------------------
* Expect: about 2/3 of tests matched to one breed;
*         264,891 tests from 4,621 riders

use "$data/medalist_tests.dta", clear
keep if !missing(levnum, day) & inrange(sc, 30, 90) & !freestyle
tab breed_match

keep if breed_match == 1
egen long rid = group(rider_id)
gen byte g = .
local k = 0
foreach b in "Warmblood" "Friesian" "Iberian" "Ponies & cobs" "Other" ///
             "Arabian" "American breeds" "Thoroughbred" {
    local ++k
    replace g = `k' if bgrp == "`b'"
    label define g `k' "`b'", add
}
label values g g
count
quietly tab rid
display as result "Riders: " r(r)
tab g


* ---- D.1  How often each breed reaches 63% ----------------------------------------
* All Second-Fourth Level tests.
* Expect: warmblood 52%, Friesian 49%, ponies 46%, Iberian 44%, other 42%,
*         Arabian 33%, American breeds 31%, Thoroughbred 29%

gen byte at63 = sc >= 63
gen byte at60 = sc >= 60
tabstat at63 at60 if inrange(levnum, 3, 5), by(g) stat(mean) format(%4.2f)
tabstat sc if inrange(levnum, 3, 5), by(g) stat(median) format(%5.1f)


* ---- D.2  Median score by breed and level --------------------------------------------
* Expect (warmblood): Training 66.8, First 65.6, Second 63.6, Third 63.0,
*   Fourth 63.0, PSG 62.8, Inter I 64.0, Inter II 63.1, Grand Prix 61.9
* Expect (Thoroughbred): 64.3, 63.5, 61.6, 60.4, 60.3, 58.8, 62.4, 60.9, 59.9

forvalues b = 1/8 {
    display as text _n "`: label g `b''"
    tabstat sc if g == `b', by(levnum) stat(median n) format(%5.1f) nototal
}


* ---- D.3  Is it the horse or the rider? ----------------------------------------------
* Points vs. warmbloods at the same level, in the same year.
* (1) all riders; (2) the same rider on different breeds (rider fixed effect).
* Expect (1) / (2):
*   Thoroughbred -2.51 / -1.97      American breeds -2.29 / -1.72
*   Arabian      -2.10 / -1.61      Other           -1.43 / -0.96
*   Iberian      -1.26 / -0.87      Ponies & cobs   -1.18 / -1.36
*   Friesian     -0.83 / -0.31 (p about .05)

reghdfe sc ib1.g, absorb(levnum yr) vce(cluster rid)
reghdfe sc ib1.g, absorb(levnum yr rid) vce(cluster rid)


* ---- D.4  Do amateurs ride different breeds? -----------------------------------------
* Breed mix of each group's tests, and the AA vs. open gap before and after
* also comparing horses of the same breed group.
* Expect: about 62% warmbloods for AA and open, 60% for juniors;
*         AA gap -1.47 -> -1.45 points

tab g st, col nofreq
gen byte aa = st == "A"
gen byte jr = st == "J"
reghdfe sc aa jr, absorb(levnum yr) vce(cluster rid)
reghdfe sc aa jr, absorb(levnum yr g) vce(cluster rid)


* ---- D.5  The amateur gap by breed ---------------------------------------------------
* AA vs. open on each breed, same level and year (juniors left out).
* Expect: warmblood -1.75***, Friesian -1.81***, other -1.63***,
*   ponies -1.48***, Iberian -1.29***, American breeds -0.45 (p=.21),
*   Thoroughbred -0.40 (p=.25), Arabian -0.07 (p=.85)
* Expect (warmblood vs. all other breeds): gap smaller off warmbloods by
*   +0.51 points (p=.004)

preserve
    keep if st != "J"
    * AA / open tests on each breed (chart column). Expect warmblood 78,016 / 34,320,
    *   Friesian 4,891 / 3,166, Iberian 11,358 / 6,437, ponies 5,101 / 2,759,
    *   other 6,225 / 3,256, Arabian 9,157 / 1,344, American 6,697 / 2,430,
    *   Thoroughbred 5,064 / 1,808
    tab g aa
    forvalues b = 1/8 {
        display as text _n "`: label g `b''"
        reghdfe sc aa if g == `b', absorb(levnum yr) vce(cluster rid)
    }
    gen byte non_wb = g != 1
    gen byte aa_non_wb = aa * non_wb
    reghdfe sc aa non_wb aa_non_wb, absorb(levnum yr) vce(cluster rid)
restore


* ---- D.6  The non-warmblood tax ---------------------------------------------------
* Share of counted MER tests (Tests 2 and 3, Second-Fourth) at 63%+, and a rough
* number of rides to collect three 63% scores (3 / share). This leaves out the
* three-judges rule.
* Expect: warmblood 54% -> about 6 rides; Friesian 51% -> 6; ponies 48% -> 6;
*   Iberian 46% -> 6.5; other 45% -> 6.7; Arabian 35% -> 8.7;
*   Thoroughbred 31% -> 9.8; American breeds 29% -> 10.2

keep if mer_ok & inrange(levnum, 3, 5)
preserve
    collapse (mean) p63 = at63 (count) tests = at63, by(g)
    gen double rides = 3 / p63
    list g p63 rides tests, noobs
restore

* Counted MER tests per show (same rider, horse and level).
* Expect: about 1.45 for every breed (1.40-1.50)
gen show = show_name + "|" + string(day, "%td")
collapse (count) k = sc, by(rid horse show levnum g)
tabstat k, stat(mean n) format(%4.2f)
tabstat k, by(g) stat(mean) format(%4.2f)

/******************************************************************************
  E  PARTS 2-4: HOW MANY GOLD, SILVER AND BRONZE MEDALISTS MEET THE MER?
******************************************************************************/

* Each rider is counted once, at their highest medal: gold = gold in
* 2019-2026; silver = silver in 2019-2026 and no gold; bronze = bronze in
* 2019-2026 and no silver or gold.
* MER: 63%+ on Tests 2 and 3 (Regular at FEI levels),
* two scores with one from a panel or three different judges, a higher MER
* counts for the levels below, Junior = Third, Young Rider = Fourth.

* Helper: does a set of 63%+ counted tests make an MER?
* (two scores with one from a panel, or three different judges)
capture program drop merq
program define merq
    syntax , by(varlist) in(varname) gen(name)
    tempvar n pan key first nd
    bysort `by': egen `n'   = total(`in')
    bysort `by': egen `pan' = max(`in' & n_judges >= 2 & !missing(n_judges))
    gen `key' = jname if `in' & n_judges == 1
    bysort `by' `key': gen byte `first' = _n == 1 & `key' != ""
    bysort `by': egen `nd' = total(`first')
    gen byte `gen' = (`n' >= 2 & `pan') | `nd' >= 3
end

* Helper: the "two 60s" alternative (USDF medal rule): two 60%+ counted
* scores, from two different judges or with one from a panel
capture program drop merq60
program define merq60
    syntax , by(varlist) in(varname) gen(name)
    tempvar n pan key first nd
    bysort `by': egen `n'   = total(`in')
    bysort `by': egen `pan' = max(`in' & n_judges >= 2 & !missing(n_judges))
    gen `key' = jname if `in' & n_judges == 1
    bysort `by' `key': gen byte `first' = _n == 1 & `key' != ""
    bysort `by': egen `nd' = total(`first')
    gen byte `gen' = `n' >= 2 & (`pan' | `nd' >= 2)
end


* ---- E.0  MER data -------------------------------------------------------------------
* Second and up (Junior and Young Rider tests at Third and Fourth), with a
* score, no freestyles.
* Expect riders: gold 701, silver 1,712, bronze 2,742

use "$data/medalist_tests.dta", clear
keep if !missing(day, sc, merlev) & inrange(merlev, 3, 9) & !strpos(tst, "freestyle")
label values merlev levnum
gen jname = ustrtrim(subinstr(judge_names, ",", "", .)) if n_judges == 1
gen byte q63 = mer_ok & sc >= 63
gen byte q60 = mer_ok & sc >= 60
gen byte open = !missing(to_open2)
tempfile M
quietly save "`M'"

bysort rider_id: gen byte one = _n == 1
tab medal if one
preserve
    keep if one
    keep rider_id medal open
    tempfile riders
    quietly save "`riders'"
restore


* ---- E.1  Moving up early -------------------------------------------------------
* Riders with tests at the level below before their first test at the new
* level: did they hold the MER (the level below or higher) on that day?
* 8-year window, as in the posts: 63%+ scores from the 8 calendar years before
* the year they moved up, up to the day before (e.g. moved up June 2020 ->
* scores from Jan 1, 2012 on). Counting exactly 8 years to the day instead
* changes one rider (gold, Inter I: 331 instead of 330) and one rider (silver,
* Fourth: 1,005 instead of 1,004); no rounded percentage changes except gold
* Inter I (52% instead of 51%).
* Grand Prix step: assumes the Inter II MER is needed (Part 2, chart 1).
* Expect moved up early (riders):
*   to Third:    gold 74% (349 of 474), silver 75% (946 of 1,261), bronze 80% (1,873 of 2,348)
*   to Fourth:   gold 64% (362 of 570), silver 64% (1,004 of 1,563), bronze 74% (861 of 1,168)
*   to PSG:      gold 78% (454 of 579), silver 78% (1,215 of 1,560)
*   to Inter I:  gold 51% (330 of 641)
*   to Inter II: gold 32% (139 of 435)
*   to Grand Prix: gold 68% (254 of 373)
* Expect, didn't yet have two 60s (Part 3 chart): silver to Third 45% (572),
*   to Fourth 32% (493), to PSG 50% (774)

forvalues up = 4/9 {
    local lo = `up' - 1
    use "`M'", clear
    gen double d_up = day if merlev == `up'
    gen double d_lo = day if merlev == `lo'
    collapse (min) f = d_up flo = d_lo, by(rider_id medal)
    keep if !missing(f, flo) & flo < f
    keep rider_id medal f
    tempfile U
    quietly save "`U'"

    use "`M'", clear
    keep if q60 & merlev >= `lo'
    keep rider_id merlev day n_judges jname q63
    joinby rider_id using "`U'"
    gen byte in8   = day < f & year(day) >= year(f) - 8
    gen byte in8_63 = in8 & q63
    merq, by(rider_id merlev) in(in8_63) gen(q)
    merq60, by(rider_id merlev) in(in8) gen(q60)
    collapse (max) held = q held60 = q60, by(rider_id)
    merge 1:1 rider_id using "`U'", nogen
    replace held = 0 if missing(held)
    replace held60 = 0 if missing(held60)
    gen byte early   = !held
    gen byte early60 = !held60
    display as text _n "Moving up to `: label levnum `up''"
    tabstat early early60, by(medal) stat(mean sum n) format(%5.2f)
}


* ---- E.2  Scores below 63% and 60% since 2019 --------------------------------------
* Counted tests (Tests 2 and 3; Regular at FEI), 2019-2026.
* Expect below 63% / below 60%:
*   gold:   Second 21/6, Third 23/7, Fourth 25/9, PSG 30/10, Inter I 28/8, Inter II 45/18
*   silver: Second 39/15, Third 42/17, Fourth 48/20, PSG 67/37
*   bronze: Second 56/25, Third 63/33, Fourth 66/39

use "`M'", clear
keep if mer_ok & yr >= 2019
gen byte below63 = sc < 63
gen byte below60 = sc < 60
foreach m in Gold Silver Bronze {
    display as text _n "`m' medalists"
    tabstat below63 below60 if medal == "`m'", by(merlev) stat(mean n) format(%4.2f) nototal
}


* ---- E.3  Who could enter each level in 2028 (8-year window) ------------------------
* Only 63%+ counted tests from 2020 on. "Could enter" a level = holds the MER
* for the level below, or any higher MER.
* Expect: gold   Third 565, PSG 527, Inter II 471 (if only the Inter I MER is
*                needed for Grand Prix), Grand Prix 336 of 701
*         silver Third 1,066 (62%), PSG 829 (48%) of 1,712
*         bronze Third 946 (35%) of 2,742

use "`M'", clear
keep if q63 & yr >= 2020
merq, by(rider_id merlev) in(q63) gen(q)
collapse (max) q, by(rider_id merlev)
gen byte e_third = q & merlev >= 3
gen byte e_fourth = q & merlev >= 4
gen byte e_psg   = q & merlev >= 5
gen byte e_int2  = q & merlev >= 7
gen byte e_gp    = q & merlev >= 8
collapse (max) e_*, by(rider_id)
merge 1:1 rider_id using "`riders'", nogen
foreach v of varlist e_* {
    replace `v' = 0 if missing(`v')
}
tempfile elig
quietly save "`elig'"
tabstat e_third e_psg e_int2 e_gp, by(medal) stat(sum mean n) format(%6.2f)
* Fourth Level (Part 3 chart): expect silver 1,005 (59%)
tabstat e_fourth if medal == "Silver", stat(sum mean n) format(%6.2f)

* Same, counting all their scores (any year), for the "all their scores" bars.
* Expect gold: Third 674, PSG 640, Inter II 572 (if the Inter I MER is enough
*   for Grand Prix, 82%), Grand Prix 372 (Inter II MER needed, 53%) of 701
preserve
    use "`M'", clear
    keep if q63
    merq, by(rider_id merlev) in(q63) gen(q)
    collapse (max) q, by(rider_id merlev)
    gen byte a_third = q & merlev >= 3
    gen byte a_fourth = q & merlev >= 4
    gen byte a_psg   = q & merlev >= 5
    gen byte a_int2  = q & merlev >= 7
    gen byte a_gp    = q & merlev >= 8
    collapse (max) a_*, by(rider_id)
    merge 1:1 rider_id using "`riders'", nogen
    foreach v of varlist a_* {
        replace `v' = 0 if missing(`v')
    }
    tabstat a_third a_psg a_int2 a_gp if medal == "Gold", stat(sum mean n) format(%6.2f)
    * Expect silver (Part 3 chart): Third 1,331 (78%), Fourth 1,232 (72%),
    *   PSG 935 (55%) of 1,712
    tabstat a_third a_fourth a_psg if medal == "Silver", stat(sum mean n) format(%6.2f)
restore


* ---- E.4  Bronze medalists who never earned the Second Level MER -----------------
* Lifetime, counted tests (Tests 2 and 3) only. The post counts riders who
* rode at least one counted Second Level test.
* Expect: 840 earned it; never earned = 61% of the 2,161 bronze medalists who
*         rode a counted Second Level test (69% of all 2,742)

use "`M'", clear
keep if merlev == 3
gen byte counted = mer_ok
gen byte in63 = q63
merq, by(rider_id) in(in63) gen(q)
collapse (max) sec = q rode_counted = counted, by(rider_id)
merge 1:1 rider_id using "`riders'", nogen
replace sec = 0 if missing(sec)
replace rode_counted = 0 if missing(rode_counted)
gen byte never_second = !sec
display as text _n "Bronze medalists who rode a counted Second Level test:"
tabstat never_second if medal == "Bronze" & rode_counted, stat(mean n) format(%5.3f)
display as text _n "All bronze medalists:"
tabstat never_second if medal == "Bronze", stat(mean n) format(%5.3f)


* ---- E.5  The road to each medal ---------------------------------------------------
* Typical (median) rider from their first Second Level test to their medal:
* tests, shows, years and horses. Freestyles included. Levels counted:
*   bronze Second-Third; silver Second-PSG (+ Junior, Young Rider), riders whose
*   first Second Level test came before their silver; gold Second-Grand Prix
*   (+ Junior, Young Rider, Intermediate).
* Expect: bronze 11 tests, 6 shows, 2.1 years, 1 horse (2,734 riders)
*         silver 35 tests, 19 shows, 6.1 years, 2 horses (1,591 riders)
*         gold   90 tests, 45 shows, 12.1 years, 5 horses (660 riders)

use "$data/medalist_tests.dta", clear
bysort rider_id: egen double f2 = min(cond(lev == "Second", day, .))
keep if !missing(f2, medal_date)
drop if medal == "Silver" & f2 > medal_date
gen byte inpath = 0
replace inpath = inlist(lev, "Second", "Third") if medal == "Bronze"
replace inpath = inlist(lev, "Second", "Third", "Fourth", "Prix St Georges",    ///
    "Junior", "Young Rider") if medal == "Silver"
replace inpath = inlist(lev, "Second", "Third", "Fourth", "Prix St Georges",    ///
    "Intermediate I", "Intermediate II", "Grand Prix") |                       ///
    inlist(lev, "Junior", "Young Rider", "Intermediate") if medal == "Gold"
* (riders need at least one test at these levels)
bysort rider_id: egen byte anypath = max(inpath)
keep if anypath
gen byte inw = inpath & !missing(day) & day >= f2 & day <= medal_date
bysort rider_id show_name day inw: gen byte new_show  = inw & _n == 1
bysort rider_id horse inw:         gen byte new_horse = inw & _n == 1 & horse != ""
* show fees, as in the post: USD 65 a national class (Second-Fourth, Junior),
* USD 75 an FEI class, USD 260 a show (assumed)
gen double class_fee = inw * cond(inlist(lev, "Second", "Third", "Fourth", "Junior"), 65, 75)
collapse (sum) tests = inw shows = new_show horses = new_horse class_fees = class_fee ///
    (first) medal f2 medal_date, by(rider_id)
gen double years = (medal_date - f2) / 365.25
tabstat tests shows years horses, by(medal) stat(median n) format(%5.1f)

* Each rider's own show fees, then the median (the post's "Whole journey").
* All in adds USD 100 coaching a test, USD 100 gas a show and 1-2 hotel nights
* at USD 100 a show.
* Expect gold: fees 18,350; all in 36,598 to 41,200 (post: about 37,000-41,000)
*        silver 7,230; 14,485 to 16,370. bronze 2,405; 4,870 to 5,505 (Part 4 chart 4)
gen double fees   = class_fees + 260 * shows
gen double allin1 = fees + 100 * tests + 200 * shows
gen double allin2 = fees + 100 * tests + 300 * shows
tabstat fees allin1 allin2, by(medal) stat(median) format(%9.0fc)


* ---- E.6  Road to each medal, level by level (Part 2 and Part 3 charts) -------------
* Gold medalists (Second-Grand Prix) and silver medalists (Second-PSG), every
* test at each level up to their medal date
* (freestyles and championship classes included; Junior counts as Third,
* Young Rider as Fourth). For each rider: tests, shows (show and day),
* horses, and years from their first to last test at that level. Median rider
* at each level; fees = median tests x USD 65 (national) or 75 (FEI) +
* median shows x USD 260.
* Expect: level  riders tests shows horses years  fees
*   Second         651   15    9    3    6.0   3,315
*   Third          685   21   12    3    6.4   4,485
*   Fourth         687   15   10    2    5.0   3,575
*   PSG            692   15   11    2    4.6   3,985
*   Inter I        671   10    7    1    1.8   2,570
*   Inter II       447    5    4    1    0.4   1,415
*   Grand Prix     701    5    4    1    0.2   1,415
* Expect silver:
*   Second        1591    9    5    1    1.3   1,885
*   Third         1663   12    7    2    1.9   2,600
*   Fourth        1712    7    5    1    1.0   1,755
*   PSG           1693    4    3    1    0.2   1,080

use "$data/medalist_tests.dta", clear
keep if inlist(medal, "Gold", "Silver") & !missing(day, merlev, medal_date) & day <= medal_date
keep if inrange(merlev, 3, 9) & (medal == "Gold" | merlev <= 6)
bysort rider_id merlev show_name day: gen byte new_show  = _n == 1
bysort rider_id merlev hkey:          gen byte new_horse = _n == 1 & hkey != ""
gen byte one = 1
collapse (sum) tests = one shows = new_show horses = new_horse      ///
    (min) d0 = day (max) d1 = day (first) medal, by(rider_id merlev)
gen double years = (d1 - d0) / 365.25
collapse (median) tests shows horses years (count) riders = tests, by(medal merlev)
gen double fees = tests * cond(merlev <= 5, 65, 75) + shows * 260
label values merlev levnum
format years %4.1f
format fees %9.0fc
list medal merlev riders tests shows horses years fees, noobs sepby(medal)


* ---- E.7  Bronze: what the Second Level MER alone would take (Part 4 chart 4) --
* Bronze medalists, counted Second Level tests. Tests and shows from the
* rider's first Second Level test until they earned the MER (through the end
* of that show), under two rules:
*   63% MER: two 63%+ scores with one from a panel, or three different judges
*   two 60s: two 60%+ scores with one from a panel, or two different judges
* Median rider; fees = USD 65 a class + USD 260 a show; all in adds USD 100
* a test and USD 200-300 a show.
* Expect: 63%     840 riders, 8 tests, 5 shows, fees 1,820, all in 3,620-4,120
*         two 60s 1,695 riders, 5 tests, 3 shows, fees 1,105, all in 2,205-2,505
* (The "what they actually rode" bars are E.5: 11 tests, 6 shows, 2,405,
*  4,870-5,505.)

foreach rule in 63 60 {
    use "`M'", clear
    keep if medal == "Bronze" & merlev == 3
    gen byte qx = mer_ok & sc >= `rule'
    local need = cond(`rule' == 63, 3, 2)
    sort rider_id day row
    by rider_id: gen long p    = _n
    by rider_id: gen long cn   = sum(qx)
    by rider_id: gen long cpan = sum(qx & n_judges >= 2)
    gen key = jname if qx & n_judges == 1
    bysort rider_id key (day row): gen byte newj = _n == 1 & key != ""
    sort rider_id day row
    by rider_id: gen long cnd = sum(newj)
    gen byte qq = (cn >= 2 & cpan > 0) | cnd >= `need'
    by rider_id: egen long pq = min(cond(qq, p, .))
    keep if !missing(pq)
    by rider_id: gen double dq = day[pq]
    by rider_id: gen cq = show_name[pq]
    gen byte incl = p <= pq | (day == dq & show_name == cq)
    bysort rider_id show_name day incl: gen byte new_show = incl & _n == 1
    collapse (sum) tests = incl shows = new_show, by(rider_id)
    gen double fees   = 65 * tests + 260 * shows
    gen double allin1 = fees + 100 * tests + 200 * shows
    gen double allin2 = fees + 100 * tests + 300 * shows
    display as text _n "Second Level MER, rule `rule':"
    tabstat tests shows fees allin1 allin2, stat(median n) format(%9.0fc)
}


/******************************************************************************
  F  PART 5: AMATEURS VS. OPEN RIDERS
******************************************************************************/

* A rider counts as open if they ever entered an open-only class after their
* last amateur-only class (st2); everyone else counts as amateur,
* juniors included. Where a score is compared, the rider type is the one on
* the day of the test.

* ---- F.1  Same path to medals ------------------------------------------------------
* From the first First Level test to the medal: years, and horses (all, and
* main horses with 10+ tests). Standard tests, First-Grand Prix, no freestyles.
* Expect (amateur / open): years bronze 4.0 / 3.8, silver 8.1 / 7.9,
*   gold 14.3 / 14.0; all horses bronze 2 / 2, silver 3 / 4, gold 5 / 9;
*   main horses bronze 1 / 1, silver 1 / 1, gold 3 / 3

use "$data/medalist_tests.dta", clear
gen byte open = !missing(to_open2)
bysort rider_id: egen double f1 = min(cond(lev == "First", day, .))
keep if !missing(f1, medal_date) & f1 <= medal_date
gen byte inw = inrange(levnum, 2, 9) & !strpos(tst, "freestyle") &         ///
    !missing(day) & day >= f1 & day <= medal_date
bysort rider_id horse: egen int horse_tests = total(inw)
bysort rider_id horse inw: gen byte new_horse = inw & _n == 1 & horse != ""
gen byte main_horse = new_horse & horse_tests >= 10
collapse (sum) horses = new_horse main = main_horse                        ///
    (first) medal open f1 medal_date, by(rider_id)
gen double years = (medal_date - f1) / 365.25
foreach m in Bronze Silver Gold {
    display as text _n "`m' medalists (open = 1)"
    tabstat years horses main if medal == "`m'", by(open) stat(median n) format(%5.1f)
}


* ---- F.2  Scores at Second-Fourth Level ---------------------------------------------
* Share of tests at 60%+ and 63%+, by rider type on the day of the test.
* Expect (amateur / open): 60%+ bronze 63 / 65, silver 70 / 80, gold 72 / 90
*   Bronze open is 65.4% here (12,615 tests). The post says 66% because it was
*   run before repeated rows were removed (12,677 tests, 65.5%). 65% is correct.
*                          63%+ bronze 33 / 36, silver 43 / 55, gold 49 / 72

use "$data/medalist_tests.dta", clear
keep if inrange(levnum, 3, 5) & !missing(sc) & !strpos(tst, "freestyle")
gen byte open_now = !missing(to_open2) & day >= to_open2
gen byte at60 = sc >= 60
gen byte at63 = sc >= 63
foreach m in Bronze Silver Gold {
    display as text _n "`m' medalists (open_now = 1)"
    tabstat at60 at63 if medal == "`m'", by(open_now) stat(mean n) format(%5.3f)
}


* ---- F.3  Who could enter each level in 2028, amateur vs. open ------------------------
* Expect (amateur / open): Third  bronze 34 / 35, silver 62 / 62, gold 77 / 82
*   medal level (bronze Third, silver PSG, gold Grand Prix):
*                          bronze 34 / 35, silver 49 / 48, gold 47 / 48

use "`elig'", clear
gen byte e_medal = cond(medal == "Bronze", e_third, cond(medal == "Silver", e_psg, e_gp))
foreach m in Bronze Silver Gold {
    display as text _n "`m' medalists (open = 1)"
    tabstat e_third e_medal if medal == "`m'", by(open) stat(mean n) format(%4.2f)
}


* ---- F.4  Tests and shows to earn each MER --------------------------------------------
* For each level on the way to the medal: tests and shows from the rider's
* first test at that level until they earned its MER (through the end of
* that show). Medians at each level, added up.
* Levels: bronze Second; silver Second-Fourth; gold Second-Inter II.
* Expect (amateur and open alike): bronze about 8 tests / 5 shows;
*   silver about 26 tests / 15-16 shows; gold about 46 tests / 29 shows

use "`M'", clear
keep if (medal == "Bronze" & merlev == 3) | (medal == "Silver" & inrange(merlev, 3, 5)) | ///
        (medal == "Gold" & inrange(merlev, 3, 8))
sort rider_id merlev day row
by rider_id merlev: gen long p = _n
by rider_id merlev: gen long cn   = sum(q63)
by rider_id merlev: gen long cpan = sum(q63 & n_judges >= 2)
gen key = jname if q63 & n_judges == 1
bysort rider_id merlev key (day row): gen byte newj = _n == 1 & key != ""
sort rider_id merlev day row
by rider_id merlev: gen long cnd = sum(newj)
gen byte qq = (cn >= 2 & cpan > 0) | cnd >= 3
by rider_id merlev: egen long pq = min(cond(qq, p, .))
keep if !missing(pq)
by rider_id merlev: gen double dq = day[pq]
by rider_id merlev: gen cq = show_name[pq]
gen byte incl = p <= pq | (day == dq & show_name == cq)
bysort rider_id merlev show_name day incl: gen byte new_show = incl & _n == 1
collapse (sum) tests = incl shows = new_show (first) medal open, by(rider_id merlev)
collapse (median) tests shows, by(medal open merlev)
collapse (sum) tests shows, by(medal open)
list medal open tests shows, noobs sepby(medal)



/******************************************************************************
  G  PART 1: THE NEW MER RULE: HOW HIGH IS THE BAR? THE DATA ON JUDGES
******************************************************************************/

* The judges' own rides, every year on record (1991-2026), under the same MER
* rule as above: 63%+ on the counted tests, two scores with one from a panel
* or three different judges. "R" judges judge through Fourth, so they need
* the Second and Third MERs; "S" judges judge through Grand Prix, so they
* need Second through Inter II.

* ---- G.0  Judges ------------------------------------------------------------------
* Expect: 196 judges with scores: r 52, R 60, S 84 (144 R and S);
*         rides from 1991 to 2026

use "$data/judge_list.dta", clear
tab license
use "$data/judge_scores.dta", clear
summarize yr


* ---- G.1  Judges missing at least one MER they would need --------------------------
* Expect: 83 of 144 R and S judges never earned at least one needed MER

capture program drop judge_mer
program define judge_mer
    * keeps 63%+ counted rides (optionally from year `since' on), then one row
    * per judge with e3-e9 = earned the MER at Second ... Grand Prix
    syntax , [since(integer 0)]
    use "$data/judge_scores.dta", clear
    keep if ok & sc >= 63 & (yr >= `since' | `since' == 0)
    gen byte one = 1
    merq, by(judge levnum) in(one) gen(q)
    collapse (max) q, by(judge levnum)
    gen str3 v = "e" + string(levnum)
    drop levnum
    reshape wide q, i(judge) j(v) string
    rename q* *
    merge 1:1 judge using "$data/judge_list.dta", nogen
    forvalues k = 3/9 {
        capture gen byte e`k' = 0
        replace e`k' = 0 if missing(e`k')
    }
end

quietly judge_mer
gen byte need_miss = cond(license == "R", !e3 | !e4,                         ///
                     cond(license == "S", !e3 | !e4 | !e5 | !e6 | !e7 | !e8, .))
tabstat need_miss if license != "r", by(license) stat(sum n) format(%6.0f)

* Chart "How many judges never earned the MER?": share of each license who
* never earned the MER at each level (exact level, every score ever).
* Expect (Second / Third / Fourth / PSG / Inter I / Inter II):
*   r 33 / 27 / 38 / 21 / 50 / 75    R 27 / 30 / 42 / 22 / 32 / 73
*   S 29 / 27 / 33 / 20 / 27 / 65
* Chart "The cost of earning every step", "Never earned" column (judges who
* need that step: R and S for Second and Third, S for Fourth up):
*   Second 40 of 144 (28%), Third 41 of 144 (28%), Fourth 28 of 84 (33%),
*   PSG 17 of 84 (20%), Inter I 23 of 84 (27%), Inter II 55 of 84 (65%)
forvalues k = 3/8 {
    gen byte never`k' = !e`k'
}
label variable never3 "Second"
label variable never4 "Third"
label variable never5 "Fourth"
label variable never6 "PSG"
label variable never7 "Inter I"
label variable never8 "Inter II"
tabstat never3-never8, by(license) stat(mean) format(%4.2f)
tabstat never3 never4 if license != "r", stat(sum n) format(%6.0f)
tabstat never5-never8 if license == "S", stat(sum n) format(%6.0f)


* ---- G.2  Who could enter each level in 2028 ---------------------------------------
* Only scores from 2020 on; a higher MER counts for the levels below.
* Expect: Third Level 63 of 144 R and S judges (ever, all years: 127);
*         Grand Prix 12 of 84 S judges (ever: 42)

quietly judge_mer, since(2020)
gen byte third_2028 = e3 | e4 | e5 | e6 | e7 | e8 | e9
gen byte gp_2028    = e8 | e9
tabstat third_2028 if license != "r", stat(sum n) format(%6.0f)
tabstat gp_2028 if license == "S", stat(sum n) format(%6.0f)

quietly judge_mer
gen byte third_ever = e3 | e4 | e5 | e6 | e7 | e8 | e9
gen byte gp_ever    = e8 | e9
tabstat third_ever if license != "r", stat(sum n) format(%6.0f)
tabstat gp_ever if license == "S", stat(sum n) format(%6.0f)

* Chart "What happens when old scores expire?": every level, out of the
* judges licensed to judge it (R and S for Third and Fourth, S for PSG up).
* "Could enter" = the MER for the level below or any higher MER.
* Expect all scores ever: Third 127 (88%), Fourth 123 (85%), PSG 72 (86%),
*   Inter I 72 (86%), Inter II 66 (79%), Grand Prix 42 (50%)
* Expect 2028: 63 (44%), 59 (41%), 26 (31%), 22 (26%), 17 (20%), 12 (14%)
foreach w in ever 2028 {
    if "`w'" == "ever" quietly judge_mer
    else quietly judge_mer, since(2020)
    forvalues k = 4/9 {
        local b = `k' - 1
        gen byte can`k' = 0
        forvalues j = `b'/9 {
            replace can`k' = 1 if e`j'
        }
    }
    display as text _n "Could enter each level (`w'):"
    tabstat can4 can5 if license != "r", stat(sum mean n) format(%6.2f)
    tabstat can6 can7 can8 can9 if license == "S", stat(sum mean n) format(%6.2f)
}


* ---- G.3  Tests, shows and fees to earn each MER, Second to Inter II -----------------
* For each judge and level: their rides at that level, in date order, from
* their first until the ride that completed the MER (plus the rest of that
* show). Shows = competition and year. Medians across judges who earned it
* (all 196 judges), added up across the six steps.
* Fees (assumed): USD 65 a national class, USD 75 an FEI class, USD 260 a
* show. All in: + USD 100 coaching a test, USD 100 gas a show, 1-2 hotel nights at USD 100.
* 60% version: two 60%+ counted scores from different judges, or one from a panel.
* Expect (63%): judges who earned it 139 / 141 / 123 / 155 / 128 / 58;
*   tests 14 / 13 / 19 / 10 / 7 / 7.5, shows 7 / 7 / 9 / 8 / 6 / 5
*   -> about 71 tests, 42 shows, USD 15,748 in fees, USD 31,198-35,398 all in
* Expect (60%): judges 162 / 162 / 157 / 175 / 152 / 106;
*   tests 8 / 6 / 8 / 4 / 4 / 3, shows 4 / 3 / 5 / 3 / 3 / 3
*   -> 33 tests, 21 shows, USD 7,715 in fees, USD 15,215-17,315 all in

use "$data/judge_scores.dta", clear
keep if !missing(day) & inrange(levnum, 3, 8)
sort judge levnum day row
by judge levnum: gen long p = _n
* 63% rule, ride by ride
gen byte q63 = ok & sc >= 63
by judge levnum: gen long c63 = sum(q63)
by judge levnum: gen long p63 = sum(q63 & n_judges >= 2)
gen key = jname if q63 & n_judges == 1
bysort judge levnum key (day row): gen byte nk = _n == 1 & key != ""
sort judge levnum day row
by judge levnum: gen long d63 = sum(nk)
gen byte done63 = (c63 >= 2 & p63 > 0) | d63 >= 3
drop key nk
* 60% rule, ride by ride
gen byte q60 = ok & sc >= 60
by judge levnum: gen long c60 = sum(q60)
by judge levnum: gen long p60 = sum(q60 & n_judges >= 2)
gen key = jstr if q60
bysort judge levnum key (day row): gen byte nk = _n == 1 & key != ""
sort judge levnum day row
by judge levnum: gen long d60 = sum(nk)
gen byte done60 = c60 >= 2 & (p60 > 0 | d60 >= 2)
drop key nk
tempfile rides
quietly save "`rides'"

foreach r in 63 60 {
    use "`rides'", clear
    by judge levnum: egen long pq = min(cond(done`r', p, .))
    keep if !missing(pq)
    by judge levnum: gen double dq = day[pq]
    by judge levnum: gen cq = comp[pq]
    gen byte incl = p <= pq | (day == dq & comp == cq)
    bysort judge levnum comp yr incl: gen byte new_show = incl & _n == 1
    collapse (sum) tests = incl shows = new_show, by(judge levnum)
    collapse (median) tests shows (count) judges = tests, by(levnum)
    gen double fees = tests * cond(levnum <= 5, 65, 75) + shows * 260
    display as text _n "`r'% rule: median judge who earned each MER"
    list levnum judges tests shows fees, noobs
    quietly summarize tests
    local t = r(sum)
    quietly summarize shows
    local s = r(sum)
    quietly summarize fees
    local f = r(sum)
    local lo = `f' + 100 * `t' + 200 * `s'
    local hi = `f' + 100 * `t' + 300 * `s'
    display as result "Total: `t' tests, `s' shows, fees " %7.0fc `f'
    display as result "All in: " %7.0fc `lo' " to " %7.0fc `hi'
}

* Total time (63% rule): judges who earned every step from Second to Inter II,
* years from their first Second Level ride to the ride that completed the
* Inter II MER. Middle half and median (centile uses the (n+1)p rule).
* Expect: 45 judges; 25th 8.1, median 12.2, 75th 20.2 years ("8-20 years")
use "`rides'", clear
by judge levnum: egen long pq = min(cond(done63, p, .))
by judge levnum: gen double d0 = day[1]
by judge levnum: gen double dq = day[pq] if !missing(pq)
by judge levnum: keep if _n == 1
keep judge levnum d0 dq
reshape wide d0 dq, i(judge) j(levnum)
keep if !missing(dq3, dq4, dq5, dq6, dq7, dq8)
gen double years = (dq8 - d03) / 365.25
count
centile years, centile(25 50 75)


log close
