/******************************************************************************
  DATA DRIVEN DRESSAGE: DOES THE JUDGE MATTER?

  Rebuilds the data from the original downloads, then reproduces every
  number in the judge post.

  HOW TO RUN
      do "path/to/datadrivendressage/do/judges.do"
      Raw files are read from the raw folder (global raw); results are written
      to path/to/datadrivendressage/data (global root). Change those two lines
      if either folder moves.

  ONE-TIME SETUP
      ssc install ftools
      ssc install reghdfe
      ssc install estout

  FOLDERS
      In the raw folder:
        shows/           year files  
        shows/old/       earlier downloads (only used to fill in missing breeds)
        xwalks/          xwalk_breed.csv, xwalk_judge.csv, xwalk_region.csv
      On path/to/datadrivendressage:
        do/              this file
        data/            judge_scores_long.dta is saved here
        data/output/     working files, results tables and the logs

  CONTENTS
      PART 1  BUILD THE DATA
        1.1  Breed lookup for each horse
        1.2  Public show records, source A
        1.3  Public show records, source B
        1.4  Keep standard tests and set the level
        1.5  One row per judge score
        1.6  Add judge, breed, rider type, judge rank, age, sex, region
        1.7  Save

      PART 2  ANALYSIS
        2.0  Setup: same-horse sample and a helper program
        2.1  Does the judge matter?
        2.2  Judges and breed
        2.3  Amateurs and juniors
        2.4  How often do judges agree?
        2.5  Horse & rider vs judge vs the ride
        2.6  Appendix regressions

  Each section lists the numbers it should reproduce ("Expect:").
******************************************************************************/

clear all
set more off

* Raw files stay in their own folder; everything the log shows lives on D:

* >>> CHANGE THESE TWO LINES to your own folders <<<
global raw   "path/to/datadrivendressage/raw"
global root  "path/to/datadrivendressage"
global shows "$raw/shows"
global old   "$raw/shows/old"
global xw    "$raw/xwalks"
global data  "$root/data"
global out   "$root/data/output"
capture mkdir "$data"
capture mkdir "$out"

* >>> LIST YOUR DOWNLOADED FILES HERE <<<
* year_files: source A show records in $shows, one per year. Each name
*             must contain _YYYY (e.g. _2022) so the year can be read from it.
* old_files:  earlier downloads in $old (only used to fill in missing breeds)
* b_file:     source B show records in $shows
local year_files "records_a_2022.csv records_a_2023.csv records_a_2024.csv records_a_2025.csv records_a_2026.csv"
local old_files  "records_a_old_2022.csv records_a_old_2023.csv"
local b_file     "records_b.csv"


/******************************************************************************
  PART 1  BUILD THE DATA
******************************************************************************/
 

* ---- Helper programs --------------------------------------------------------

* Read a CSV with every column as text
capture program drop readcsv
program define readcsv
    import delimited using "`0'", clear varnames(1) stringcols(_all) ///
        bindquote(strict) maxquotedrows(unlimited) encoding("utf-8")
end

* Simplify a name for matching: lowercase, letters and digits only
capture program drop simplify
program define simplify
    args newvar oldvar
    gen `newvar' = ustrregexra(ustrlower(`oldvar'), "[^a-z0-9]", "")
end


* ---- 1.1  Breed lookup for each horse --------------------------------------
* Some files leave breed blank (many horses in 2022 and 2023).
* For each horse id, take the breed it is listed with most often
* (ties go to the alphabetically first spelling).

tempfile breed_by_horse
clear
quietly save `breed_by_horse', emptyok

foreach f of local year_files {
    readcsv $shows/`f'
    keep horse_id horse_breed
    drop if ustrtrim(horse_breed) == ""
    append using `breed_by_horse'
    quietly save `breed_by_horse', replace
}

foreach f of local old_files {
    capture confirm file "$old/`f'"
    if _rc {
        display as error "Not found, skipped: `f'"
        continue
    }
    readcsv $old/`f'
    keep horse_id horse_breed
    drop if ustrtrim(horse_breed) == ""
    append using `breed_by_horse'
    quietly save `breed_by_horse', replace
}

* 2026 file, second time
readcsv $shows/raw
keep horse_id horse_breed
drop if ustrtrim(horse_breed) == ""
append using `breed_by_horse'
quietly save `breed_by_horse', replace

bysort horse_id: egen usual_breed = mode(horse_breed), minmode
bysort horse_id: keep if _n == 1
keep horse_id usual_breed
quietly save `breed_by_horse', replace


* ---- 1.2  Public show records, source A ---------------------------------------
tempfile src_a
clear
quietly save `src_a', emptyok

foreach f of local year_files {
    readcsv $shows/`f'
    if regexm("`f'", "_(20[0-9][0-9])") local yr = regexs(1)
    gen year = `yr'
    keep year show_id class_id class_name class_type num_judges       ///
         rider rider_id horse horse_id horse_breed horse_sex horse_age ///
         total_pct judge*_name judge*_rating judge*_score_pct
    append using `src_a'
    quietly save `src_a', replace
}

* Fill in blank breeds
merge m:1 horse_id using `breed_by_horse', keep(master match) nogen
replace horse_breed = usual_breed if ustrtrim(horse_breed) == ""
drop usual_breed
 
gen source     = "A"
gen show_key   = "A" + show_id
gen class_key  = "A" + class_id
gen rider_key  = "A" + rider_id
gen horse_key  = "A" + horse_id
gen division   = ""
gen num_judges_n = real(num_judges)
drop num_judges
quietly save `src_a', replace


* ---- 1.3  Public show records, source B --------------------------------------------
* Source B does not list breed, so it is borrowed from source A:
* (a) same horse + rider name with one breed, else (b) same horse name with one breed.

use `src_a', clear
keep if ustrtrim(horse_breed) != ""
simplify horse_nm horse
simplify rider_nm rider
gen breed = ustrlower(ustrtrim(horse_breed))
keep horse_nm rider_nm breed

tempfile breed_by_pair breed_by_name

* (a) horse + rider with exactly one breed
preserve
    bysort horse_nm rider_nm breed: gen byte first = _n == 1
    bysort horse_nm rider_nm: egen n_breeds = total(first)
    keep if n_breeds == 1
    bysort horse_nm rider_nm: keep if _n == 1
    keep horse_nm rider_nm breed
    rename breed breed_pair
    quietly save `breed_by_pair'
restore

* (b) horse name with exactly one breed
bysort horse_nm breed: gen byte first = _n == 1
bysort horse_nm: egen n_breeds = total(first)
keep if n_breeds == 1
bysort horse_nm: keep if _n == 1
keep horse_nm breed
rename breed breed_name
quietly save `breed_by_name'

readcsv $shows/`b_file'
keep if entry_status == "Entered"
simplify horse_nm horse
simplify rider_nm rider

merge m:1 horse_nm rider_nm using `breed_by_pair', keep(master match) nogen
merge m:1 horse_nm          using `breed_by_name', keep(master match) nogen
gen horse_breed = cond(breed_pair != "", breed_pair, breed_name)

destring year, replace
gen source     = "B"
gen show_key   = "B" + show_id
gen class_key  = "B" + show_id + "-" + class_no + "-" + class_date
gen rider_key  = "B" + rider_nm
gen horse_key  = "B" + horse_nm + "|" + rider_nm
gen total_pct  = total
gen class_type = ""
gen horse_sex  = ""
gen horse_age  = ""

* Judge seats B, C, E, H, M become judge slots 1-5 (same layout as source A)
* (Stata reads the column names in lowercase: judge_b, score_b, ...)
local k = 0
foreach seat in b c e h m {
    local ++k
    rename judge_`seat' judge`k'_name
    rename score_`seat' judge`k'_score_pct
    gen judge`k'_rating = ""
}

gen num_judges_n = 0
forvalues k = 1/5 {
    replace num_judges_n = num_judges_n + (ustrtrim(judge`k'_name) != "")
}

keep year source show_key class_key rider_key horse_key class_name    ///
     class_type division horse_breed horse_sex horse_age total_pct     ///
     num_judges_n judge*_name judge*_rating judge*_score_pct

* Stack  
append using `src_a'


* ---- 1.4  Keep standard tests and set the level ----------------------------
* Level:  0 Intro   1 Training   2 First   3 Second   4 Third   5 Fourth
*         6 PSG / Inter I   7 Inter II / A / B   8 Grand Prix
* Dropped: freestyles, pas de deux, equitation, in-hand, young horse,
*          breed and sport-horse classes, and other non-standard tests.

gen cname = ustrlower(class_name)
gen ctype = class_type
gen byte keep_class = 1

* No freestyles or pas de deux
replace keep_class = 0 if strpos(cname, "freestyle") | strpos(cname, "pas de")
 
local not_standard "equitation|young horse|year old|yr old|in hand|in-hand|materiale|suitab|mare|filly|colt|gelding|breed|dsb|sport horse|pas de|quadrille|exhibition|eventing|para|junior team|children|pony rider|championship qual"
replace keep_class = 0 if ctype == "" & ustrregexm(cname, "`not_standard'")

* ... and the name must point to exactly one level
gen n_levels = 0
foreach word in "intro" "tra(i)?ning" "first" "second" "third" "fourth" ///
                "prix st|psg" "inter" "grand prix" {
    replace n_levels = n_levels + ustrregexm(cname, "`word'")
}
replace keep_class = 0 if ctype == "" & n_levels != 1

* Intro
gen level_num = .
replace level_num = 0 if keep_class & (ctype == "USDF Intro" | strpos(cname, "intro"))
 
replace keep_class = 0 if missing(level_num) & ctype != "" &                   ///
    !inlist(ctype, "USEF Training through Fourth", "FEI",                      ///
                   "Test of Choice (generic)", "CDI FEI")

* Training to Grand Prix (checked from the top down)
local find8 "grand prix|\bgp\b"
local find7 "inter(mediate|mediare)?\s*(ii|2|a|b)\b|\bi-?2\b"
local find6 "prix st|psg|inter(mediate|mediare)?\s*(i|1)\b|\bi-?1\b"
local find5 "fourth|4th"
local find4 "third|3rd"
local find3 "second|2nd"
local find2 "first|1st"
local find1 "tra(i)?ning"
foreach k in 8 7 6 5 4 3 2 1 {
    replace level_num = `k' if keep_class & missing(level_num) & ///
        ustrregexm(cname, "`find`k''")
}
replace level_num = . if !keep_class

* Keep standard tests with a sensible final score
gen double final_pct = real(subinstr(total_pct, "%", "", .))
keep if !missing(level_num) & inrange(final_pct, 30, 90)


* ---- 1.5  One row per judge score ------------------------------------------

gen long row = _n
keep row year source show_key class_key rider_key horse_key class_name    ///
     division horse_breed horse_sex horse_age num_judges_n level_num       ///
     judge*_name judge*_rating judge*_score_pct

reshape long judge@_name judge@_rating judge@_score_pct, i(row) j(slot)

drop if ustrtrim(judge_name) == ""
gen double score = real(subinstr(judge_score_pct, "%", "", .))
keep if inrange(score, 30, 90)


* ---- 1.6  Add judge, breed, rider type, judge rank, age, sex, region -------

* Judge number: spellings of the same judge merged; "Practice" judges dropped
gen judge_key = ustrtrim(ustrregexra(judge_name, "\s+", " "))
preserve
    import delimited using "$xw/xwalk_judge.csv", clear varnames(1) ///
        stringcols(1) encoding("utf-8")
    tempfile xwalk_judge
    quietly save `xwalk_judge'
restore
merge m:1 judge_key using `xwalk_judge', keep(master match)
count if _merge == 1
display as text "Judge names not in the lookup (should only be 'Practice'): " r(N)
keep if _merge == 3
drop _merge

* Breed group:  1 Warmblood   2 Dressage-type (Iberian, Friesian, pony)
*               3 Non-traditional (TB, Arabian, stock & color, Morgan)
*               4 Crosses & other 
gen breed_key = ustrlower(ustrtrim(horse_breed))
preserve
    import delimited using "$xw/xwalk_breed.csv", clear varnames(1) ///
        stringcols(1) encoding("utf-8")
    replace breed_key = "" if missing(breed_key)
    tempfile xwalk_breed
    quietly save `xwalk_breed'
restore
merge m:1 breed_key using `xwalk_breed', keep(master match) nogen
replace breed_grp = . if source == "B" & breed_key == ""

* Rider type (1 Open  2 AA  3 Jr/YR), set once per RIDER:
*   Jr   if they ever rode a junior/young-rider-only class
*   AA   if not, but they ever rode an amateur-only class
*   Open if not, but they ever rode an open-only class
* Classes open to everyone tell us nothing.
gen cname = ustrlower(class_name)
gen byte says_aa   = ustrregexm(cname, "\baa\b|amateur|adult am")
gen byte says_open = ustrregexm(cname, "\bopen\b|\bopn\b")
gen byte says_jr   = ustrregexm(cname, "\bjr\b|junior|young rider|\byr\b|jr/yr|jr-yr|child|youth")

gen class_rider = .
replace class_rider = 2 if says_aa   & !says_open & !says_jr
replace class_rider = 3 if says_jr   & !says_aa   & !says_open
replace class_rider = 1 if says_open & !says_aa   & !says_jr
 
replace class_rider = 2 if source == "B" & division == "Amateur"
replace class_rider = 3 if source == "B" & inlist(division, "JR/YR", "Junior")
replace class_rider = 1 if source == "B" & division == "Open"
replace class_rider = . if source == "B" & ///
    !inlist(division, "Amateur", "JR/YR", "Junior", "Open")

bysort rider_key: egen ever_jr   = max(class_rider == 3)
bysort rider_key: egen ever_aa   = max(class_rider == 2)
bysort rider_key: egen ever_open = max(class_rider == 1)
gen rider_type = .
replace rider_type = 1 if ever_open
replace rider_type = 2 if ever_aa
replace rider_type = 3 if ever_jr

* Judge rank: 1 S   2 R   3 r   4 FEI 4*/5*   5 FEI 2*/3*   (source A only)
gen rating = ustrregexra(judge_rating, "^[ '" + char(34) + "]+|[ '" + char(34) + "]+$", "")
gen RATING = ustrupper(rating)
gen jrank = .
replace jrank = 1 if substr(RATING, 1, 1) == "S"
replace jrank = 2 if substr(rating, 1, 1) == "R"
replace jrank = 3 if substr(rating, 1, 1) == "r"
replace jrank = 5 if strpos(RATING, "3*") | strpos(RATING, "2*")
replace jrank = 4 if strpos(RATING, "5*") | strpos(RATING, "4*")

* Horse age (3-30) and sex (1 gelding  2 mare  3 stallion)   (source A only)
gen age = real(horse_age)
replace age = . if !inrange(age, 3, 30)

gen sex_letter = ustrupper(substr(ustrtrim(horse_sex), 1, 1))
gen sex = .
replace sex = 1 if sex_letter == "G"
replace sex = 2 if inlist(sex_letter, "M", "F")
replace sex = 3 if inlist(sex_letter, "S", "C")

* USDF region of the show
preserve
    import delimited using "$xw/xwalk_region.csv", clear varnames(1) stringcols(1)
    tempfile xwalk_region
    quietly save `xwalk_region'
restore
merge m:1 show_key using `xwalk_region', keep(master match) nogen


* ---- 1.7  Save ---------------------------------------------------------------

egen long horse_id = group(horse_key)
egen long rider_id = group(rider_key)
egen long show_id  = group(show_key)
egen long ride_id  = group(class_key rider_key horse_key level_num)
rename num_judges_n num_judges

keep  judge_id horse_id rider_id ride_id show_id source year level_num ///
      score num_judges breed_grp rider_type jrank age sex region
order judge_id horse_id rider_id ride_id show_id source year level_num ///
      score num_judges breed_grp rider_type jrank age sex region

label define level  0 "Intro" 1 "Training" 2 "First" 3 "Second" 4 "Third"  ///
                    5 "Fourth" 6 "PSG/Inter I" 7 "Inter II/A/B" 8 "Grand Prix"
label define breed  1 "Warmblood" 2 "Dressage-type" 3 "Non-traditional"    ///
                    4 "Crosses & other"
label define rider  1 "Open" 2 "AA" 3 "Jr/YR"
label define jrank  1 "S" 2 "R" 3 "r" 4 "FEI 4*/5*" 5 "FEI 2*/3*"
label define sex    1 "Gelding" 2 "Mare" 3 "Stallion"
label values level_num  level
label values breed_grp  breed
label values rider_type rider
label values jrank      jrank
label values sex        sex

compress
quietly levelsof judge_id
display as result "Judge scores: " _N "    Judges: " r(r)
* Expect: 331,430 judge scores, 380 judges
quietly save "$data/judge_scores_long.dta", replace


/******************************************************************************
  PART 2  ANALYSIS
******************************************************************************/
 
capture log close
log using "$out/judges_full.log", replace text

use "$data/judge_scores_long.dta", clear

* Compare every score with the average score at the same level and year
bysort year level_num: egen double level_year_mean = mean(score)
gen double score_dm = score - level_year_mean
quietly save "$out/all.dta", replace

* Same-horse sample (used in 2.1-2.3):
*   horses scored by 3+ different judges at the same level, breed known.
*   r = how far this judge's score is from that horse's average at that level.
use "$out/all.dta", clear
drop if missing(breed_grp)
egen long horse_level = group(horse_id level_num)
bysort horse_level judge_id: gen byte first_judge = _n == 1
bysort horse_level: egen n_judges_seen = total(first_judge)
keep if n_judges_seen >= 3
bysort horse_level: egen double horse_avg = mean(score_dm)
gen double r = score_dm - horse_avg
gen byte non_wb = breed_grp != 1
quietly save "$out/samehorse.dta", replace

* Helper program: for each judge, how much higher/lower they score group A
* than group B on the same horses, compared with the typical (median) judge.
* "Clearly" tougher/kinder = more than chance would explain (|z| > 1.96).
capture program drop judge_gap
program define judge_gap
    syntax , var(name) a(integer) b(integer) min(integer) saveas(string)

    use "$out/samehorse.dta", clear
    keep if inlist(`var', `a', `b')
    gen byte in_a = `var' == `a'

    collapse (mean) m = r  (sd) s = r  (count) n = r, by(judge_id in_a)
    reshape wide m s n, i(judge_id) j(in_a)
    * (in Stata a missing count counts as huge, so rule it out first)
    keep if !missing(n1, n0) & n1 >= `min' & n0 >= `min'

    gen double gap = m1 - m0
    gen double se  = sqrt(s1^2/n1 + s0^2/n0)
    quietly summarize gap, detail
    gen double centered = gap - r(p50)
    gen double z        = centered / se
    gen byte tougher    = z < -1.96
    gen byte kinder     = z >  1.96

    quietly count if tougher
    local n_tough = r(N)
    quietly count if kinder
    local n_kind = r(N)
    display as result "`saveas':  judges " _N                       ///
        "   clearly tougher " `n_tough' "   clearly kinder " `n_kind'
    quietly save "$out/`saveas'.dta", replace
end


* ---- 2.1  Does the judge matter? ----------------------------------------------
* Expect: 185 judges; 70 clearly tougher, 68 clearly kinder;
*         toughest tenth -0.77, kindest tenth +0.94

use "$out/samehorse.dta", clear
collapse (mean) m = r  (sd) s = r  (count) n = r, by(judge_id)
keep if n >= 200

quietly summarize m, detail
gen double overall = m - r(p50)
gen double z       = overall / (s / sqrt(n))
gen byte tougher   = z < -1.96
gen byte kinder    = z >  1.96

count
count if tougher
count if kinder
_pctile overall, p(10 90)
display "Toughest tenth: " %5.2f r(r1) "    Kindest tenth: " %5.2f r(r2)

keep judge_id overall
quietly save "$out/judge_overall.dta", replace

* Are judges consistent over time?
* Split each judge's years at their own middle year; 100+ scores in each half.
* Expect: correlation about 0.69
use "$out/all.dta", clear
bysort judge_id: egen double middle_year = median(year)
gen byte later = year > middle_year
collapse (mean) m = score_dm  (count) n = score_dm, by(judge_id later)
reshape wide m n, i(judge_id) j(later)
keep if n0 >= 100 & n1 >= 100
correlate m0 m1


* ---- 2.2  Judges and breed -------------------------------------------------------
* Expect: non-traditional 21 tougher / 27 kinder of 154
*         dressage-type   19 tougher / 21 kinder of 166

judge_gap, var(breed_grp) a(3) b(1) min(40) saveas(judge_nontrad)
judge_gap, var(breed_grp) a(2) b(1) min(40) saveas(judge_dtype)

* How many judges score warmbloods higher than everything else?
* Expect: all 174
use "$out/all.dta", clear
drop if missing(breed_grp)
gen byte wb = breed_grp == 1
collapse (mean) m = score_dm  (count) n = score_dm, by(judge_id wb)
reshape wide m n, i(judge_id) j(wb)
keep if !missing(n1, n0) & n1 >= 100 & n0 >= 100
count
count if m1 > m0

* Are judges who are tough overall also tough on non-traditional breeds?
* Expect: correlation about 0.3
use "$out/judge_nontrad.dta", clear
keep judge_id gap
merge 1:1 judge_id using "$out/judge_overall.dta", keep(match) nogen
quietly summarize gap, detail
gen double gap_centered = gap - r(p50)
xtile toughness_quarter = overall, nq(4)
tabstat gap_centered, by(toughness_quarter) stat(mean n)
correlate gap overall


* ---- 2.3  Amateurs and juniors --------------------------------------------------
* Expect: AA 11 tougher / 15 kinder of 139
*         Jr 13 tougher / 14 kinder of 151

judge_gap, var(rider_type) a(2) b(1) min(60) saveas(judge_aa)
judge_gap, var(rider_type) a(3) b(1) min(40) saveas(judge_jr)

* Are judges who are tough overall also tough on amateurs?
use "$out/judge_aa.dta", clear
keep judge_id centered
merge 1:1 judge_id using "$out/judge_overall.dta", keep(match) nogen
correlate centered overall

* How much does the judge draw matter, by level, rider type and breed?
* Range from the toughest tenth to the kindest tenth of judges,
* after taking out chance (2.56 x the true spread between judges).
use "$out/samehorse.dta", clear
keep if !missing(rider_type) & level_num >= 1
gen level_grp = level_num
replace level_grp = 7 if level_num == 8      // Inter II and Grand Prix together

collapse (mean) m = r  (sd) s = r  (count) n = r, ///
    by(level_grp rider_type non_wb judge_id)
keep if n >= 20
gen double chance = s^2 / n

collapse (sd) spread = m  (mean) chance  (count) judges = m, ///
    by(level_grp rider_type non_wb)
gen double draw_range = 2.56 * sqrt(max(spread^2 - chance, 0)) if judges >= 15
list level_grp rider_type non_wb judges draw_range, sepby(rider_type non_wb)


* ---- 2.4  How often do judges agree? ----------------------------------------
* Rides with 2-5 judges (6+ means two entries were merged by mistake).
* Expect: about 42,400 rides; average high-low gap 2.3;
*         about half the rides 2+ points apart

use "$out/all.dta", clear
keep if num_judges >= 2
bysort ride_id: gen n_scores = _N
keep if inrange(n_scores, 2, 5)

collapse (max) high = score  (min) low = score, by(ride_id)
gen gap = high - low
gen byte two_plus = gap >= 2

count
summarize gap
summarize two_plus


* ---- 2.5  Horse & rider vs judge vs the ride ------------------------------------
* How much of the difference in scores goes with the horse & rider,
* the judge, and the ride itself. Credit that overlaps is split evenly.
* Expect: horse & rider 60%, judge 3%, the ride 37%, breed about 1.3%

use "$out/all.dta", clear
egen long horse_level = group(horse_id level_num)

* Keep a well-connected sample: horse-levels and riders seen 2+ times,
* judges with 50+ scores (repeat until nothing else drops)
forvalues pass = 1/5 {
    bysort horse_level: gen long n_h = _N
    keep if n_h >= 2
    bysort rider_id: gen long n_r = _N
    keep if n_r >= 2
    bysort judge_id: gen long n_j = _N
    keep if n_j >= 50
    drop n_h n_r n_j
}
count

* R-squared with each combination of horse (H), rider (R), judge (J)
foreach model in H R J HR HJ RJ HRJ {
    local fe ""
    if strpos("`model'", "H") local fe "`fe' horse_level"
    if strpos("`model'", "R") local fe "`fe' rider_id"
    if strpos("`model'", "J") local fe "`fe' judge_id"
    quietly reghdfe score_dm, absorb(`fe')
    scalar R2_`model' = e(r2)
}

scalar share_hr    = (R2_HR + (R2_HRJ - R2_J)) / 2
scalar share_judge = (R2_J + (R2_HRJ - R2_HR)) / 2
scalar share_ride  = 1 - R2_HRJ
scalar share_horse = R2_H/3 + (R2_HR - R2_R)/6 + (R2_HJ - R2_J)/6 + (R2_HRJ - R2_RJ)/3

display as result "Horse + rider:  " %5.1f 100*share_hr    "%"
display as result "Judge:          " %5.1f 100*share_judge "%"
display as result "The ride:       " %5.1f 100*share_ride  "%"
display as result "(Horse alone:   " %5.1f 100*share_horse "%)"

* Breed's slice = how much of the horse part lines up with breed group
quietly reghdfe score_dm, absorb(fe_horse=horse_level fe_rider=rider_id fe_judge=judge_id)
quietly regress fe_horse i.breed_grp if !missing(breed_grp)
display as result "Breed:          " %5.1f 100*e(r2)*share_horse "%"


* ---- 2.6  Appendix regressions ----------------------------------------------------
* Source A shows only (they list horse age, sex and judge rank).
* Four columns: no fixed effects, same judge, same rider + judge, same horse + judge.
* Reference groups: warmblood, Open, gelding, S judge, Region 2.
* Stars: * .05  ** .01  *** .001
* Expect (no FE): dressage-type -1.51, crosses -1.84, non-traditional -2.38,
*                 AA -0.81, Jr -0.50, R judge 0.00, r judge +0.25, FEI 4*/5* +0.21

use "$out/all.dta", clear
keep if source == "A" & !missing(breed_grp)

* Recompute level-year averages on this sample
drop level_year_mean score_dm
bysort year level_num: egen double level_year_mean = mean(score)
gen double y = score - level_year_mean

keep if inrange(age, 3, 30)
keep if !missing(rider_type, jrank, sex, region) & jrank != 5

summarize age, meanonly
gen double age_c  = age - r(mean)
gen double age_c2 = age_c^2 / 100
gen byte two_plus_judges = num_judges >= 2

local covars "ib1.breed_grp ib1.rider_type age_c age_c2 ib1.sex ib1.jrank two_plus_judges ib2.region"

eststo clear

* (1) No fixed effects
eststo no_fe: reghdfe y `covars', noabsorb vce(cluster rider_id)

* (2) Same judge
eststo judge: reghdfe y `covars', absorb(judge_id) vce(cluster rider_id)

* (3) Same rider + same judge (riders with 2+ scores; rider type drops out)
bysort rider_id: gen long n_rider = _N
eststo rider_judge: reghdfe y ib1.breed_grp age_c age_c2 ib1.sex ib1.jrank  ///
    two_plus_judges ib2.region if n_rider >= 2,                             ///
    absorb(rider_id judge_id) vce(cluster rider_id)

* (4) Same horse + same judge (horses with 2+ scores; breed and sex drop out)
bysort horse_id: gen long n_horse = _N
eststo horse_judge: reghdfe y ib1.rider_type 4.jrank two_plus_judges        ///
    if n_horse >= 2, absorb(horse_id judge_id) vce(cluster horse_id)

* Show the table, then save it quietly (so the file path isn't printed)
* Base groups (warmblood, Open, gelding, S judge) are 0 by definition, so they're hidden.
local tabopts b(2) se(2) star(* .05 ** .01 *** .001) drop(*region* _cons, relax) ///
    nobaselevels label varwidth(20)                                             ///
    coeflabels(age_c "Horse age" age_c2 "Horse age sq. (/100)"                 ///
               two_plus_judges "2+ judges")                                     ///
    mtitles("No FE" "Judge FE" "Rider+Judge FE" "Horse+Judge FE")               ///
    note("Each row is the gap vs. its reference group: warmblood, Open rider, gelding, S judge, Region 2.")
esttab no_fe judge rider_judge horse_judge, `tabopts'
quietly esttab no_fe judge rider_judge horse_judge using "$out/appendix_fe.csv", ///
    replace `tabopts'
 
log close 
