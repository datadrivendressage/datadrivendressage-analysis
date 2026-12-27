/******************************************************************************
  DATA DRIVEN DRESSAGE: THE COLLECTIVE MARKS SERIES, PARTS 1 TO 5
  One do-file for the first five posts:
    Part 0  Build the judge sheets (once, from the raw files)
    Part 1  How rare is an 8 mover? Can a 6 score 70%?      sections A, G, I
    Part 2  Which collective mark wins the class?           sections B-F, H, J
    Part 3  Which breeds get the good gaits marks?          sections P0, 3A-3F
    Part 4  Do the other collective marks care about breed? sections 4A-4G
    Part 5  Submission: does one bad mark cost you twice?   sections 5A-5D

  ABOUT THIS CODE
      All analyses are independent and not affiliated with or endorsed by USDF
      or USEF. Results are reported only in aggregate. The do-file is shared so
      readers can see exactly how each number was calculated. File paths are
      placeholders, and the raw data files are not included. The data are still
      being collected and cleaned, so numbers may change slightly over time.

  PARTS 1 AND 2 SECTIONS (the letters are in the order the file runs)

          A  The four collective marks: how often each mark is given (Part 1, chart 1)
          B  How often the top mark in each box wins the class        (Part 2, chart 1)
          C  Best mover vs the top horse on another box (head to head) (Part 2, chart 2, main)
          D  Best mover vs best test (the movements alone)            (Part 2, text)
          E  Take one box off the sheet: does the winner change?      (Part 2, text)
          F  How closely each box goes with the movements             (Part 2, text)
          G  Can a 6 mover score 70%? Final score at each mark          (Part 1, chart 1b)
          H  Which collective mark matters most for the final score     (Part 2, chart 3)
          I  Does this hold in the old FEI tests? (US FEI sheets 2013-17) (Part 1, chart 3)
          J  Does the top mark win in the old FEI tests?                 (Part 2, chart 4)

  PART 5 SECTIONS

          5A  One row per sheet: the worst movement, and the average of all the others
          5B  How often a 0 or 1 happens, and what the movement itself costs (text)
          5C  What it does to each collective mark: same horse and rider, same judge
          5D  Charts 1-5

  HOW TO RUN
      Set global root (and outroot, if different) below and run the file.
      It runs on its own from the raw files and needs no other do-file.

  FOLDERS
      In raw:
        score sheets/
          source_a_movement_scores_all_levels_2013.csv ... _2022.csv
          source_a_movements_2023_corrected.csv ... source_a_movements_2026_corrected.csv
          source_b_scoresheets_2019.csv ... _2026.csv
        shows/      (breed and rider status, Parts 3-4)
          source_a_recognized_20XX_final.csv (all years)
          source_a_recognized_2026_with_breed.csv
          source_c_horses_2026_batch_XX.csv (all batches)
        breeds/     breed_list_archive_fixed.csv, breed_list_2026.csv
        xwalks/     xwalk_breed.csv
      In outroot:
        output/collectives_parts1_5/   this do-file's own folder (made by the file):
          data/       sheets_part1_all.dta (one row per judge sheet, every class: Parts 1, 3, 4, 5)
                      sheets_part1.dta (the same, only classes with 2+ horses: Part 2)
                      sheets_breeds_all.dta (with breed and rider status: Parts 3 and 4)
                      sheets_fei_2013_17.dta (old FEI tests, sections I and J)
                      moves_all.dta, mistakes_sheets.dta, mistakes_results.dta (Part 5)
          figures/    part1_..., part2_..., part3_..., part4_..., part5_...
          logs/       collectives_parts1_5.log

  DEFINITIONS
    Sheet       one judge's score sheet for one ride. At shows with more than
                one judge, each judge's sheet is its own row.
    Class       one judge's sheets for one class at one show.
    Tests       national Training through Fourth Level tests with a gaits box.
    Judge %     100 x sum(mark x coefficient) / sum(10 x coefficient), from the
                marks on the sheet (no error deductions).
    Movements % the same, leaving out all collective boxes (gaits, impulsion,
                submission, rider lines, harmony).
    Rider mark  the average of the rider lines on the sheet.
    Top mark    one horse has the highest mark in that box in the class
                (classes where two or more horses tie for the top are left out).
    2013-2014   the collective boxes come without
                names (labelled "Errors" with
                a positive coefficient; the real errors line has coefficient -1).
                They always come in the order 1,2,2,1,1,1:
                gaits, impulsion, submission, two rider lines, harmony.
  Each section lists the numbers it should reproduce ("Expect:").
  DATA NOTES
    1. About 2,500 sheets from two tests (First Level Test 3 and Fourth Level
       Test 2, the 2023 tests, from one group of files) have mixed-up line
       labels, so they are left out.
    2. For 2023-26 the source_a_movements_<year>_corrected files are used. They name the
       collective boxes on about 8,600 sheets that had no names before.
    3. Freestyles are left out of every part.
    4. Parts 1, 3, 4 and 5 use every class. Part 2 (who wins the class) needs
       classes where the judge saw at least two horses.
    5. The Part 1 post came out before notes 1 to 3, so a few of its numbers differ
       a little from the Expect lines here (a 6 on gaits: 63% in 11.7% of tests
       then, 10.9% now; 70% in 1 of 850 tests then, 1 in about 1,250 now).
    6. Expect lines were calculated separately in Python. Sheet counts can differ
       by a few sheets (blank names are read differently), and the random draws in
       4B and 4G and the last decimal of standard errors can differ a little too.
       The other Expect lines for the old FEI tests (sections I and J) leave out 27
       sheets that don't say where the judge sat, so those counts run a little lower.
******************************************************************************/

clear all
set more off
version 16
set varabbrev off                          // names must be typed in full (an abbreviation once dropped the wrong variable)

* >>> CHANGE THIS LINE to your own folder <<<
global root  "."
global raw   "$root/raw"
global ss    "$raw/score sheets"
* Lowest level kept: 0 = Intro, 1 = Training (highest is always Fourth).
global lvlo  1
* Outputs go in this do-file's own folder.
global outroot "."                             // <-- where outputs and logs go
global post  "collectives_parts1_5"           // <-- name of this do-file's folder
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
* Chart colors (house style)
global BG    "245 242 234"
global INK   "36 43 38"
global GREY  "108 111 105"
global GRID  "227 221 208"
global GREEN "47 84 70"
global RUST  "179 94 58"
global CTX   "163 158 146"
capture graph set window fontface "Inter"

capture log close
log using "$logs/collectives_parts1_5.log", replace text
* stop now, not halfway through, if a raw folder is missing
capture confirm file "$ss/source_a_movement_scores_all_levels_2013.csv"
if _rc {
    display as error "Score sheets not found. Set global root to the folder that holds raw/score sheets."
    exit 601
}
forvalues y = 2023/2026 {
    capture confirm file "$ss/source_a_movements_`y'_corrected.csv"
    if _rc {
        display as error "source_a_movements_`y'_corrected.csv not found. Put it in raw/score sheets."
        exit 601
    }
}
foreach f in "shows/source_a_recognized_2026_with_breed.csv" "breeds/breed_list_archive_fixed.csv" ///
             "breeds/breed_list_2026.csv" "xwalks/xwalk_breed.csv" {
    capture confirm file "$raw/`f'"
    if _rc {
        display as error "raw/`f' not found (needed for Parts 3 and 4)."
        exit 601
    }
}

* read one year of source A score sheets. 2013-2022: source_a_movement_scores_all_levels_<year>.csv.
* 2023-2026: source_a_movements_<year>_corrected.csv (same rows and marks, but every collective box has its name), renamed to
* the older column names. judge_names lists the judges in the order of the judge columns: "E:First Judge; C:Second Judge".
capture program drop read_a
program define read_a
    args y
    local f = cond(`y' < 2023, "source_a_movement_scores_all_levels_`y'.csv", "source_a_movements_`y'_corrected.csv")
    quietly import delimited using "$ss/`f'", clear varnames(1) encoding("utf-8") stringcols(_all) bindquote(strict) maxquotedrows(unlimited)
    if `y' < 2023 exit
    rename (control_id official_total coef movement_number) (ride_control_id ride_total_pct coefficient movement_label)
    * a box without a type keeps the older label "Errors"
    gen movement = "Errors"
    quietly replace movement = description     if row_kind == "movement"
    quietly replace movement = collective_name if collective_type != ""
    gen jrest = judge_names + "; "
    forvalues j = 1/7 {
        rename judge`j' judge`j'_score
        gen jone = substr(jrest, 1, strpos(jrest, "; ") - 1) if strpos(jrest, "; ") > 0
        quietly replace jrest = substr(jrest, strpos(jrest, "; ") + 2, .) if strpos(jrest, "; ") > 0
        gen judge`j'_position = substr(jone, 1, strpos(jone, ":") - 1) if strpos(jone, ":") > 0
        gen judge`j'_name     = substr(jone, strpos(jone, ":") + 1, .) if strpos(jone, ":") > 0
        quietly replace judge`j'_position = "" if judge`j'_position == "null"
        quietly replace judge`j'_name     = "" if judge`j'_name == "null"
        drop jone
    }
    drop jrest
end

/******************************************************************************
  PART 0  BUILD THE JUDGE SHEETS
******************************************************************************/
* ---- 0.1 source A: one file per year, judges in columns 1-7 ----------
tempfile yr acc
local first 1
forvalues y = 2013/2026 {
    display as text "reading source A `y'"
    read_a `y'
    gen long row = _n                         // file order (used to name the 2013-14 boxes)
    keep if inlist(level, "Intro", "Trn", "1st", "2nd", "3rd", "4th")
    keep row year level show_id class_id class_name ride_control_id rider horse horse_id movement coefficient show_start movement_label ride_total_pct ///
         judge?_name judge?_position judge?_score
    local js ""
    forvalues j = 1/7 {                                // which judge columns this year's file has (checked while the whole file is in memory)
        capture confirm variable judge`j'_score
        if _rc == 0 local js `js' `j'
    }
    quietly save `yr', replace
    foreach j of local js {
        use row year level show_id class_id class_name ride_control_id rider horse horse_id movement coefficient show_start movement_label ride_total_pct ///
            judge`j'_name judge`j'_position judge`j'_score using `yr', clear
        rename (judge`j'_name judge`j'_position judge`j'_score) (judge pos mark_s)
        drop if mark_s == "" | ustrtrim(pos) == ""          // no judge seat: can't tell whose sheet it is
        if `first' == 0 append using `acc'
        quietly save `acc', replace
        local first 0
    }
}
use `acc', clear
gen src = "a"
gen double date = date(substr(show_start, 1, 10), "YMD")    // show start date
format date %td
gen double opct = real(subinstr(ride_total_pct, "%", "", .))   // official final % of the ride (after error deductions; all judges averaged)
* ride ids repeat across years and organizers, so a sheet is year + show + class + ride + judge seat
gen sheet = "h" + year + "_" + show_id + "_" + class_id + "_" + ride_control_id + "_" + pos
gen cls   = "h" + year + "_" + show_id + "_" + class_id
gen lvl   = 0*(level == "Intro") + 1*(level == "Trn") + 2*(level == "1st") + 3*(level == "2nd") + 4*(level == "3rd") + 5*(level == "4th")
gen double coef = real(coefficient)
gen double mark = real(mark_s)              // a non-number (e.g. a blank code) becomes missing and drops the sheet below

* ---- 0.2 name the unnamed 2013-14 collective boxes by position ----------------
* 2013-14: six boxes, 1,2,2,1,1,1 (harmony is the last one). A few later sheets (22 from
* 2016): five boxes, 1,2,2,1,1. The order on the test is always the same.
gen byte ce = movement == "Errors" & coef > 0 & !missing(coef)
count if ce
preserve
keep if ce
keep sheet row coef
bysort sheet (row): gen k = _n - 1
gen cs = string(coef)
by sheet: gen pat = cs if _n == 1
by sheet: replace pat = pat[_n - 1] + cs if _n > 1
by sheet: gen patall = pat[_N]
egen tags = tag(sheet)
count if tags & inlist(patall, "122111", "12211")
display as text "sheets with unnamed boxes named by position.  Expect: 6,577 (6,547 with six boxes, 30 with five)"
keep if inlist(patall, "122111", "12211")
gen newname = ""
replace newname = "Gaits"                     if k == 0
replace newname = "Impulsion"                 if k == 1
replace newname = "Submission"                if k == 2
replace newname = "Rider's position and seat" if k == 3
replace newname = "Rider's use of the aids"   if k == 4
replace newname = "Harmony"                   if k == 5
keep sheet row newname
tempfile names
quietly save `names'
restore
merge 1:1 sheet row using `names', nogenerate
replace movement = newname if newname != ""
drop newname ce
gen b_division = ""
keep src sheet row cls lvl judge rider horse movement coef mark year date opct show_id class_id horse_id class_name b_division
tempfile sheets_a
quietly save `sheets_a'

* ---- 0.3 source B: one row per mark ---------------------------------------
tempfile ssd
local first 1
forvalues y = 2019/2026 {
    display as text "reading source B `y'"
    quietly import delimited using "$ss/source_b_scoresheets_`y'.csv", clear varnames(1) ///
        encoding("utf-8") stringcols(_all) bindquote(strict) maxquotedrows(unlimited)
    keep if show_type == "Recognized"
    keep show_id class_date class_no class_name division sheet_id judge_name horse rider item_text coef mark total
    if `first' == 0 append using `ssd'
    quietly save `ssd', replace
    local first 0
}
use `ssd', clear
gen long row = _n                             // order of the lines on the sheet (Part 5)
gen cn = ustrlower(ustrtrim(ustrregexra(class_name, "\s+", " ")))
gen lw = ustrregexs(1) if ustrregexm(cn, "\b(intro|introductory|training|first|second|third|fourth)\b")
gen lvl = cond(inlist(lw, "intro", "introductory"), 0, cond(lw == "training", 1, cond(lw == "first", 2, ///
          cond(lw == "second", 3, cond(lw == "third", 4, cond(lw == "fourth", 5, .))))))
drop if missing(lvl)
drop if ustrregexm(cn, "freestyle|musical|kur|pas de|quadrille|equitation|seat|western|eventing|in.hand|materiale|para|young horse|dsh|sport horse")
* two tests in these files have mixed-up line labels and coefficients (the marks do not add up to the published %): leave them out
drop if ustrregexm(cn, "2023 usef first level, test 3|2023 usef fourth level, test 2")
gen src   = "b"
gen sheet = "s" + sheet_id
gen cls   = "s" + show_id + "_" + class_no + "_" + class_date
rename (judge_name item_text) (judge movement)
gen double coef_n = real(coef)
gen double mark_n = real(mark)
drop coef mark
rename (coef_n mark_n) (coef mark)
gen year = string(year(date(class_date, "MDY")))
gen double date = date(class_date, "MDY")
format date %td
gen double opct = real(total)                 // official final % of the ride (after error deductions; all judges averaged)
rename division b_division
replace show_id = ""                          // source-A-only join keys stay blank here
gen class_id = ""
gen horse_id = ""
keep src sheet row cls lvl judge rider horse movement coef mark year date opct show_id class_id horse_id class_name b_division
append using `sheets_a'

* ---- 0.4 one row per judge sheet --------------------------------------------
gen mv = ustrlower(ustrtrim(ustrregexra(movement, "\s+", " ")))
drop if ustrregexm(mv, "^errors?\b")          // the "Errors" line is not a mark
replace mark = . if !inrange(mark, 0, 10)
gen byte isg = ustrregexm(mv, "^(gaits|paces)")   // 2011-14 tests call it "Paces"
gen byte isimp  = ustrregexm(mv, "^impulsion")
gen byte issubm = ustrregexm(mv, "^submission")
gen byte isrid  = ustrregexm(mv, "^riders?\b") | ustrregexm(mv, "^rider.s\b") | ustrregexm(mv, "^riers?\b")   // one test spells it "RIERS"
gen byte isharm = ustrregexm(mv, "^harmony")
gen double pts = mark * coef
gen double mx  = 10 * coef
gen byte iscol = isg | isimp | issubm | isrid | isharm
gen double mpts = cond(iscol, 0, pts)          // movements only: no collective boxes
gen double mmx  = cond(iscol, 0, mx)
gen byte miss = missing(mark)
preserve                                       // the movement marks, one row each (Part 5, sections 5A-5C)
keep if !iscol & !missing(mark)
keep sheet row mv coef mark
quietly compress
quietly save "$data/moves_all.dta", replace
restore
gen double g    = mark if isg
gen double v_imp  = mark if isimp
gen double v_subm = mark if issubm
gen double v_rid  = mark if isrid
gen byte isaids = isrid & ustrregexm(mv, "\baids?\b|effective")                      // the two rider lines apart: use of the aids,
gen byte isseat = isrid & !isaids & ustrregexm(mv, "seat|position")                   // and position and seat
gen double v_aids = mark if isaids
gen double v_seat = mark if isseat
gen byte n_imp = isimp & !missing(mark)
gen byte n_subm = issubm & !missing(mark)
gen byte n_rid = isrid & !missing(mark)
preserve
bysort sheet: keep if _n == 1
keep sheet src cls lvl judge rider horse year date opct show_id class_id horse_id class_name b_division
tempfile info
quietly save `info'
restore
collapse (sum) pts mx mpts mmx ng=isg nmiss=miss s_imp=v_imp s_subm=v_subm s_rid=v_rid n_imp n_subm n_rid ///
         (max) gaits=g ridaids=v_aids ridseat=v_seat, by(sheet)
merge 1:1 sheet using `info', nogenerate
drop if nmiss > 0                             // a sheet with a missing or impossible mark
keep if ng == 1                               // exactly one gaits mark
gen double imp     = s_imp  / n_imp  if n_imp  > 0
gen double subm    = s_subm / n_subm if n_subm > 0
gen double ridermk = s_rid  / n_rid  if n_rid  > 0
gen double p100   = 100 * pts                  // in two steps so 57.0 stays 57.0 (100 * (pts / mx) gives 56.99999...)
gen double jpct   = p100 / mx                  // this judge's % from the marks
drop p100
gen double movpct = 100 * mpts / mmx          // the movements only
keep if inrange(jpct, 30, 95)
* no freestyles: they have a gaits mark but no rider marks (a class that only says "no freestyles" stays in)
gen cnf = ustrlower(ustrtrim(ustrregexra(class_name, "\s+", " ")))
drop if ustrregexm(cnf, "freestyle|\bm?fs\b|musical|\bkur\b|pas de|quadrille") & (missing(imp) | missing(subm) | missing(ridermk))
drop cnf
* count the horses each judge saw in the class (Part 2 needs 2+; Part 1 keeps one-horse classes)
gen hk = ustrlower(ustrtrim(ustrregexra(horse, "\s+", " ")))
gen rk = ustrlower(ustrtrim(ustrregexra(rider, "\s+", " ")))
destring year, replace
* which sheets are the same horse (hlink)? About 3,000 names belong to two or more different horses. Two sheets are the same
* horse if they have the same name AND are linked by a shared rider or a shared show-system horse number, directly or through
* other sheets (connected groups: pass the smallest number along both links until nothing changes)
egen long grider = group(hk rk), missing
egen long gnumber = group(hk horse_id) if horse_id != ""
gen long hlink = grider
local more 1
while `more' {
    gen long oldlink = hlink
    bysort gnumber: egen long lowest = min(hlink)
    replace hlink = lowest if !missing(gnumber)
    drop lowest
    bysort grider: egen long lowest = min(hlink)
    replace hlink = lowest
    drop lowest
    quietly count if hlink != oldlink
    local more = r(N) > 0
    drop oldlink
}
egen byte tagname = tag(hk) if inrange(lvl, 1, 5) & gaits >= 4
egen byte taghorse = tag(hlink) if inrange(lvl, 1, 5) & gaits >= 4
quietly count if tagname == 1
local names = r(N)
quietly count if taghorse == 1
display as text "Training to Fourth: `names' horse names, " r(N) " different horses"
display as text "Expect: about 22,355 names, 26,791 horses"
drop grider gnumber tagname taghorse
sort sheet
egen tagh = tag(cls judge hk) if hk != "", missing   // a few sheets have no judge name
replace tagh = 0 if missing(tagh)
bysort cls judge: egen nh = total(tagh)
drop tagh
* Training to Fourth Level, gaits mark 4 or more (a handful of typos or eliminations below)
keep if inrange(lvl, $lvlo, 5) & gaits >= 4
egen cj = group(cls judge), missing
bysort cj: gen ncj = _N
* one ride = the sheet id without the judge seat (source A); source B sheets are one ride each
gen ride = ustrregexra(sheet, "_[^_]*$", "") if src == "a"
replace ride = sheet if src == "b"
* Parts 1 (sections A, G), 3, 4 and 5: every class, one-horse classes included
gen byte multi = nh >= 2 & ncj >= 2
count
display as text "Expect: 226,433 judge sheets (Training-Fourth, gaits 4+, all classes)"
quietly save "$data/sheets_part1_all.dta", replace
* Part 2: only classes where the judge saw more than one horse
keep if multi
drop nh multi
count
display as text "Expect: 215,023 judge sheets (Training-Fourth, gaits 4+, classes with 2+ horses)"
quietly save "$data/sheets_part1.dta", replace

/******************************************************************************
  A  THE FOUR COLLECTIVE MARKS (chart 1)
******************************************************************************/
use "$data/sheets_part1_all.dta", clear
keep if !missing(imp, subm, ridermk) & mmx > 0
count
display as text "Expect: 226,351 sheets with all four boxes"
foreach b in gaits imp subm ridermk {
    summarize `b', meanonly
    display as text "`b' average " %5.3f r(mean)
}
display as text "Expect: gaits 6.873, imp 6.428, subm 6.162, ridermk 6.561"
* horses whose AVERAGE gaits mark is 8 or more (horses with 3 or more sheets)
preserve
collapse (mean) gbar=gaits (count) nsh=gaits, by(hk)
quietly keep if nsh >= 3 & hk != ""
count
local nh3 = r(N)
count if gbar >= 8
display as text "horses with 3+ sheets: `nh3'; average gaits 8 or more: " r(N) " (1 in " %4.0f `nh3' / r(N) ")"
display as text "Expect: 17,163 horses, 49 with an average of 8+ (1 in 350)"
restore
* round to the nearest half point (halves round to the even half-point, as in the Python run), 5.5 or less / 8 or more
foreach b in gaits imp subm ridermk {
    gen double x2 = `b' * 2
    gen double r2 = round(x2)
    replace r2 = cond(mod(floor(x2), 2) == 0, floor(x2), floor(x2) + 1) if abs(x2 - floor(x2) - 0.5) < 1e-9
    gen double r_`b' = min(max(r2 / 2, 5.5), 8)
    drop x2 r2
    tab r_`b'
}
display as text "Expect gaits: 5.5- 0.8, 6 8.8, 6.5 24.5, 7 51.2, 7.5 10.1, 8+ 4.6"
display as text "Expect imp:   5.5- 7.9, 6 29.7, 6.5 34.9, 7 22.2, 7.5 3.9, 8+ 1.4"
display as text "Expect subm:  5.5- 20.7, 6 32.5, 6.5 30.1, 7 13.7, 7.5 2.2, 8+ 0.8"
display as text "Expect rider: 5.5- 4.2, 6 30.6, 6.5 18.3, 7 41.0, 7.5 3.1, 8+ 2.8"
* classes where every horse gets the same mark (classes with 2+ horses only, as before)
egen tagc = tag(cj) if multi
replace tagc = 0 if missing(tagc)
foreach b in gaits imp subm ridermk {
    bysort cj: egen lo_`b' = min(`b')
    bysort cj: egen hi_`b' = max(`b')
    gen byte same_`b' = lo_`b' == hi_`b'
    summarize same_`b' if tagc, meanonly
    display as text "`b': share of classes where every horse gets the same mark " %5.3f r(mean)
}
display as text "Expect: gaits 0.166, imp 0.103, subm 0.083, ridermk 0.054"
* chart 1: every mark from 5 to 8.5, tails grouped (below 5, 9 or more).
* Rider = average of the rider lines, taken DOWN to the half point (6.75 counts as 6.5), never rounded.
* Marks that are not on a half point (a handful of typos) are left out of that box's shares.
preserve
keep sheet gaits imp subm ridermk
gen double m1 = gaits
gen double m2 = imp
gen double m3 = subm
gen double m4 = floor(ridermk * 2 + 1e-9) / 2
keep sheet m1-m4
reshape long m, i(sheet) j(box)
drop if abs(m * 2 - round(m * 2)) > 1e-6
gen double slot = min(max(m, 4.5), 9)
contract box slot, freq(n)
bysort box: egen tot = total(n)
gen double share = 100 * n / tot
list box slot share, sepby(box) noobs
display as text "Expect gaits: <5 0.028, 5 0.237, 5.5 0.558, 6 8.831, 6.5 24.484, 7 51.201, 7.5 10.090, 8 4.367, 8.5 0.141, 9+ 0.062"
display as text "Expect imp:   <5 0.290, 5 2.239, 5.5 5.411, 6 29.655, 6.5 34.872, 7 22.234, 7.5 3.937, 8 1.305, 8.5 0.038, 9+ 0.020"
display as text "Expect subm:  <5 2.606, 5 6.935, 5.5 11.155, 6 32.459, 6.5 30.085, 7 13.692, 7.5 2.238, 8 0.783, 8.5 0.027, 9+ 0.021"
display as text "Expect rider: <5 0.336, 5 1.192, 5.5 7.431, 6 25.771, 6.5 40.904, 7 18.417, 7.5 4.893, 8 0.974, 8.5 0.074, 9+ 0.007"
bysort box: egen double top = max(share)    // double, so share == top finds the most common mark
gen x = 2 * (slot - 4.5) + 1
gen sh_top = share if share == top
gen sh_oth = share if share != top
gen lab = string(share, "%3.0f") + "%" if share >= 1
label define boxl 1 "Gaits box" 2 "Impulsion box" 3 "Submission box" 4 "Rider marks"
label values box boxl
twoway (bar sh_oth x, color("$CTX") barwidth(0.74)) (bar sh_top x, color("$GREEN") barwidth(0.74)) ///
       (scatter share x, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(small)), ///
    by(box, rows(1) note("") legend(off) graphregion(color("$BG")) ///
       title(`"{fontface "Lora":Gaits is the most generous box. Submission is the stingiest.}"', size(large) color("$INK") pos(11) justification(left)) ///
       subtitle("Share of judges' sheets getting each mark, by collective box", size(medsmall) color("$GREY") pos(11) justification(left)) ///
       caption("Marks below 5 and 9 or more grouped. Rider = average of the two rider lines, at the half point below (6.75 counts as 6.5). Dark bar = most common." ///
               "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7))) ///
    subtitle(, color("$INK") fcolor("$BG") lcolor("$BG") size(medsmall)) ///
    xlabel(1 "<5" 2 "5" 3 "5.5" 4 "6" 5 "6.5" 6 "7" 7 "7.5" 8 "8" 9 "8.5" 10 "9+", labcolor("$GREY") noticks nogrid labsize(vsmall)) ///
    ylabel(0 "0%" 10 "10%" 20 "20%" 30 "30%" 40 "40%" 50 "50%", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
    yscale(range(0 58) lcolor(none)) xscale(lcolor("$GRID")) xtitle("Mark", color("$GREY") size(small)) ytitle("") ///
    legend(off) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part1_1_four_marks.png", replace width(1920)
restore

/******************************************************************************
  B  HOW OFTEN THE TOP MARK IN EACH BOX WINS (Part 2, cover and chart 1)
******************************************************************************/
* only classes where the judge saw at least two horses (a horse alone in its class always wins)
use "$data/sheets_part1.dta", clear
keep if !missing(imp, subm, ridermk) & mmx > 0
bysort cj: gen n = _N
bysort cj: egen double topj = max(jpct)
gen byte jwin = jpct == topj
gen double luck = 1 / n
tempfile res
quietly postfile P str12 box double(win luck) long classes using `res', replace
foreach b in gaits imp subm ridermk {
    bysort cj: egen double top_`b' = max(`b')
    gen byte istop_`b' = `b' == top_`b'
    bysort cj: egen ntop_`b' = total(istop_`b')
    gen byte sole_`b' = istop_`b' & ntop_`b' == 1
    summarize jwin if sole_`b', meanonly
    local w = r(mean)
    local k = r(N)
    summarize luck if sole_`b', meanonly
    display as text "`b': top mark wins " %5.3f `w' "  luck " %5.3f r(mean) "  classes " %9.0fc `k'
    post P ("`b'") (`w') (r(mean)) (`k')
}
postclose P
display as text "Expect: gaits 0.714 / 0.275 / 16,537; imp 0.826 / 0.284 / 18,771; subm 0.838 / 0.284 / 20,068; ridermk 0.823 / 0.273 / 24,178"
* the best mover's edge by class size
gen nb = cond(n <= 3, 1, cond(n <= 5, 2, cond(n <= 8, 3, 4)))
forvalues s = 1/4 {
    summarize jwin if sole_gaits & nb == `s', meanonly
    local w = r(mean)
    summarize luck if sole_gaits & nb == `s', meanonly
    display as text "class size group `s': top gaits wins " %5.3f `w' "  luck " %5.3f r(mean)
}
display as text "Expect: 2-3 horses 0.786/0.436, 4-5 0.714/0.229, 6-8 0.670/0.148, 9+ 0.596/0.081"
* Part 2 cover: 10 classes as 10 dots, one row per mark
preserve
use `res', clear
gen y = cond(box == "gaits", 4, cond(box == "subm", 3, cond(box == "imp", 2, 1)))
gen lw = string(100 * win, "%3.0f") + "%"
expand 10
bysort y: gen x = _n
gen byte won = x <= floor(10 * win)
gen xw = 10.8
gen lwg = lw if y == 4 & x == 1
gen lwo = lw if y < 4 & x == 1
twoway (scatter y x if won & y == 4, msymbol(circle) msize(6.5) mcolor("$GREEN")) ///
       (scatter y x if won & y < 4, msymbol(circle) msize(6.5) mcolor("$RUST")) ///
       (scatter y x if !won, msymbol(circle) msize(6.5) mcolor("226 220 205")) ///
       (scatter y xw if x == 1, msymbol(none) mlabel(lwg) mlabpos(3) mlabcolor("$GREEN") mlabsize(vlarge)) ///
       (scatter y xw if x == 1, msymbol(none) mlabel(lwo) mlabpos(3) mlabcolor("$RUST") mlabsize(vlarge)), ///
    ylabel(4 "{bf:Best mover}" 3 "Top submission" 2 "Top impulsion" 1 "Top rider mark", angle(0) labcolor("$INK") labsize(medlarge) noticks nogrid) ///
    yscale(range(0.4 4.6) lcolor(none)) xscale(range(0.4 12.4) off) xlabel(, nogrid) xtitle("") ytitle("") legend(off) ///
    title(`"{fontface "Lora":The best mover wins 7 classes in 10}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Out of 10 classes, how many does the horse with the top mark win?", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Each dot = 1 class in 10. Best mover = top gaits mark. Ties for a top mark left out." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    caption(`"{fontface "Lora":Head to head, the top submission horse beats the best mover 2 to 1.}"', size(medium) color("$RUST") pos(7)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(16) ysize(9)
quietly graph export "$figs/part2_0_cover_top_mark_wins.png", replace width(2000)
restore
* Part 2 chart 1: how often the top mark wins, next to luck
preserve
use `res', clear
gen y = cond(box == "gaits", 4, cond(box == "subm", 3, cond(box == "imp", 2, 1)))
gen lwg = string(100 * win, "%3.0f") + "%" if box == "gaits"
gen lwo = string(100 * win, "%3.0f") + "%" if box != "gaits"
gen ll = string(100 * luck, "%3.0f") + "%"
twoway (rspike luck win y, horizontal lcolor("$GRID") lwidth(thick)) ///
       (scatter y luck, msymbol(circle) msize(large) mcolor("$CTX") mlabel(ll) mlabpos(9) mlabcolor("$GREY") mlabsize(medlarge)) ///
       (scatter y win if box == "gaits", msymbol(circle) msize(vlarge) mcolor("$GREEN") mlabel(lwg) mlabpos(3) mlabgap(2) mlabcolor("$GREEN") mlabsize(vlarge)) ///
       (scatter y win if box != "gaits", msymbol(circle) msize(vlarge) mcolor("$RUST") mlabel(lwo) mlabpos(3) mlabgap(2) mlabcolor("$RUST") mlabsize(vlarge)) ///
       (pcarrowi 4.45 .335 4.12 .287, lcolor("$GREY") mcolor("$GREY")) ///
       (pcarrowi 3.55 .62 3.86 .70, lcolor("$GREEN") mcolor("$GREEN")), ///
    text(4.48 .34 "{it:if it were just luck}", placement(e) color("$GREY") size(medsmall)) ///
    text(3.5 .34 "{it:how often the top}" "{it:gaits mark really wins}", placement(e) justification(left) color("$GREEN") size(medsmall)) ///
    ylabel(4 "{bf:Top gaits mark}" 3 "Top submission" 2 "Top impulsion" 1 "Top rider mark", angle(0) labcolor("$INK") labsize(medlarge) noticks nogrid) ///
    xlabel(0 "0%" .25 "25%" .5 "50%" .75 "75%" 1 "100%", labcolor("$GREY") noticks glcolor("$GRID")) ///
    yscale(range(0.5 4.7) lcolor(none)) xscale(range(0 1.02) lcolor("$GRID")) xtitle("") ytitle("") legend(off) ///
    title(`"{fontface "Lora":The other top marks win more often than top gaits}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of classes won by the horse with the top mark in each box", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Luck = 1 divided by the number of horses in the class. Ties for a top mark left out." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    caption(`"{fontface "Lora":All of them beat luck, which would win only about 1 class in 4.}"', size(medium) color("$RUST") pos(7)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(16) ysize(9)
quietly graph export "$figs/part2_1_how_often_top_mark_wins.png", replace width(2000)
restore

/******************************************************************************
  C  BEST MOVER VS THE REST: HEAD TO HEAD (Part 2, chart 2, main)
******************************************************************************/
* classes where one horse has the top gaits mark and a DIFFERENT horse has the top mark in another box
preserve
keep if sole_gaits
keep cj sheet jpct gaits
rename (sheet jpct gaits) (g_sheet g_jpct g_gaits)
tempfile tg
quietly save `tg'
restore
tempfile h2h
quietly postfile Q str12 box long classes double(mover other) using `h2h', replace
foreach b in subm ridermk imp {
    preserve
    keep if sole_`b'
    keep cj sheet jpct gaits
    rename (sheet jpct gaits) (o_sheet o_jpct o_gaits)
    merge 1:1 cj using `tg', keep(match) nogenerate
    drop if o_sheet == g_sheet
    gen byte gh = g_jpct > o_jpct
    gen byte oh = o_jpct > g_jpct
    summarize gh, meanonly
    local m = r(mean)
    local k = r(N)
    summarize oh, meanonly
    display as text "gaits vs `b': " %6.0fc `k' " classes; best mover higher " %5.3f `m' ", `b' horse higher " %5.3f r(mean)
    post Q ("`b'") (`k') (`m') (r(mean))
    * the "6 mover" line in the bottom line: the top submission horse has a 6 or lower on gaits
    if "`b'" == "subm" {
        summarize gh if o_gaits <= 6, meanonly
        local m6 = r(mean)
        local k6 = r(N)
        summarize oh if o_gaits <= 6, meanonly
        display as text "submission horse has a 6 or lower on gaits: " %6.0fc `k6' " classes; best mover higher " %5.3f `m6' ", submission horse higher " %5.3f r(mean)
        display as text "Expect: 422 classes; best mover higher 0.415, submission horse higher 0.576"
        * by how far ahead the best mover is on gaits: half a mark, 1 mark, 1.5 marks or more
        gen double lead = round(g_gaits - o_gaits, .01)
        gen byte leadgrp = cond(lead <= .5, 1, cond(lead <= 1, 2, 3))
        forvalues q = 1/3 {
            summarize gh if leadgrp == `q', meanonly
            local mq = r(mean)
            local kq = r(N)
            summarize oh if leadgrp == `q', meanonly
            display as text "best mover's lead on gaits, group `q': " %6.0fc `kq' " classes; best mover higher " %5.3f `mq' ", submission horse higher " %5.3f r(mean)
            post Q ("lead`q'") (`kq') (`mq') (r(mean))
        }
        display as text "Expect: half a mark 2,421 classes 0.254 / 0.733; 1 mark 937 0.447 / 0.538; 1.5+ marks 205 0.590 / 0.390"
    }
    restore
}
postclose Q
display as text "Expect: subm 3,563 classes 0.324 / 0.662; ridermk 3,596 0.312 / 0.673; imp 1,461 0.257 / 0.730"
* Part 2 chart 2: split bars, each top mark against the best mover (left), submission by the best mover's lead (right)
preserve
use `h2h', clear
gen byte panel = 1 + (substr(box, 1, 4) == "lead")
gen y = cond(inlist(box, "subm", "lead1"), 3, cond(inlist(box, "ridermk", "lead2"), 2, 1))
gen right = 1 - mover
gen lo = string(100 * other, "%3.0f") + "%"
gen lm = string(100 * mover, "%3.0f") + "%"
gen x0 = 0.01
gen x1 = 0.99
gen one = 1
gen zero = 0
twoway (rbar right one y if panel == 1, horizontal barwidth(0.56) color("$GREEN") lcolor("$BG")) ///
       (rbar zero other y if panel == 1, horizontal barwidth(0.56) color("$RUST") lcolor("$BG")) ///
       (scatter y x0 if panel == 1, msymbol(none) mlabel(lo) mlabpos(3) mlabcolor("$BG") mlabsize(vlarge)) ///
       (scatter y x1 if panel == 1, msymbol(none) mlabel(lm) mlabpos(9) mlabcolor("$BG") mlabsize(vlarge)), ///
    text(3.45 0 "The other horse", placement(e) color("$RUST") size(medium)) text(3.45 1 "Best mover", placement(w) color("$GREEN") size(medium)) ///
    ylabel(3 "Top submission" 2 "Top rider mark" 1 "Top impulsion", angle(0) labcolor("$INK") labsize(medlarge) noticks nogrid) xlabel(, nogrid) ///
    yscale(range(0.1 3.6) lcolor(none)) xscale(range(0 1) off) xtitle("") ytitle("") legend(off) ///
    title("Best mover vs. each top mark", size(medlarge) color("$INK") pos(11) justification(left)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p2c1, replace) nodraw
twoway (rbar right one y if panel == 2, horizontal barwidth(0.56) color("$GREEN") lcolor("$BG")) ///
       (rbar zero other y if panel == 2, horizontal barwidth(0.56) color("$RUST") lcolor("$BG")) ///
       (scatter y x0 if panel == 2, msymbol(none) mlabel(lo) mlabpos(3) mlabcolor("$BG") mlabsize(vlarge)) ///
       (scatter y x1 if panel == 2, msymbol(none) mlabel(lm) mlabpos(9) mlabcolor("$BG") mlabsize(vlarge)) ///
       (pcarrowi 0.32 .47 0.66 .66, lcolor("$GREEN") mcolor("$GREEN")), ///
    text(3.45 0 "Top submission", placement(e) color("$RUST") size(medium)) text(3.45 1 "Best mover", placement(w) color("$GREEN") size(medium)) ///
    text(0.3 0 "{it:now the best mover}" "{it:usually places higher}", placement(e) justification(left) color("$GREEN") size(medium)) ///
    ylabel(3 "Half a mark" 2 "1 mark" 1 "1.5+ marks", angle(0) labcolor("$INK") labsize(medlarge) noticks nogrid) xlabel(, nogrid) ///
    yscale(range(0.1 3.6) lcolor(none)) xscale(range(0 1) off) xtitle("") ytitle("") legend(off) ///
    title("How far ahead is the best mover on gaits?", size(medlarge) color("$INK") pos(11) justification(left)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p2c2, replace) nodraw
graph combine p2c1 p2c2, rows(1) imargin(small) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Top submission beats the best mover 2 to 1}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("When they are different horses, who places higher?", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Best mover = top gaits mark. Ties for a top mark left out. In the other 1-2% the two horses tied." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    caption(`"{fontface "Lora":The exception: a best mover who is 1.5 or more marks ahead on gaits.}"', size(medium) color("$RUST") pos(7)) ///
    xsize(16) ysize(9)
quietly graph export "$figs/part2_2_can_another_mark_beat_the_best_mover.png", replace width(2000)
restore

/******************************************************************************
  D  BEST MOVER VS BEST TEST (text)
******************************************************************************/
use "$data/sheets_part1.dta", clear
keep if mmx > 0
foreach v in gaits movpct {
    bysort cj: egen double t_`v' = max(`v')
    gen byte is_`v' = `v' == t_`v'
    bysort cj: egen n_`v' = total(is_`v')
}
preserve
keep if is_gaits & n_gaits == 1
keep cj sheet jpct gaits movpct
rename (sheet jpct gaits movpct) (g_sheet g_jpct g_gaits g_mov)
tempfile bg
quietly save `bg'
restore
keep if is_movpct & n_movpct == 1
keep cj sheet jpct gaits movpct
rename (sheet jpct gaits movpct) (m_sheet m_jpct m_gaits m_mov)
merge 1:1 cj using `bg', keep(match) nogenerate
count
gen byte same = g_sheet == m_sheet
summarize same, meanonly
display as text "classes " %7.0fc _N ": best mover rode the best test " %5.3f r(mean)
keep if !same
gen byte mw = m_jpct > g_jpct
gen byte gw = g_jpct > m_jpct
summarize mw, meanonly
display as text "when they differ (" %5.0fc _N " classes): best test higher " %5.3f r(mean)
summarize gw, meanonly
display as text "                              best mover higher " %5.3f r(mean)
display as text "Expect: 16,205 classes; same 0.690; differ 5,018: best test 0.903, best mover 0.075"
gen double gl = g_gaits - m_gaits
gen double ml = m_mov - g_mov
gen mlb = cond(ml <= 1, 1, cond(ml <= 2, 2, cond(ml <= 3, 3, 4)))   // under 1 / 1-2 / 2-3 / 3+ points
gen glb = cond(gl <= 0.5, 1, cond(gl <= 1, 2, 3))
table mlb glb, contents(mean gw n gw) format(%5.3f)
display as text "Expect (best mover still higher): movements gap under 1: 0.269 (gaits lead 0.5), 0.396 (lead 1); 1-2: 0.034, 0.074; 2-3: 0.002, 0.007; 3+: 0, 0"

/******************************************************************************
  E  TAKE ONE BOX OFF THE SHEET: DOES THE WINNER CHANGE? (text)
******************************************************************************/
use "$data/sheets_part1.dta", clear
keep if !missing(imp, subm, ridermk, movpct)
gen double cpts = pts - mpts
gen double rpts = cpts - gaits - 2 * imp - 2 * subm        // the rider lines (and harmony, where a test has it)
gen double rmx  = mx - mmx - 50
keep if rmx > 0 & rpts > 0 & rpts <= rmx
* one judge per ride, classes with 3+ horses, one clear winner
bysort ride: gen nride = _N
keep if nride == 1
bysort cls: gen ncls = _N
keep if ncls >= 3
gen double cur = pts / mx
bysort cls: egen double topc = max(cur)
gen byte win = cur == topc
bysort cls: egen nwin = total(win)
keep if nwin == 1
egen tagk = tag(cls)
count if tagk
display as text "Expect: 21,923 classes"
gen double new1 = (pts - gaits) / (mx - 10)
gen double new2 = (pts - 2 * imp) / (mx - 20)
gen double new3 = (pts - 2 * subm) / (mx - 20)
gen double new4 = (pts - rpts) / (mx - rmx)
local nm1 "gaits"
local nm2 "impulsion"
local nm3 "submission"
local nm4 "rider marks"
forvalues i = 1/4 {
    gen double wn = new`i' if win
    bysort cls: egen double wnew = max(wn)
    gen double on = new`i' if !win
    bysort cls: egen double bestother = max(on)
    gen byte lost = bestother > wnew
    summarize lost if tagk, meanonly
    display as text "without `nm`i'': the winner loses first place in " %5.2f 100 * r(mean) "% of classes"
    drop wn wnew on bestother lost
}
display as text "Expect: gaits 0.32%, impulsion 1.56%, submission 1.63%, rider marks 0.92%"

/******************************************************************************
  F  HOW CLOSELY EACH BOX GOES WITH THE MOVEMENTS (text)
******************************************************************************/
use "$data/sheets_part1.dta", clear
keep if !missing(imp, subm, ridermk) & mmx > 0
foreach v in gaits imp subm ridermk movpct {
    bysort cj: egen double mn_`v' = mean(`v')
    gen double c_`v' = `v' - mn_`v'
}
foreach b in gaits imp subm ridermk {
    quietly correlate c_`b' c_movpct
    display as text "`b' vs movements (same class and judge): " %5.3f r(rho)
}
display as text "Expect: gaits 0.600, imp 0.756, subm 0.807, ridermk 0.809"

/******************************************************************************
  G  CAN A 6 MOVER SCORE 70%? FINAL SCORE AT EACH MARK (chart 1b)
******************************************************************************/
use "$data/sheets_part1_all.dta", clear
keep if !missing(imp, subm, ridermk) & mmx > 0
* same half-point rounding as section A (halves to the even half point), 5.5 or less / 8 or more
foreach b in gaits imp subm ridermk {
    gen double x2 = `b' * 2
    gen double r2 = round(x2)
    replace r2 = cond(mod(floor(x2), 2) == 0, floor(x2), floor(x2) + 1) if abs(x2 - floor(x2) - 0.5) < 1e-9
    gen double r_`b' = min(max(r2 / 2, 5.5), 8)
    drop x2 r2
}
gen byte ge70 = jpct >= 70
gen byte ge63 = jpct >= 63
foreach b in gaits imp subm ridermk {
    display as text _n "`b': median final % and share 70%+ at each mark"
    tabstat jpct ge70, by(r_`b') statistics(n p50 mean) format(%7.3f) nototal
}
display as text "Expect gaits (median, share 70+): 5.5- 55.400 .001, 6 58.448 .001, 6.5 61.528 .004, 7 64.512 .049, 7.5 68.205 .313, 8+ 71.154 .630"
display as text "Expect imp:   5.5- 56.207 .000, 6 60.714 .000, 6.5 64.286 .009, 7 67.738 .197, 7.5 71.351 .698, 8+ 74.138 .888"
display as text "Expect subm:  5.5- 57.949 .000, 6 62.361 .002, 6.5 65.694 .033, 7 69.028 .362, 7.5 72.400 .838, 8+ 74.655 .942"
display as text "Expect rider: 5.5- 54.615 .000, 6 60.143 .000, 6.5 62.976 .003, 7 66.351 .103, 7.5 70.606 .604, 8+ 73.056 .876"
count if gaits == 6
local n6 = r(N)
count if gaits == 6 & ge70
display as text "gaits 6.0: " r(N) " of " `n6' " sheets at 70%+.  Expect: 16 of 19,989"
gen byte ge60 = jpct >= 60
summarize ge60 if gaits == 6, meanonly
display as text "gaits 6.0: share at 60%+ " %6.4f r(mean) ".  Expect: 0.3526 (all classes, 19,989 sheets)"
* share at 60% and 63% at every gaits mark (cover chart, and the 6 and 7 mover lines in the text)
tabstat ge60 ge63 if !missing(jpct), by(r_gaits) statistics(n mean) format(%7.4f) nototal
display as text "Expect gaits share 60+: 5.5- 0.1352, 6 0.3526, 6.5 0.6701, 7 0.8710, 7.5 0.9716, 8+ 0.9899"
display as text "Expect gaits share 63+: 5.5- 0.0327, 6 0.1085, 6.5 0.3304, 7 0.6567, 7.5 0.9064, 8+ 0.9646"
summarize jpct if gaits == 6, detail
display as text "gaits 6.0: 90th percentile " %6.3f r(p90) ".  Expect: 63.148"
foreach v in imp subm ridermk movpct {
    summarize `v' if gaits == 6 & ge70, meanonly
    display as text "  those tests, average `v' " %6.2f r(mean)
}
display as text "Expect: imp 6.97, subm 7.34, ridermk 7.34, movpct 71.1"
* chart 1b: middle 80% (10th to 90th percentile) and median at each mark, one panel per box
preserve
keep sheet jpct r_gaits r_imp r_subm r_ridermk
rename (r_gaits r_imp r_subm r_ridermk) (r1 r2 r3 r4)
reshape long r, i(sheet) j(box)
gen byte ge70 = jpct >= 70
collapse (p10) p10=jpct (p50) p50=jpct (p90) p90=jpct (mean) ge70, by(box r)
gen x = 2 * (r - 5.5) + 1
gen lab = cond(ge70 < 0.0005, "0%", cond(ge70 < 0.01, string(100 * ge70, "%3.1f") + "%", string(100 * ge70, "%3.0f") + "%"))
gen ylab = p90 + 1.2
label define boxl2 1 "Gaits" 2 "Impulsion" 3 "Submission" 4 "Rider"
label values box boxl2
twoway (rbar p10 p90 x, barwidth(0.22) color("$RUST%40") lwidth(none)) ///   // bars end exactly at the 10th and 90th percentiles
       (scatter p50 x, msymbol(circle) msize(medlarge) mcolor("$RUST") mlcolor("$BG")) ///
       (scatter ylab x, msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$INK") mlabsize(vsmall)), ///
    yline(70, lcolor("$GREY") lpattern(dash)) ///
    by(box, rows(1) note("") legend(off) graphregion(color("$BG")) ///
       title(`"{fontface "Lora":A 6 on gaits almost never scores 70%. A 7 on gaits is an ordinary test.}"', size(large) color("$INK") pos(11) justification(left)) ///
       subtitle("Final score from that judge by the mark in each box. Bars: middle 80% of tests; dots: median test", size(medsmall) color("$GREY") pos(11) justification(left)) ///
       caption("How to read this chart: Each panel is one collective mark, and the bottom x-axis shows the mark the rider got. Each bar shows the distribution" ///
               "of test scores based on each collective mark. The bar covers the middle 80% of tests: 1 in 10 scored above the top of the bar, and 1 in 10 below" ///
               "the bottom. The dot is the typical test (the median): half scored above it, half below. The dashed line is 70%. The number above each bar is" ///
               "the share of tests with that mark that scored 70% or more. Marks rounded to the nearest half point." ///
               "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7))) ///
    subtitle(, color("$INK") fcolor("$BG") lcolor("$BG") size(medsmall)) ///
    xlabel(1 "5.5-" 2 "6" 3 "6.5" 4 "7" 5 "7.5" 6 "8+", labcolor("$GREY") noticks nogrid labsize(small)) ///
    ylabel(45(5)80, angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
    yscale(range(45 81) lcolor(none)) xscale(range(0.4 6.6) lcolor("$GRID")) ///
    xtitle("Mark in that box", color("$GREY") size(small)) ytitle("Final score from that judge (%)", color("$GREY") size(small)) ///
    legend(off) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part1_1b_scores_at_each_mark.png", replace width(1920)
restore
* the horse's usual gaits mark at OTHER shows (3+ sheets elsewhere)
* show: source A "h" + show id (any year); source B the first part of the class key
gen show = "h" + show_id if src == "a"
replace show = ustrregexs(1) if src == "b" & ustrregexm(cls, "^(s[^_]*)_")
bysort hk show: egen double s_show = total(gaits)
bysort hk show: gen n_show = _N
bysort hk: egen double s_all = total(gaits)
bysort hk: gen n_all = _N
gen double rep = (s_all - s_show) / (n_all - n_show)
gen nother = n_all - n_show
keep if nother >= 3
gen band = 1*(rep < 6.25) + 2*inrange(rep, 6.25, 6.6 - 1e-9) + 3*inrange(rep, 6.6, 6.9 - 1e-9) + ///
           4*inrange(rep, 6.9, 7.1 - 1e-9) + 5*inrange(rep, 7.1, 7.4 - 1e-9) + 6*(rep >= 7.4)
label define bandl 1 "under 6.25" 2 "6.25-6.5" 3 "6.6-6.9" 4 "about 7.0" 5 "7.1-7.4" 6 "7.4+"
label values band bandl
egen tagh70 = tag(band hk) if ge70
tabstat ge63 ge70, by(band) statistics(n mean) format(%6.3f)
tab band if tagh70 == 1
display as text "Expect share 63%+ by usual gaits: under 6.25 .198 (consistent 6 movers), 6.25-6.5 .317, 6.6-6.9 .486, 7.0 .643, 7.1-7.4 .789, 7.4+ .903"
display as text "Expect share 70%+ by usual gaits: under 6.25 .005 (3,759 sheets; 18 horses with a 70), 6.25-6.5 .011, 6.6-6.9 .035, 7.0 .081, 7.1-7.4 .197, 7.4+ .393"

/******************************************************************************
  H  WHICH COLLECTIVE MARK MATTERS MOST FOR THE FINAL SCORE? (Part 2, chart 3)
     Same class, same judge (everything demeaned within class x judge).
     (1) the final % is the sum of its parts; each part's share of the spread
         = cov(part, final) / var(final). Shares add to 1.
     (2) R2 of the final % on the four marks, split by dominance analysis:
         each mark's average gain in R2 when added, over all subsets of the others.
******************************************************************************/
use "$data/sheets_part1.dta", clear
keep if !missing(imp, subm, ridermk) & mmx > 0
gen double p_mov   = 100 * mpts / mx
gen double p_gaits = 100 * gaits / mx
gen double p_imp   = 200 * imp / mx
gen double p_subm  = 200 * subm / mx
gen double p_rider = jpct - p_mov - p_gaits - p_imp - p_subm   // rider lines (and harmony on 2013-14 tests)
foreach v in jpct p_mov p_gaits p_imp p_subm p_rider gaits imp subm ridermk {
    bysort cj: egen double m_`v' = mean(`v')
    gen double d_`v' = `v' - m_`v'
    drop m_`v'
}
quietly summarize d_jpct
local vy = r(Var)
foreach p in p_mov p_gaits p_imp p_subm p_rider {
    quietly correlate d_`p' d_jpct, covariance
    local sh_`p' = r(cov_12) / `vy'
    display as text "`p': share of the within-class spread in final % " %6.4f `sh_`p''
}
display as text "Expect: p_mov 0.7889, p_gaits 0.0199, p_imp 0.0573, p_subm 0.0760, p_rider 0.0580"
* dominance analysis over the 15 subsets of the four marks (no constant: everything is demeaned)
local B "gaits imp subm ridermk"
forvalues m = 1/15 {
    local vars ""
    local k 0
    foreach b of local B {
        local ++k
        if mod(floor(`m' / 2^(`k' - 1)), 2) local vars "`vars' d_`b'"
    }
    quietly regress d_jpct `vars', noconstant
    tempvar e
    quietly predict double `e', residuals
    quietly summarize `e'
    scalar R2_`m' = 1 - r(Var) / `vy'
    drop `e'
}
scalar R2_0 = 0
local k 0
foreach b of local B {
    local ++k
    local bit = 2^(`k' - 1)
    * average over subset sizes 0-3 of the average gain within each size
    forvalues s = 0/3 {
        scalar g_`s' = 0
        scalar c_`s' = 0
    }
    forvalues m = 0/15 {
        if mod(floor(`m' / `bit'), 2) == 0 {
            local sz = mod(`m', 2) + mod(floor(`m' / 2), 2) + mod(floor(`m' / 4), 2) + mod(floor(`m' / 8), 2)
            scalar g_`sz' = g_`sz' + R2_`=`m' + `bit'' - R2_`m'
            scalar c_`sz' = c_`sz' + 1
        }
    }
    scalar dom_`b' = (g_0 / c_0 + g_1 / c_1 + g_2 / c_2 + g_3 / c_3) / 4
}
display as text "R2 of the four marks " %6.4f R2_15 ".  Expect: 0.8808"
foreach b of local B {
    display as text "`b': dominance share of R2 " %6.4f dom_`b' / R2_15
}
display as text "Expect: gaits 0.1366, imp 0.2446, subm 0.3236, ridermk 0.2952"
regress d_jpct d_gaits d_imp d_subm d_ridermk, noconstant
display as text "Expect per +1 mark (others fixed): gaits 1.370, imp 2.109, subm 2.879, ridermk 2.781"
* Part 2 chart 3. Left: the shares above x 5 = average points out of a 5-point gap (a 65% vs a 60%). Right: share of what the four marks predict.
local r2pct = string(100 * R2_15, "%3.0f")
clear
set obs 9
gen byte panel = 1 + (_n > 5)
gen byte y = cond(_n <= 5, 6 - _n, 10 - _n)
gen double v = .
replace v = 5 * `sh_p_mov'   in 1
replace v = 5 * `sh_p_subm'  in 2
replace v = 5 * `sh_p_imp'   in 3
replace v = 5 * `sh_p_rider' in 4
replace v = 5 * `sh_p_gaits' in 5
replace v = 100 * dom_subm / R2_15    in 6
replace v = 100 * dom_ridermk / R2_15 in 7
replace v = 100 * dom_imp / R2_15     in 8
replace v = 100 * dom_gaits / R2_15   in 9
gen lab = cond(panel == 1, string(v, "%3.1f"), string(v, "%3.0f") + "%")
list panel y v lab, noobs
display as text "Expect left (points of 5): movements 3.9, submission 0.4, impulsion 0.3, rider marks 0.3, gaits 0.1"
display as text "Expect right (%): submission 32, rider marks 30, impulsion 24, gaits 14"
twoway (bar v y if panel == 1 & y == 5, horizontal base(0) color("223 205 149") barwidth(0.56)) ///
       (bar v y if panel == 1 & inrange(y, 2, 4), horizontal base(0) color("$RUST") barwidth(0.56)) ///
       (bar v y if panel == 1 & y == 1, horizontal base(0) color("$GREEN") barwidth(0.56)) ///
       (scatter y v if panel == 1 & y == 5, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("143 115 39") mlabsize(vlarge)) ///
       (scatter y v if panel == 1 & inrange(y, 2, 4), msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$RUST") mlabsize(vlarge)) ///
       (scatter y v if panel == 1 & y == 1, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$GREEN") mlabsize(vlarge)) ///
       (pcarrowi 1.55 1.7 1.1 0.95, lcolor("$GREEN") mcolor("$GREEN")), ///
    text(1.7 1.75 "{it:gaits counts x1,}" "{it:submission counts x2}", placement(e) justification(left) color("$GREEN") size(medium)) ///
    ylabel(5 "The movements" 4 "Submission" 3 "Impulsion" 2 "Rider marks" 1 "{bf:Gaits}", angle(0) labcolor("$INK") labsize(medlarge) noticks nogrid) xlabel(, nogrid) ///
    yscale(range(0.5 5.5) lcolor(none)) xscale(range(0 5) off) xtitle("") ytitle("") legend(off) ///
    title("One gets a 65%, the other a 60%." "Where do the 5 points come from?", size(medlarge) color("$INK") pos(11) justification(left)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p2h1, replace) nodraw
twoway (bar v y if panel == 2 & y > 1, horizontal base(0) color("$RUST") barwidth(0.45)) ///
       (bar v y if panel == 2 & y == 1, horizontal base(0) color("$GREEN") barwidth(0.45)) ///
       (scatter y v if panel == 2 & y > 1, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$RUST") mlabsize(vlarge)) ///
       (scatter y v if panel == 2 & y == 1, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$GREEN") mlabsize(vlarge)), ///
    ylabel(4 "Submission" 3 "Rider marks" 2 "Impulsion" 1 "{bf:Gaits}", angle(0) labcolor("$INK") labsize(medlarge) noticks nogrid) xlabel(, nogrid) ///
    yscale(range(0.5 4.5) lcolor(none)) xscale(range(0 42) off) xtitle("") ytitle("") legend(off) ///
    title("If you only saw the collective marks," "which is the best clue to the score?", size(medlarge) color("$INK") pos(11) justification(left)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p2h2, replace) nodraw
graph combine p2h1 p2h2, rows(1) imargin(small) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":After the movements, submission matters most}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Two horses, same class, same judge", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Left: average for a 5-point gap. Right: the four marks together predict `r2pct'% of the gap in final scores; the bars split that and add up to 100%." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    caption(`"{fontface "Lora":Gaits matters least: only 0.1 points of a 5-point gap.}"', size(medium) color("$RUST") pos(7)) ///
    xsize(16) ysize(9)
quietly graph export "$figs/part2_3_which_mark_matters_most.png", replace width(2000)

/******************************************************************************
  I  DOES THIS HOLD IN THE OLD FEI TESTS? (Part 1, chart 3)
     US FEI-level sheets 2013-2017, before the FEI dropped the paces, impulsion
     and submission marks (January 2018): PSG, Intermediate I and II, Grand Prix,
     junior/young rider/pony tests and tests of choice. Regular tests only: no
     freestyles, no para tests, no sheet with a choreography line. Sheets need one
     paces mark and all four collective marks. Rides whose marks don't add up to
     the published score (judges' average within 0.5) are left out: about 6% of
     rides, mostly misread lines.
******************************************************************************/
global GOLD  "224 180 106"
global BAND  "233 227 214"
tempfile p1iyr p1iacc
local first 1
forvalues y = 2013/2017 {
    display as text "reading FEI-level sheets, `y'"
    read_a `y'
    gen long k = _n                                    // order of the lines on the sheet
    quietly drop if inlist(level, "Intro", "Trn", "1st", "2nd", "3rd", "4th")
    gen int yr = `y'
    keep yr k show_id class_id class_name ride_control_id horse ride_total_pct movement coefficient judge?_name judge?_position judge?_score
    local js ""
    forvalues j = 1/7 {                                // which judge columns this year's file has
        capture confirm variable judge`j'_score
        if _rc == 0 local js `js' `j'
    }
    quietly save `p1iyr', replace
    foreach j of local js {
        quietly use yr k show_id class_id class_name ride_control_id horse ride_total_pct movement coefficient ///
            judge`j'_position judge`j'_name judge`j'_score using `p1iyr', clear
        rename (judge`j'_position judge`j'_name judge`j'_score) (pos judge mark_s)
        quietly drop if ustrtrim(mark_s) == ""
        if `first' == 0 quietly append using `p1iacc'
        quietly save `p1iacc', replace
        local first 0
    }
}
quietly use `p1iacc', clear
* freestyles and para classes, from the class name (a "Grand Prix for Kur" is a regular test)
gen nm = ustrlower(class_name)
gen byte isfs = ustrregexm(nm, "^(.*?)(k[uü]r\b|freestyle|to music|musical)")
gen bef = ustrregexs(1) if ustrregexm(nm, "^(.*?)(k[uü]r\b|freestyle|to music|musical)")
quietly replace isfs = 0 if ustrregexm(bef, "\bfor\b")
gen byte ispara = ustrregexm(nm, "\bgrade\s*(i{1,3}|iv|v|[1-5])\b|\bpara\b")
quietly drop if isfs | ispara
gen cls   = "h" + string(yr) + "_" + show_id + "_" + class_id
gen ride  = cls + "_" + ride_control_id
gen sheet = ride + "_" + pos
gen m = ustrlower(ustrtrim(movement))
gen byte ch = ustrregexm(ustrlower(movement), "choreograph")
bysort sheet: egen byte chor = max(ch)
quietly drop if chor == 1                              // a freestyle whose class name does not say so
gen double mark = real(mark_s)
gen double coef = real(coefficient)
gen byte miss = missing(mark)
bysort sheet: egen nmiss = total(miss)
quietly drop if nmiss > 0                              // a sheet with a missing or unreadable mark
gen box = cond(ustrregexm(m, "^(paces|gaits)"), "gaits", cond(ustrregexm(m, "^impulsion"), "imp", ///
          cond(ustrregexm(m, "^submission"), "subm", cond(ustrregexm(m, "^riders?\b|^rider.s\b"), "ridermk", ""))))
gen byte iscol = box != "" | ustrregexm(m, "^(harmony|general)")
gen double pts  = mark * coef
gen double mx   = 10 * coef
gen double mpts = cond(iscol, 0, pts)
gen double mmx  = cond(iscol, 0, mx)
gen byte isg = box == "gaits"
gen double g      = mark if box == "gaits"
gen double v_imp  = mark if box == "imp"
gen double v_subm = mark if box == "subm"
gen double v_rid  = mark if box == "ridermk"
gen double tot = real(subinstr(ride_total_pct, "%", "", .))
sort sheet k
collapse (sum) pts mx mpts mmx ng=isg (firstnm) gaits=g (mean) imp=v_imp subm=v_subm ridermk=v_rid (first) tot yr cls judge horse, by(sheet)
quietly keep if ng == 1 & !missing(imp, subm, ridermk)
gen double p100 = 100 * pts
gen double jpct = p100 / mx                            // this judge's % from the marks
gen double movpct = 100 * mpts / mmx
quietly keep if inrange(jpct, 30, 95) & gaits >= 4
gen ride = ustrregexra(sheet, "_[^_]*$", "")
bysort ride: egen double rmean = mean(jpct)
quietly count if abs(rmean - tot) > 0.5 | missing(tot)
display as text "sheets on rides whose marks don't match the published score: " r(N)
quietly keep if abs(rmean - tot) <= 0.5 & !missing(tot)
count
display as text "Expect: 10,753 FEI-level sheets, 2013-2017"
quietly save "$data/sheets_fei_2013_17.dta", replace      // for section J
gen double r_g = min(gaits, 8)
tab r_g
display as text "Expect share of all sheets: 6 8.97, 6.5 23.14, 7 54.92, 7.5 8.64, 8+ 3.34"
count if gaits >= 9
display as text "Expect: 1 sheet with a 9 or more on gaits"
gen byte ge63 = jpct >= 63
gen byte ge70 = jpct >= 70
tabstat ge63 ge70 if r_g >= 6, by(r_g) statistics(n mean) format(%6.4f) nototal
display as text "Expect (share 63%+, 70%+): 6 .1310 .0000 (962 sheets), 6.5 .3300 .0032, 7 .6647 .0314, 7.5 .9245 .2621, 8+ .9749 .5838"
gen byte s75 = subm >= 7.5
gen byte r75 = floor(ridermk * 2 + 1e-9) / 2 >= 7.5
summarize s75, meanonly
display as text "7.5 or more on submission: " %5.3f r(mean) ".  Expect: 0.017"
summarize r75, meanonly
display as text "7.5 or more on rider (half point below): " %5.3f r(mean) ".  Expect: 0.123"
* chart 3: by gaits mark, how often it is given / reached 63% / reached 70%
quietly count
local nfei = r(N)
local nfeis : display %9.0fc `nfei'
local nfeis = strtrim("`nfeis'")
gen byte one = 1
preserve
collapse (sum) n=one (mean) v2=ge63 v3=ge70 if r_g >= 6, by(r_g)
gen double v1 = n / `nfei'
reshape long v, i(r_g) j(panel)
gen row = 6 - (2 * (r_g - 6) + 1)                     // Gaits 6 on top
gen double full = 1
gen lab = cond(v < 0.001, "~0%", cond(v < 0.01, string(100 * v, "%3.1f") + "%", string(100 * v, "%3.0f") + "%"))
gen double vp = 100 * v
gen double fp = 100
gen double xl = vp + 2
label define p1ipan 1 "How often it was given" 2 "Reached 63%" 3 "Reached 70%"
label values panel p1ipan
gen double v_g = vp if panel == 1
gen double v_o = vp if panel == 2
gen double v_r = vp if panel == 3
twoway (bar fp row, horizontal base(0) color("$BAND") barwidth(0.62)) ///
       (bar v_g row, horizontal base(0) color("$GREEN") barwidth(0.62)) ///
       (bar v_o row, horizontal base(0) color("$GOLD") barwidth(0.62)) ///
       (bar v_r row, horizontal base(0) color("$RUST") barwidth(0.62)) ///
       (scatter row xl, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$INK") mlabsize(medium)), ///
    by(panel, rows(1) note("") legend(off) graphregion(color("$BG")) ///
       title(`"{fontface "Lora":In the old FEI tests, a 6 on gaits almost never reached 70%}"', size(large) color("$INK") pos(11) justification(left)) ///
       subtitle("US FEI-level tests from before the gaits box was dropped (2013-2017), by the gaits mark", size(medsmall) color("$GREY") pos(11) justification(left)) ///
       caption("FEI = PSG, Intermediate I and II, Grand Prix and junior/young rider/pony tests; freestyles and para tests left out. Final score = that judge's score from the marks." ///
               "Source: publicly available score sheets from select recognized US shows, 2013-2017 (`nfeis' FEI-level judges' sheets).", size(vsmall) color("$GREY") pos(7))) ///
    subtitle(, color("$INK") fcolor("$BG") lcolor("$BG") size(medsmall)) ///
    ylabel(5 "Gaits 6" 4 "Gaits 6.5" 3 "Gaits 7" 2 "Gaits 7.5" 1 "Gaits 8+", angle(0) noticks nogrid labcolor("$INK") labsize(medium)) ///
    xlabel(none) xscale(range(0 125) lcolor(none)) yscale(lcolor(none)) xtitle("") ytitle("") ///
    legend(off) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part1_3_old_fei_tests_by_gaits_mark.png", replace width(1920)
restore

/******************************************************************************
  J  DOES THE TOP MARK WIN IN THE OLD FEI TESTS? (Part 2, section 5, chart 4)
     Same old FEI sheets as section I, but only classes where the judge saw two
     or more horses (as in the rest of Part 2). Same checks as sections B, C and F.
     95% ranges: standard errors clustered by class.
******************************************************************************/
use "$data/sheets_fei_2013_17.dta", clear
gen hk = ustrlower(ustrtrim(horse))
quietly drop if judge == "" | hk == ""
gen cj = cls + "|" + judge
egen byte tagh = tag(cj hk)
bysort cj: egen nh = total(tagh)
quietly keep if nh >= 2
drop tagh nh
bysort cj: gen n = _N
egen long clsid = group(cls)
egen byte tagcj = tag(cj)
count
display as text "Expect: 9,970 FEI-level sheets in classes with 2+ horses"
count if tagcj == 1
display as text "Expect: 1,744 classes (one judge's sheets each)"
bysort cj: egen double topj = max(jpct)
gen byte jwin = jpct >= topj - 1e-9
gen double luck = 1 / n
foreach b in gaits imp subm ridermk {
    bysort cj: egen double top_`b' = max(`b')
    gen byte istop_`b' = `b' >= top_`b' - 1e-9
    bysort cj: egen ntop_`b' = total(istop_`b')
    gen byte sole_`b' = istop_`b' & ntop_`b' == 1
}
tempfile p2j p2jg
quietly postfile P2J byte panel str12 box double(m lo hi luck) long classes using `p2j', replace
foreach b in gaits imp subm ridermk {
    summarize luck if sole_`b' == 1, meanonly
    local lk = r(mean)
    quietly regress jwin if sole_`b' == 1, vce(cluster clsid)
    local m = _b[_cons]
    local h = invttail(e(df_r), .025) * _se[_cons]
    local k = e(N)
    display as text "`b': top mark wins " %6.4f `m' " (" %5.3f `m' - `h' " to " %5.3f `m' + `h' ")  luck " %5.3f `lk' "  classes " %5.0fc `k'
    post P2J (1) ("`b'") (`m') (`m' - `h') (`m' + `h') (`lk') (`k')
}
display as text "Expect: gaits 0.7475 (0.715-0.780) luck 0.299, 792 classes"
display as text "Expect: imp 0.8212 (0.795-0.847) luck 0.301, 945 classes"
display as text "Expect: subm 0.8725 (0.851-0.894) luck 0.307, 988 classes"
display as text "Expect: ridermk 0.8777 (0.857-0.899) luck 0.300, 989 classes"
* classes with 9 or more horses
summarize jwin if sole_gaits == 1 & n >= 9, meanonly
display as text "9+ horses: top gaits wins " %5.3f r(mean) " (" r(N) " classes).  Expect: 0.732 (149 classes)"
* how closely each box goes with the movements, within a class
preserve
foreach v in gaits imp subm ridermk movpct {
    bysort cj: egen double mean_`v' = mean(`v')
    gen double d_`v' = `v' - mean_`v'
}
foreach b in gaits imp subm ridermk {
    quietly correlate d_`b' d_movpct
    display as text "`b' with the movements, same class and judge: " %5.3f r(rho)
}
display as text "Expect: gaits 0.592, imp 0.760, subm 0.786, ridermk 0.803"
restore
* the best mover against the top horse on another box, when they are different horses
preserve
quietly keep if sole_gaits == 1
keep cj sheet jpct
rename (sheet jpct) (g_sheet g_jpct)
quietly save `p2jg'
restore
foreach b in imp subm ridermk {
    preserve
    quietly keep if sole_`b' == 1
    keep cj clsid sheet jpct
    rename (sheet jpct) (o_sheet o_jpct)
    quietly merge 1:1 cj using `p2jg', keep(match) nogenerate
    quietly drop if o_sheet == g_sheet
    gen byte gh = g_jpct > o_jpct + 1e-9
    gen byte oh = o_jpct > g_jpct + 1e-9
    summarize gh, meanonly
    local g = r(mean)
    quietly regress oh, vce(cluster clsid)
    local m = _b[_cons]
    local h = invttail(e(df_r), .025) * _se[_cons]
    local k = e(N)
    display as text "gaits vs `b': " %4.0f `k' " classes; `b' horse higher " %6.4f `m' " (" %5.3f `m' - `h' " to " %5.3f `m' + `h' "), best mover higher " %5.3f `g'
    post P2J (2) ("`b'") (`m') (`m' - `h') (`m' + `h') (.) (`k')
    restore
}
postclose P2J
display as text "Expect: imp 85 classes 0.6588 (0.554-0.764), best mover 0.318"
display as text "Expect: subm 143 classes 0.6993 (0.623-0.776), best mover 0.294"
display as text "Expect: ridermk 110 classes 0.6909 (0.601-0.781), best mover 0.300"
* Part 2 chart 4: two dot panels, 95% ranges run through the dots
quietly use `p2j', clear
gen y = cond(box == "gaits", 4, cond(box == "subm", 3, cond(box == "imp", 2, 1)))
gen lab = string(100 * m, "%3.0f") + "%"
gen double xl = hi + .01
quietly summarize luck if panel == 1
local lk = r(mean)
local lks = string(100 * `lk', "%3.0f")
display as text "luck, average of the four marks: `lks'%   Expect: 30%"
quietly summarize lo if panel == 2 & box == "ridermk"
local rlo = r(mean)
twoway (rspike lo hi y if panel == 1 & y == 4, horizontal lcolor("$GREEN%50") lwidth(thick)) (scatter y m if panel == 1 & y == 4, msymbol(circle) msize(large) mcolor("$GREEN")) (scatter y xl if panel == 1 & y == 4, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$GREEN") mlabsize(vlarge)) ///
       (rspike lo hi y if panel == 1 & y < 4, horizontal lcolor("$RUST%50") lwidth(thick)) (scatter y m if panel == 1 & y < 4, msymbol(circle) msize(large) mcolor("$RUST")) (scatter y xl if panel == 1 & y < 4, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$RUST") mlabsize(vlarge)), ///
    xline(`lk', lcolor("$INK") lpattern(dash)) text(4.6 `lk' "{it:just luck: `lks'%}", placement(c) color("$INK") size(medium) box fcolor("$BG") lcolor("$BG")) ///
    ylabel(4 "{bf:Top gaits mark}" 3 "Top submission" 2 "Top impulsion" 1 "Top rider mark", angle(0) labcolor("$INK") labsize(medlarge) noticks nogrid) ///
    xlabel(0 "0%" .25 "25%" .5 "50%" .75 "75%" 1 "100%", labcolor("$GREY") labsize(medium) noticks glcolor("$GRID")) ///
    yscale(range(0.5 4.7) lcolor(none)) xscale(range(0 1.12) lcolor("$GRID")) xtitle("") ytitle("") legend(off) ///
    title("How often the top mark wins the class", size(medlarge) color("$INK") pos(11) justification(left)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p2j1, replace) nodraw
twoway (rspike lo hi y if panel == 2, horizontal lcolor("$RUST%50") lwidth(thick)) (scatter y m if panel == 2, msymbol(circle) msize(large) mcolor("$RUST")) (scatter y xl if panel == 2, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$RUST") mlabsize(vlarge)) ///
       (pcarrowi 1.35 .33 1 `=`rlo' - .01', lcolor("$GREY") mcolor("$GREY")), ///
    xline(.5, lcolor("$INK") lpattern(dash)) text(4.6 .5 "{it:coin flip: 50%}", placement(c) color("$INK") size(medium) box fcolor("$BG") lcolor("$BG")) ///
    text(4 .55 "{it:this is the best mover}", placement(e) color("$GREEN") size(medium)) ///
    text(1.55 .02 "{it:line = the range I'm}" "{it:fairly sure of (95%)}", placement(e) justification(left) color("$GREY") size(medium)) ///
    ylabel(4 " " 3 " " 2 " " 1 " ", angle(0) noticks nogrid) ///
    xlabel(0 "0%" .25 "25%" .5 "50%" .75 "75%" 1 "100%", labcolor("$GREY") labsize(medium) noticks glcolor("$GRID")) ///
    yscale(range(0.5 4.7) lcolor(none)) xscale(range(0 1.12) lcolor("$GRID")) xtitle("") ytitle("") legend(off) ///
    title("How often it beats the best mover", size(medlarge) color("$INK") pos(11) justification(left)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p2j2, replace) nodraw
graph combine p2j1 p2j2, rows(1) imargin(small) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Top submission beat the best mover in old FEI tests too}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("FEI tests at US shows, before the gaits box was dropped (2013-2017)", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Best mover = top gaits mark. Ties for a top mark left out." "Source: publicly available score sheets from select recognized US shows, 2013-2017, FEI levels.", size(vsmall) color("$GREY") pos(7)) ///
    caption(`"{fontface "Lora":The best mover still won about 3 classes in 4.}"', size(medium) color("$RUST") pos(7)) ///
    xsize(16) ysize(9)
quietly graph export "$figs/part2_4_old_fei_tests.png", replace width(2000)


/******************************************************************************
  PARTS 3 AND 4 START HERE
******************************************************************************/
/******************************************************************************
  PARTS 3 AND 4  BREEDS
    Part 3  Which breeds get the good gaits marks?
    Part 4  Do the other collective marks care about breed?

          P0  Breed and rider status for each sheet
          3A  What a gaits mark looks like                       (text; old chart x_)
          3B  Which breeds get the high and low marks             (charts 1, 1b, 1c, 2)
          3B also draws the breed-by-level table                 (chart 1c)
          3C  Same class, same judge: gaits vs the movements      (text)
          3D  Same rider on both kinds of horse; by rider status  (text)
          3E  How much of the spread between horses is breed      (text)
          3F  Warmblood types and finer breeds                    (chart 3)
          4A  The four boxes; average marks by finer breed        (cover table)
          4B  Which boxes show the breed gap, same test; pairs    (charts 1, 3)
          4C  Same test, by breed group                           (text)
          4D  Points of final score; score without the two boxes  (chart 2)
          4E  Same rider                                          (charts 1-4 are drawn here)
          4F  Same test, by finer breed                           (charts A2, A3)
          4G  Same horse, new rider                               (text)

  Parts 3 and 4 use every class (sheets_part1_all.dta from Part 0, the same sheets as Part 1), also
  classes where the judge saw only one horse. A same-class comparison (3C, 3D, 3F, 4B-4F) needs two
  horses, so one-horse classes add nothing there.
  Raw files for breed and rider status:
      $raw/xwalks/xwalk_breed.csv
      $raw/shows/source_a_recognized_20XX_final.csv (all years)
      $raw/shows/source_a_recognized_2026_with_breed.csv
      $raw/shows/source_c_horses_2026_batch_XX.csv (all batches)
      $raw/breeds/breed_list_archive_fixed.csv
      $raw/breeds/breed_list_2026.csv

  DEFINITIONS
    Breed group  from the horse's registered breed, mapped to warmblood /
                 pony-Iberian / other light breeds / crosses with the breed
                 crosswalk, then split into Friesian, Iberian, Pony/cob,
                 Thoroughbred, Arabian, Morgan, Quarter Horse-Paint-Appaloosa.
    Finer breed  warmblood types (Hanoverian, Oldenburg, ...) and single breeds.
    PART 3-4 GROUPS (grp3, nwf3, kind3): five warmblood TYPES are not counted as
                 warmbloods in Parts 3 and 4: American Warmblood, Dutch Harness, Irish
                 Sport Horse, German Riding Pony and warmblood cross. The first
                 three move to crosses/other; the last two were never in the
                 warmblood group. The older groups (grp, nwf), where the first
                 three are warmbloods, stay in the data but are not used here.
    Where it comes from: the breed listed for that horse in that class in the
                 source A results; otherwise any breed listing with the
                 same horse name, if all listings for that name agree.
    Status       the division in the class name (AA, Open, JR/YR); otherwise
                 the rider's division that year in this sample (JR first, then
                 AA, then Open); otherwise, for source A sheets, the
                 rider's division that year in all source A results.
    Same class, same judge   regression with class x judge fixed effects,
                 standard errors clustered by horse.
    Same test    the same, also holding the movements % fixed (cubic).
  Standard errors can differ from Python in the 4th decimal (Stata's small-
  sample factor); estimates should match to the decimals shown.
******************************************************************************/

* ---- helper programs ----------------------------------------------------------
* fixed-effects regression: demean y and x within each absorbed group (iterating
* when there are two), then OLS with no constant and horse-clustered errors.
* Leaves the regression in e(); coefficients are named _d_<x>.
capture program drop fereg
program define fereg
    syntax varlist(min=2 numeric) [if], Absorb(varlist) CLuster(varname)
    marksample touse
    capture drop _d_*
    local dl ""
    foreach v of local varlist {
        quietly gen double _d_`v' = `v' if `touse'
        local dl `dl' _d_`v'
    }
    local nfe : word count `absorb'
    local maxit = cond(`nfe' == 1, 1, 100)
    forvalues it = 1/`maxit' {
        local ch 0
        foreach f of local absorb {
            foreach d of local dl {
                tempvar m
                quietly egen double `m' = mean(`d') if `touse', by(`f')
                quietly replace `d' = `d' - `m' if `touse'
                quietly summarize `m', meanonly
                local ch = max(`ch', abs(r(min)), abs(r(max)))
                drop `m'
            }
        }
        if `ch' < 1e-8 continue, break
    }
    gettoken y xs : dl
    quietly regress `y' `xs' if `touse', noconstant vce(cluster `cluster')
end
* value labels for y from a text variable (one text per value)
capture program drop mklab
program define mklab
    args y txt
    capture label drop `y'l
    quietly levelsof `y', local(ys)
    foreach v of local ys {
        quietly levelsof `txt' if `y' == `v', local(t) clean
        label define `y'l `v' `"`t'"', add
    }
    label values `y' `y'l
end
* linear-interpolated percentile (as in Python)
capture program drop qlin
program define qlin, rclass
    syntax varname [if], p(real)
    marksample touse
    preserve
    quietly keep if `touse'
    sort `varlist'
    local n = _N
    local h = (`n' - 1) * `p' + 1
    local lo = floor(`h')
    local hi = min(`lo' + 1, `n')
    tempname q
    scalar `q' = `varlist'[`lo'] + (`h' - `lo') * (`varlist'[`hi'] - `varlist'[`lo'])   // scalar, not a macro: keeps full precision
    restore
    return scalar q = `q'
end
* breed group (fine) and finer breed (sub) from bk (lower-case breed text) and bg (crosswalk group)
capture program drop breedclass
program define breedclass
    quietly {
    gen fine = ""
    replace fine = "Warmblood"   if bg == 1
    replace fine = "Cross/other" if bg == 4
    replace fine = "Friesian"    if bg == 2 & fine == "" & ustrregexm(bk, "fries|freis|^fr$|^frie$")
    replace fine = "Iberian"     if bg == 2 & fine == "" & ustrregexm(bk, "lusit|andalus|\bpre\b|p\.r\.e|spanish|iberian|lipiz|lippiz|lipizz|^lu$|^an$|^li$|pura raza")
    replace fine = "Pony/cob"    if bg == 2 & fine == ""
    replace fine = "Thoroughbred" if bg == 3 & fine == "" & ustrregexm(bk, "thorough|throughbred|thbred|\btb\b|ottb")
    replace fine = "Arabian"     if bg == 3 & fine == "" & ustrregexm(bk, "arab|^ar$")
    replace fine = "Morgan"      if bg == 3 & fine == "" & ustrregexm(bk, "morgan|^mo$")
    replace fine = "Cross/other" if bg == 3 & fine == "" & ustrregexm(bk, "mustang")    // mustangs are not a stock breed
    replace fine = "QH/Paint/App" if bg == 3 & fine == "" & ustrregexm(bk, "quarter|\bqh|paint|apha|appal|appy|appendix|apdx|appex|pinto|stock|^ap$|spotted|aqha")
    replace fine = "Other"       if bg == 3 & fine == ""
    gen sub = ""
    * warmbloods (first match wins)
    replace sub = "Hanoverian"        if bg == 1 & sub == "" & ustrregexm(bk, "^hann?o?v[ae]r|^ha$|^han$")
    replace sub = "Oldenburg"         if bg == 1 & sub == "" & ustrregexm(bk, "^oldenb|^ol$|^old$")
    replace sub = "Dutch (KWPN)"      if bg == 1 & sub == "" & ustrregexm(bk, "^dutch warm|^kwpn|^dutch$|^kw$|^dwb$|royal dutch|^nwb|^dutch/")
    replace sub = "Dutch Harness"     if bg == 1 & sub == "" & ustrregexm(bk, "harness")
    replace sub = "Westphalian"       if bg == 1 & sub == "" & ustrregexm(bk, "^westf|^westph|^we$")
    replace sub = "Holsteiner"        if bg == 1 & sub == "" & ustrregexm(bk, "^holst")
    replace sub = "Trakehner"         if bg == 1 & sub == "" & ustrregexm(bk, "^trak")
    replace sub = "Danish"            if bg == 1 & sub == "" & ustrregexm(bk, "^danish|^da$|^dwb danish")
    replace sub = "Swedish"           if bg == 1 & sub == "" & ustrregexm(bk, "^swed")
    replace sub = "Belgian"           if bg == 1 & sub == "" & ustrregexm(bk, "^belg|^bwp")
    replace sub = "American WB"       if bg == 1 & sub == "" & ustrregexm(bk, "^american warm|^awr|^awa")
    replace sub = "Rhinelander"       if bg == 1 & sub == "" & ustrregexm(bk, "^rh[ie]i?n")
    replace sub = "Zweibrucker"       if bg == 1 & sub == "" & ustrregexm(bk, "^zwei")
    replace sub = "Canadian WB"       if bg == 1 & sub == "" & ustrregexm(bk, "^canad")
    replace sub = "Irish Sport Horse" if bg == 1 & sub == "" & ustrregexm(bk, "^irish|^ish$|^rihs")
    replace sub = "Selle Francais"    if bg == 1 & sub == "" & ustrregexm(bk, "^selle")
    replace sub = "Bavarian"          if bg == 1 & sub == "" & ustrregexm(bk, "^bavar")
    replace sub = "Brandenburg"       if bg == 1 & sub == "" & ustrregexm(bk, "^brand")
    replace sub = "Other warmblood"   if bg == 1 & sub == ""
    * ponies, Friesians, Iberians
    replace sub = "Friesian"           if bg == 2 & sub == "" & ustrregexm(bk, "fries|freis|^fr$|^frie$")
    replace sub = "Lusitano"           if bg == 2 & sub == "" & ustrregexm(bk, "lusit|^lu$")
    replace sub = "Andalusian / PRE"   if bg == 2 & sub == "" & ustrregexm(bk, "andalus|\bpre\b|p\.r\.e|spanish|pura raza")
    replace sub = "Lipizzan"           if bg == 2 & sub == "" & ustrregexm(bk, "lipiz|lippiz|lipizz")
    replace sub = "German Riding Pony" if bg == 2 & sub == "" & ustrregexm(bk, "german (riding )?pony|^grp$|deutsches reitpony")
    replace sub = "Welsh"              if bg == 2 & sub == "" & ustrregexm(bk, "welsh")
    replace sub = "Connemara"          if bg == 2 & sub == "" & ustrregexm(bk, "connem")
    replace sub = "Haflinger"          if bg == 2 & sub == "" & ustrregexm(bk, "hafl")
    replace sub = "New Forest"         if bg == 2 & sub == "" & ustrregexm(bk, "new forest")
    replace sub = "Other pony/Iberian" if bg == 2 & sub == ""
    * other light breeds
    replace sub = "Thoroughbred"  if bg == 3 & sub == "" & ustrregexm(bk, "thorough|throughbred|thbred|\btb\b|ottb")
    replace sub = "Arabian"       if bg == 3 & sub == "" & ustrregexm(bk, "arab|^ar$")
    replace sub = "Morgan"        if bg == 3 & sub == "" & ustrregexm(bk, "morgan|^mo$")
    replace sub = "Paint"         if bg == 3 & sub == "" & ustrregexm(bk, "paint|apha|pinto")
    replace sub = "Appaloosa"     if bg == 3 & sub == "" & ustrregexm(bk, "appal|appy")
    replace sub = "Quarter Horse" if bg == 3 & sub == "" & ustrregexm(bk, "quarter|\bqh|appendix|aqha|apdx")
    replace sub = "Mustang"       if bg == 3 & sub == "" & ustrregexm(bk, "mustang")
    replace sub = "Standardbred"  if bg == 3 & sub == "" & ustrregexm(bk, "standardb")
    replace sub = "Other"         if bg == 3 & sub == ""
    * crosses
    replace sub = "Friesian cross"  if bg == 4 & sub == "" & ustrregexm(bk, "fries|freis")
    replace sub = "Draft cross"     if bg == 4 & sub == "" & ustrregexm(bk, "draft|percheron|clydes|shire|belgian draft|drum|gypsy|vanner|irish draught")
    replace sub = "Arabian cross"   if bg == 4 & sub == "" & ustrregexm(bk, "arab")
    replace sub = "Iberian cross"   if bg == 4 & sub == "" & ustrregexm(bk, "andalus|lusit|azteca|spanish|pre\b")
    replace sub = "TB cross"        if bg == 4 & sub == "" & ustrregexm(bk, "thorough|\btb\b")
    replace sub = "Warmblood cross" if bg == 4 & sub == "" & ustrregexm(bk, "warm|hanov|olden|dutch|holst|trak|westf")
    replace sub = "Other cross"     if bg == 4 & sub == ""
    }
end
* division from a class name (AA / Open / JR, or blank when none or more than one)
capture program drop divof
program define divof
    args txt out
    tempvar t
    quietly {
    gen `t' = ustrlower(ustrtrim(ustrregexra(`txt', "\s+", " ")))
    gen byte _aa = ustrregexm(`t', "\baa\b|amateur|\bam\b")
    gen byte _jr = ustrregexm(`t', "\bjr\b|junior|young rider|\byr\b|jr/y|youth|\bjy\b|pony rider")
    gen byte _op = ustrregexm(`t', "\bopen\b|\bpro\b|professional")
    gen `out' = ""
    replace `out' = "JR"   if _jr & !_aa & !_op
    replace `out' = "AA"   if _aa & !_jr & !_op
    replace `out' = "Open" if _op & !_aa & !_jr
    drop _aa _jr _op
    }
end
* rider-year division: JR if any JR, else AA if any AA, else Open
capture program drop rideryear
program define rideryear
    args dv out
    quietly {
    bysort rk year: egen byte _j = max(`dv' == "JR")
    bysort rk year: egen byte _a = max(`dv' == "AA")
    bysort rk year: egen byte _o = max(`dv' == "Open")
    gen `out' = cond(_j, "JR", cond(_a, "AA", cond(_o, "Open", "")))
    drop _j _a _o
    }
end
* gap of each finer breed vs the AVERAGE warmblood (weights = warmblood types' shares of warmblood sheets),
* same class + judge, from one regression with a dummy for every finer breed (Oldenburg = reference).
* Posts one row per kept breed to the postfile handle in `post'.
capture program drop subgap
program define subgap
    syntax varname [if], keepvar(varname) post(string) box(string) [controls(varlist) grpvar(varname)]
    marksample touse, novarlist
    if "`grpvar'" == "" local grpvar fine
    quietly {
    capture drop _sid
    capture drop sd_*
    egen _sid = group(sub) if `touse'
    levelsof _sid if `touse', local(ids)
    levelsof _sid if `touse' & sub == "Oldenburg", local(ref)
    local xs ""
    foreach i of local ids {
        if `i' != `ref' {
            gen byte sd_`i' = _sid == `i' if `touse'
            local xs `xs' sd_`i'
        }
    }
    fereg `varlist' `xs' `controls' if `touse', absorb(cj) cluster(hkid)
    * warmblood weights
    count if `touse' & `grpvar' == "Warmblood"
    local nwb = r(N)
    local wexp ""
    levelsof _sid if `touse' & `grpvar' == "Warmblood", local(wids)
    foreach i of local wids {
        if `i' != `ref' {
            count if `touse' & _sid == `i'
            local w = string(r(N) / `nwb', "%20.0g")
            local wexp `"`wexp' - `w'*_d_sd_`i'"'
        }
    }
    local other : word 1 of `xs'
    levelsof _sid if `touse' & `keepvar', local(kids)
    foreach i of local kids {
        if `i' == `ref' local e `"0*_d_`other'`wexp'"'
        else local e `"_d_sd_`i'`wexp'"'
        lincom `e'
        local b = r(estimate)
        local se = r(se)
        levelsof sub if _sid == `i', local(nm) clean
        levelsof `grpvar' if _sid == `i', local(fg) clean
        tempvar th
        egen `th' = tag(hk) if `touse' & _sid == `i'
        count if `th' == 1
        local nh = r(N)
        drop `th'
        post `post' ("`box'") ("`nm'") (("`fg'" == "Warmblood")) (`nh') (`b') (`se')
    }
    drop sd_* _sid
    }
end

/******************************************************************************
  P0  BREED AND RIDER STATUS FOR EACH SHEET
******************************************************************************/
tempfile xw hres hb nm hr
* ---- breed crosswalk
quietly import delimited using "$raw/xwalks/xwalk_breed.csv", clear varnames(1) stringcols(_all) encoding("utf-8")
gen bk = ustrlower(ustrtrim(breed_key))
gen bg = real(breed_grp)
drop if bk == "" | missing(bg)
keep bk bg
duplicates drop bk, force
quietly save `xw'
* ---- source A results (breed by class, rider divisions)
local hf : dir "$raw/shows" files "source_a_recognized_20*_final.csv"
local hf : list sort hf
local hf `"`hf' "source_a_recognized_2026_with_breed.csv""'
local fo 0
foreach f of local hf {
    local ++fo
    display as text "reading results file `fo'"
    quietly import delimited using "$raw/shows/`f'", clear varnames(1) stringcols(_all) encoding("utf-8") bindquote(strict) maxquotedrows(unlimited)
    foreach v in show_id show_start class_id class_name rider horse horse_id horse_breed {
        capture confirm variable `v'
        if _rc gen `v' = ""
    }
    keep show_id show_start class_id class_name rider horse horse_id horse_breed
    gen int fo = `fo'
    gen long rn = _n
    if `fo' > 1 append using `hres'
    quietly save `hres', replace
}
use `hres', clear
gen year = year(date(substr(show_start, 1, 10), "YMD"))
gen bk = ustrlower(ustrtrim(ustrregexra(horse_breed, "\s+", " ")))
merge m:1 bk using `xw', keep(master match) nogenerate   // keep unmatched names too (no breed)
breedclass
foreach v in show_id class_id horse_id {
    replace `v' = ustrtrim(`v')
}
quietly save `hres', replace
* breed by year + show + class + horse (first listing with a known breed)
keep if fine != "" & !missing(year) & horse_id != ""
sort year show_id class_id horse_id fo rn
by year show_id class_id horse_id: keep if _n == 1
keep year show_id class_id horse_id fine sub
rename (fine sub) (fine_c sub_c)
quietly save `hb'
* rider's division by year in all source A results
use `hres', clear
gen rk = ustrlower(ustrtrim(ustrregexra(rider, "\s+", " ")))
divof class_name dv
keep if dv != "" & !missing(year)
rideryear dv hdiv
bysort rk year: keep if _n == 1
keep rk year hdiv
quietly save `hr'
* ---- breed by horse name: every listing (results, source C horse lists, breed lists)
use `hres', clear
gen hk = ustrlower(ustrtrim(ustrregexra(horse, "\s+", " ")))
keep hk fine sub
keep if fine != "" & sub != "" & hk != ""
quietly save `nm'
local ff : dir "$raw/shows" files "source_c_horses_2026_batch_*.csv"
foreach f of local ff {
    quietly import delimited using "$raw/shows/`f'", clear varnames(1) stringcols(_all) encoding("utf-8") bindquote(strict) maxquotedrows(unlimited)
    gen hk = ustrlower(ustrtrim(ustrregexra(horse_name, "\s+", " ")))
    gen bk = ustrlower(ustrtrim(ustrregexra(breed, "\s+", " ")))
    merge m:1 bk using `xw', keep(master match) nogenerate   // keep unmatched names too (no breed)
    breedclass
    keep hk fine sub
    keep if fine != "" & sub != "" & hk != ""
    append using `nm'
    quietly save `nm', replace
}
foreach f in breed_list_archive_fixed breed_list_2026 {
    quietly import delimited using "$raw/breeds/`f'.csv", clear varnames(1) stringcols(_all) encoding("utf-8") bindquote(strict) maxquotedrows(unlimited)
    gen hk = ustrlower(ustrtrim(ustrregexra(horse_name, "\s+", " ")))
    gen bk = ustrlower(ustrtrim(ustrregexra(primary_breed, "\s+", " ")))
    merge m:1 bk using `xw', keep(master match) nogenerate   // keep unmatched names too (no breed)
    breedclass
    keep hk fine sub
    keep if fine != "" & sub != "" & hk != ""
    append using `nm'
    quietly save `nm', replace
}
* keep a name's breed only if every listing agrees (group and finer breed checked separately)
use `nm', clear
bysort hk fine: gen byte f1 = _n == 1
bysort hk: egen nfine = total(f1)
bysort hk sub: gen byte s1 = _n == 1
bysort hk: egen nsub = total(s1)
gen fine_n = fine if nfine == 1
gen sub_n  = sub  if nsub == 1
bysort hk: keep if _n == 1
keep hk fine_n sub_n
quietly save `nm', replace

* ---- attach to the sheets (every class)
use "$data/sheets_part1_all.dta", clear
capture drop nh multi                          // class size: only in the every-class file
foreach v in show_id class_id horse_id {
    replace `v' = ustrtrim(`v')
}
merge m:1 year show_id class_id horse_id using `hb', keep(master match) nogenerate
merge m:1 hk using `nm', keep(master match) nogenerate
gen fine = cond(fine_c != "", fine_c, fine_n)
gen sub  = cond(sub_c != "",  sub_c,  sub_n)
drop fine_c sub_c fine_n sub_n
gen grp = fine
* rider status
divof class_name division
replace division = "" if src == "b"
replace division = "AA"   if src == "b" & ustrtrim(b_division) == "Amateur"
replace division = "Open" if src == "b" & ustrtrim(b_division) == "Open"
replace division = "JR"   if src == "b" & inlist(ustrtrim(b_division), "JR/YR", "Junior")
rideryear division sdiv
merge m:1 rk year using `hr', keep(master match) nogenerate
gen status = division
replace status = sdiv if status == ""
replace status = hdiv if status == "" & src == "a"
drop sdiv hdiv
* analysis variables
egen long hkid = group(hk), missing
egen long rkid = group(rk), missing
gen double mov = movpct / 10
gen double m2 = mov^2
gen double m3 = mov^3
gen byte known = grp != "" & grp != "Other"
gen byte nwf = grp != "Warmblood" if known
gen byte allbox = known & !missing(imp, subm, ridermk)
count
local n1 = r(N)
count if known
local n2 = r(N)
count if allbox
display as text "sheets: " `n1' ", with a known breed group: " `n2' ", and all four boxes: " r(N)
display as text "Expect (every class, Parts 3 and 4): 226433, 217089, 217009"
tab grp, missing
tab status, missing
* Part 3 groups: warmblood types are not counted as warmbloods (Parts 3 and 4)
gen byte wbtype = inlist(sub, "American WB", "Dutch Harness", "Irish Sport Horse", "German Riding Pony", "Warmblood cross")
gen grp3 = grp
replace grp3 = "Cross/other" if wbtype & grp == "Warmblood"
gen byte nwf3 = grp3 != "Warmblood" if known
gen byte kind3 = cond(grp3 == "Warmblood", 1, cond(wbtype, 2, 3)) if grp != ""
label define kind3l 1 "Warmbloods" 2 "Warmblood types" 3 "Other breeds"
label values kind3 kind3l
tab sub kind3 if wbtype
tab kind3
quietly save "$data/sheets_breeds_all.dta", replace

/******************************************************************************
  3A  WHAT A GAITS MARK LOOKS LIKE (text, extra chart x)
******************************************************************************/
use "$data/sheets_breeds_all.dta", clear
gen byte bin = 0*(gaits <= 5.75) + 1*(gaits > 5.75 & gaits <= 6.25) + 2*(gaits > 6.25 & gaits <= 6.75) + ///
               3*(gaits > 6.75 & gaits <= 7.25) + 4*(gaits > 7.25 & gaits <= 7.75) + 5*(gaits > 7.75)
label define binl 0 "5.5 or less" 1 "6.0" 2 "6.5" 3 "7.0" 4 "7.5" 5 "8.0 or more"
label values bin binl
tab bin
display as text "Expect (%): 5.5- 0.8, 6.0 8.8, 6.5 24.5, 7.0 51.2, 7.5 10.1, 8.0+ 4.6"
summarize gaits
display as text "Expect: mean 6.873, sd 0.482"
tabstat gaits, by(lvl) format(%5.2f)
display as text "Expect level means: Training 6.87, First 6.89, Second 6.83, Third 6.86, Fourth 6.90"
* the horse's usual mark (most common; ties -> the lower mark), horses with 3+ sheets
bysort hlink: egen double usual = mode(gaits), minmode
bysort hlink: gen nh = _N
gen byte same = gaits == usual if nh >= 3
summarize same, meanonly
display as text "share of sheets with the horse's usual mark " %5.3f r(mean)
display as text "Expect: 0.603"
preserve
collapse (mean) g = gaits (count) n = gaits, by(hlink)
keep if n >= 3
foreach p in 10 50 90 {
    qlin g, p(0.`p')
    display as text "horse averages p`p' " %5.2f r(q)
}
display as text "Expect: p10 6.43, p50 6.88, p90 7.31"
restore
* chart 2: warmbloods vs other breeds, share of sheets at each mark
preserve
keep if known
gen byte wb = grp3 == "Warmblood"
contract wb bin, freq(n)
bysort wb: egen tot = total(n)
gen double share = 100 * n / tot
gen x = bin + cond(wb, -0.2, 0.2)
gen lab = string(share, "%3.0f") + "%"
twoway (bar share x if wb, color("$GREEN") barwidth(0.38)) (bar share x if !wb, color("$RUST") barwidth(0.38)) ///
       (scatter share x, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(vsmall)), ///
    title(`"{fontface "Lora":Most gaits marks are a 6.5 or a 7.0.}"' ///
         `"{fontface "Lora":Breed shows up at the top and the bottom.}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Share of judges' sheets with each gaits mark, warmbloods vs all other breeds", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    caption("Source: publicly available score sheets from select recognized US shows, 2013-2026 (horses with a known breed).", size(vsmall) color("$GREY") pos(7) span) ///
    xlabel(0 "5.5 or less" 1 "6.0" 2 "6.5" 3 "7.0" 4 "7.5" 5 "8.0 or more", labcolor("$GREY") noticks nogrid) ///
    ylabel(0 "0%" 20 "20%" 40 "40%" 60 "60%", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
    xtitle("Gaits mark", color("$GREY") size(small)) ytitle("Share of sheets", color("$GREY") size(small)) ///
    legend(order(1 "Warmbloods" 2 "Other breeds") rows(1) pos(11) ring(0) region(lcolor(none) fcolor(none)) size(small)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) yscale(lcolor(none)) xscale(lcolor("$GRID")) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part3_x_spread_wb_vs_other.png", replace width(1920)
restore

/******************************************************************************
  3B  WHICH BREEDS GET THE HIGH MARKS (chart 1, main)
******************************************************************************/
keep if known
global LGREEN "140 195 163"                    // warmblood types: dots
global LGTXT  "79 143 109"                     // warmblood types: names
global OGREY  "133 130 123"                    // other breeds: dots and bars
global GOLD3  "223 205 149"
gen byte hi = gaits >= 7.5
gen byte lo6 = gaits <= 6
tabstat hi lo6, by(grp3) format(%5.3f)
display as text "Expect 7.5+ (%): WB 24.3, Friesian 11.1, Pony 5.0, Cross 5.6, Iberian 4.7, TB 3.3, Morgan 1.6, Arabian 1.9, QH/Paint/App 1.0"
display as text "Expect 6.0 or less (%): WB 4.9, TB 15.6, QH/Paint/App 23.8"
* robustness: each horse counts once, early vs late years, amateur vs open riders
preserve
collapse (mean) hi, by(grp3 hk)
tabstat hi, by(grp3) format(%5.3f)
restore
gen era = cond(year <= 2019, "2013-2019", "2020-2026")
table grp3 era, contents(mean hi) format(%5.3f)
table grp3 status if inlist(status, "AA", "Open"), contents(mean hi) format(%5.3f)
display as text "Expect WB: horse-weighted 24.6, 2013-19 24.5, 2020-26 24.1, AA 21.5, Open 32.8 (%)"
display as text "Expect QH/Paint/App: horse-weighted 1.3, 2013-19 1.0, 2020-26 1.0, AA 0.5, Open 1.4 (%)"
* chart 1: two panels by breed, share of sheets at 7.5 or more (left) and 6.0 or less (right)
preserve
collapse (mean) hi lo6, by(grp3)
replace hi = 100 * hi
replace lo6 = 100 * lo6
gsort -hi
list grp3 hi lo6, noobs
display as text "Expect (7.5+ / 6.0 or less, %): Warmblood 24.3 / 4.9; Friesian 11.1 / 6.2; Cross/other 5.6 / 13.4; Pony/cob 5.0 / 13.7; Iberian 4.7 / 14.1; Thoroughbred 3.3 / 15.6; Arabian 1.9 / 19.3; Morgan 1.6 / 17.6; QH/Paint/App 1.0 / 23.8"
gen y = _N - _n + 1
gen nm = grp3
replace nm = "Warmbloods" if grp3 == "Warmblood"
replace nm = "Friesians" if grp3 == "Friesian"
replace nm = "Ponies & cobs" if grp3 == "Pony/cob"
replace nm = "Crosses & other" if grp3 == "Cross/other"
replace nm = "Iberians" if grp3 == "Iberian"
replace nm = "Thoroughbreds" if grp3 == "Thoroughbred"
replace nm = "Morgans" if grp3 == "Morgan"
replace nm = "Arabians" if grp3 == "Arabian"
replace nm = "QHs, Paints, Apps" if grp3 == "QH/Paint/App"
mklab y nm
gen labh = string(hi, "%3.0f") + "%"
gen labl = string(lo6, "%3.0f") + "%"
quietly summarize lo6 if grp3 == "QH/Paint/App", meanonly
local qlo = r(mean)
quietly summarize lo6 if grp3 == "Warmblood", meanonly
display as text "Quarter Horses/Paints vs warmbloods, 6 or less: " %4.1f `qlo' / r(mean) " times as likely   Expect: more than 4"
twoway (bar hi y, horizontal color("$GREEN") barwidth(0.62)) ///
       (scatter y hi, msymbol(none) mlabel(labh) mlabpos(3) mlabcolor("$GREEN") mlabsize(large)), ///
    title("7.5 or more on gaits", color("$GREEN") size(large) pos(11)) ylabel(1/9, valuelabel angle(0) labcolor("$INK") noticks nogrid labsize(large)) ///
    xscale(range(0 30) off) yscale(lcolor(none)) xtitle("") ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(c1a, replace) nodraw
twoway (bar lo6 y, horizontal color("$RUST") barwidth(0.62)) ///
       (scatter y lo6, msymbol(none) mlabel(labl) mlabpos(3) mlabcolor("$RUST") mlabsize(large)), ///
    title("6 or less on gaits", color("$RUST") size(large) pos(11)) ylabel(1/9, nolabels noticks nogrid) ///
    xscale(range(0 30) off) yscale(lcolor(none)) xtitle("") ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(c1b, replace) nodraw
graph combine c1a c1b, rows(1) imargin(small) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":1 in 4 warmblood tests gets a 7.5 or more}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of tests with a high or a low gaits mark, by breed", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    caption(`"{fontface "Lora":A Quarter Horse is more than 4 times as likely as a warmblood to get a 6 or less.}"', size(medium) color("$RUST") pos(7)) ///
    xsize(16) ysize(9)
quietly graph export "$figs/part3_1_high_and_low_marks.png", replace width(2000)
restore

* chart 1b: one 100% bar per breed (finer breed; warmbloods as one row), breeds with 600+ sheets,
* share of sheets at 6 or less / 6.5 / 7 / 7.5 or more, sorted by average gaits mark
preserve
use "$data/sheets_breeds_all.dta", clear
keep if sub != "" & sub != "Other"
gen row = cond(grp3 == "Warmblood", "Warmbloods", sub)
bysort row: gen long nrow = _N
keep if nrow >= 600
count
display as text "Expect: 213,761 sheets in 27 breeds"
gen byte r4 = cond(gaits <= 6.25, 1, cond(gaits <= 6.75, 2, cond(gaits <= 7.25, 3, 4)))
bysort row: egen double avg = mean(gaits)
contract row kind3 avg nrow r4, freq(n)
bysort row: egen tot = total(n)
gen double share = 100 * n / tot
bysort row (r4): gen byte first = _n == 1
gsort -avg row r4
list row avg nrow if first, noobs
display as text "Expect top 3: Warmbloods 7.04 (110,357); German Riding Pony 6.89 (3,322); Friesian 6.89 (5,486)"
display as text "Expect bottom 3: Paint 6.54 (2,326); Mustang 6.53 (688); Haflinger 6.53 (1,145)"
list row r4 share if inlist(row, "Warmbloods", "Quarter Horse", "Thoroughbred"), sepby(row) noobs
display as text "Expect Warmbloods:    6 or less 4.9, 6.5 15.5, 7 55.2, 7.5 or more 24.4"
display as text "Expect Quarter Horse: 6 or less 23.6, 6.5 42.3, 7 33.3, 7.5 or more 0.9"
display as text "Expect Thoroughbred:  6 or less 15.6, 6.5 34.0, 7 47.1, 7.5 or more 3.3"
egen rank = group(avg row)
fillin rank r4
replace share = 0 if missing(share)
bysort rank (r4): gen double cum = sum(share)
bysort rank (row): replace row = row[_N]
bysort rank (avg): replace avg = avg[1]
bysort rank (kind3): replace kind3 = kind3[1]
gen lab = string(share, "%3.0f") if share >= 4
gen double mid = cum - share / 2
replace row = "American Warmblood" if row == "American WB"
replace row = "Other crosses" if row == "Other cross"
replace row = "Other ponies, Iberians" if row == "Other pony/Iberian"
gen av = string(avg, "%4.2f")
gen x0 = -1
gen x1 = 101
quietly summarize rank, meanonly
local top = r(max) + 1
twoway (bar cum rank if r4 == 4, horizontal color("$GREEN") barwidth(0.8) lcolor("$BG")) ///
       (bar cum rank if r4 == 3, horizontal color("214 209 196") barwidth(0.8) lcolor("$BG")) ///
       (bar cum rank if r4 == 2, horizontal color("226 180 156") barwidth(0.8) lcolor("$BG")) ///
       (bar cum rank if r4 == 1, horizontal color("$RUST") barwidth(0.8) lcolor("$BG")) ///
       (scatter rank mid if inlist(r4, 2, 3), msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$INK") mlabsize(small)) ///
       (scatter rank mid if inlist(r4, 1, 4), msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$BG") mlabsize(small)) ///
       (scatter rank x0 if r4 == 1 & kind3 == 1, msymbol(none) mlabel(row) mlabpos(9) mlabcolor("$GREEN") mlabsize(small)) ///
       (scatter rank x0 if r4 == 1 & kind3 == 2, msymbol(none) mlabel(row) mlabpos(9) mlabcolor("$LGTXT") mlabsize(small)) ///
       (scatter rank x0 if r4 == 1 & kind3 == 3, msymbol(none) mlabel(row) mlabpos(9) mlabcolor("$INK") mlabsize(small)) ///
       (scatter rank x1 if r4 == 1, msymbol(none) mlabel(av) mlabpos(3) mlabcolor("$INK") mlabsize(small)), ///
    text(`top' 101 "Average", place(e) color("$GREY") size(small)) ///
    title(`"{fontface "Lora":Every breed gets mostly 6.5s and 7s}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Out of 100 tests by each breed," ///
         "how many get each gaits mark?", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Warmblood types: American Warmbloods, Dutch Harness, Irish" ///
         "Sport Horses, German Riding Ponies and warmblood crosses." ///
         "Dark green names = warmbloods, light green = warmblood types, black = other breeds." ///
         "Sorted by average mark. Breeds with 600 or more" ///
         "judges' sheets. Shares under 4 in 100 are not labeled." ///
         "Source: publicly available score sheets from select" ///
         "recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":Only warmbloods get a 7.5 or}"' ///
         `"{fontface "Lora":more in about 1 test in 4.}"', size(medium) color("$RUST") pos(7) span) ///
    yscale(range(0.4 `=`top' + 0.4') off) xscale(range(-54 122) off) ylabel(none) xlabel(none) xtitle("") ytitle("") ///
    legend(order(4 "6 or less" 3 "6.5" 2 "7" 1 "7.5 or more") rows(1) pos(12) region(lcolor(none) fcolor(none)) size(small)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(13) ysize(17)
quietly graph export "$figs/part3_1b_share_of_each_mark.png", replace width(1625)
restore

* chart 1c: average gaits mark by finer breed (100+ horses) and level; colour = above or below that level's average
* (the posted table shades every step; here there are five shades)
preserve
use "$data/sheets_breeds_all.dta", clear
forvalues l = 1/5 {
    quietly summarize gaits if lvl == `l', meanonly
    local lv`l' = r(mean)                       // every sheet at the level, breed known or not
}
keep if sub != ""
egen th = tag(sub hk)
bysort sub: egen nhs = total(th)
keep if nhs >= 100 & substr(sub, 1, 5) != "Other"
bysort sub: egen double avg = mean(gaits)
egen thl = tag(sub lvl hk)
collapse (mean) v = gaits (first) avg (max) kind3 (sum) nh = thl, by(sub lvl)
egen y = group(avg sub)
quietly summarize y, meanonly
local N = r(max)
display as text "finer breeds: `N'   Expect: 34"
replace sub = "American Warmblood" if sub == "American WB"
replace sub = "Canadian Warmblood" if sub == "Canadian WB"
sort y lvl
foreach b in "Danish" "Thoroughbred" "Quarter Horse" "Haflinger" {
    list sub lvl v nh if sub == "`b'", noobs clean
}
display as text "Expect, Training to Fourth: Danish 7.19 7.24 7.08 7.07 7.05; Thoroughbred 6.71 6.71 6.61 6.62 6.63"
display as text "Expect, Training to Fourth: Quarter Horse 6.57 6.57 6.46 6.42 6.50; Haflinger 6.52 6.57 6.52 6.50 6.57"
gen double dv = .
forvalues l = 1/5 {
    replace dv = v - `lv`l'' if lvl == `l'
}
gen byte bin = 1 + (dv > -0.2) + (dv > -0.05) + (dv > 0.05) + (dv > 0.2)
gen xl = lvl - 0.46
gen xh = lvl + 0.46
gen x0 = 0.45
gen lab = string(v, "%4.2f") + cond(nh < 20, "*", "")
twoway (rbar xl xh y if bin == 1, horizontal barwidth(0.82) color("176 71 42") lwidth(none)) ///
       (rbar xl xh y if bin == 2, horizontal barwidth(0.82) color("217 149 122") lwidth(none)) ///
       (rbar xl xh y if bin == 3, horizontal barwidth(0.82) color("241 230 214") lwidth(none)) ///
       (rbar xl xh y if bin == 4, horizontal barwidth(0.82) color("143 195 164") lwidth(none)) ///
       (rbar xl xh y if bin == 5, horizontal barwidth(0.82) color("31 122 82") lwidth(none)) ///
       (scatter y lvl if inrange(bin, 2, 4), msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$INK") mlabsize(small)) ///
       (scatter y lvl if inlist(bin, 1, 5), msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$BG") mlabsize(small)) ///
       (scatter y x0 if lvl == 1 & kind3 == 1, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$GREEN") mlabsize(small)) ///
       (scatter y x0 if lvl == 1 & kind3 == 2, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$LGTXT") mlabsize(small)) ///
       (scatter y x0 if lvl == 1 & kind3 == 3, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$INK") mlabsize(small)), ///
    title(`"{fontface "Lora":Warmbloods get the highest gaits marks}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Average gaits mark by breed and level," ///
         "every breed with 100 or more horses", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Warmblood types: American Warmbloods, Dutch Harness, Irish" ///
         "Sport Horses, German Riding Ponies and warmblood crosses." ///
         "Dark green names = warmbloods, light green = warmblood types, black = other breeds." ///
         "Colors compare each mark with the average for that level. Sorted" ///
         "by average gaits mark. * = fewer than 20 horses at that level." ///
         "Source: publicly available score sheets from select" ///
         "recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":Danish Warmbloods are first}"' ///
         `"{fontface "Lora":or second at every level.}"', size(medium) color("$RUST") pos(7) span) ///
    xlabel(1 "Training" 2 "First" 3 "Second" 4 "Third" 5 "Fourth", labcolor("$INK") noticks nogrid labsize(small)) xscale(alt lcolor(none) range(-1.7 5.5)) ///
    yscale(range(0.4 `=`N' + 0.6') off) ylabel(none) xtitle("") ytitle("") ///
    legend(order(1 "0.2+ lower" 2 "lower" 3 "average" 4 "higher" 5 "0.2+ higher") rows(1) pos(12) symxsize(5) region(lcolor(none) fcolor(none)) size(small)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(13) ysize(17)
quietly graph export "$figs/part3_1c_breed_by_level.png", replace width(1625)
restore

* chart 2 (the posted chart has rounded bar tops, which Stata cannot draw): share of sheets that belong to a warmblood, by the gaits mark on that sheet
preserve
gen byte wb = grp3 == "Warmblood"
summarize wb, meanonly
local base = 100 * r(mean)
gen double r = min(max(round(gaits * 2) / 2, 5.5), 8)
collapse (mean) wb, by(r)
replace wb = 100 * wb
list r wb, noobs
display as text "all sheets " %4.1f `base'
local bl : display %3.0f `base'
local bl = trim("`bl'")
display as text "Expect (% warmblood): 5.5 26.9, 6 26.3, 6.5 33.0, 7 56.1, 7.5 82.2, 8 90.7; all sheets 51.8"
gen x = _n
gen lab = string(wb, "%3.0f") + "%"
quietly summarize wb if r == 7.5, meanonly
local w75 = string(r(mean), "%3.0f")
quietly summarize wb if r == 6, meanonly
local w6 = string(r(mean), "%3.0f")
gen byte col = 1 + (wb >= 50) + (wb >= 70)
twoway (bar wb x if col == 1, color("$OGREY") barwidth(0.66)) (bar wb x if col == 2, color("$GOLD3") barwidth(0.66)) (bar wb x if col == 3, color("$GREEN") barwidth(0.66)) ///
       (scatter wb x, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(large)), ///
    yline(`base', lcolor("$INK") lpattern(dash) lwidth(medium)) ///
    text(`=`base' + 4' 0.5 "all tests: `bl'% are a warmblood", place(e) color("$INK") size(medsmall)) ///
    title(`"{fontface "Lora":A 7.5 on gaits is a warmblood `w75'% of the time}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of tests that are a warmblood, by gaits mark", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Horses with a known breed. Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    caption(`"{fontface "Lora":A 6 is a warmblood only `w6'% of the time.}"', size(medium) color("$RUST") pos(7)) ///
    xlabel(1 "5.5 or less" 2 "6" 3 "6.5" 4 "7" 5 "7.5" 6 "8 or more", labcolor("$INK") noticks nogrid labsize(medlarge)) ///
    ylabel(, nogrid) yscale(range(0 108) off) xscale(lcolor("$GRID")) xtitle("Gaits mark the judge gave", color("$GREY") size(medsmall)) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(16) ysize(9)
quietly graph export "$figs/part3_2_guess_the_breed.png", replace width(2000)
restore

/******************************************************************************
  3C  SAME CLASS, SAME JUDGE: GAITS VS THE MOVEMENTS (text)
******************************************************************************/
foreach g in Friesian Pony/cob Cross/other Iberian Thoroughbred Morgan Arabian QH/Paint/App {
    local s = substr(ustrlower(subinstr("`g'", "/", "", .)), 1, 2)
    gen byte d_`s' = grp3 == "`g'"
}
* d_fr d_po d_cr d_ib d_th d_mo d_ar d_qh
foreach y in gaits mov {
    fereg `y' d_fr d_po d_cr d_ib d_th d_mo d_ar d_qh, absorb(cj) cluster(hkid)
    display as text "`y': gap vs warmbloods, same class + judge (marks)"
    foreach s in fr po cr ib th mo ar qh {
        display as text "   `s' " %7.3f _b[_d_d_`s']
    }
}
display as text "Expect gaits: Friesian -0.146, Pony -0.340, Cross -0.313, Iberian -0.318, TB -0.371, Morgan -0.433, Arabian -0.436, QH -0.518"
display as text "Expect movements: Friesian -0.102, Pony -0.140, Cross -0.197, Iberian -0.153, TB -0.281, Morgan -0.250, Arabian -0.323, QH -0.282"
foreach y in gaits mov jpct {
    fereg `y' nwf3, absorb(cj) cluster(hkid)
    display as text "all non-warmbloods, `y': " %7.3f _b[_d_nwf3] " (se " %6.4f _se[_d_nwf3] ")"
}
display as text "Expect: gaits -0.340 (se 0.0048), movements -0.200 (se 0.0054), final % -2.054 (se 0.0533)"
* check: the same gaps with reghdfe, if it is installed (ssc install ftools, then ssc install reghdfe).
* reghdfe drops singleton classes and counts the absorbed degrees of freedom; the estimates should agree to about the 3rd decimal.
capture which reghdfe
local hasrhd = _rc == 0
if `hasrhd' {
    foreach y in gaits mov jpct {
        quietly reghdfe `y' nwf3, absorb(cj) vce(cluster hkid)
        display as text "reghdfe check, all non-warmbloods, `y': " %7.3f _b[nwf3] " (se " %6.4f _se[nwf3] ")"
    }
}
else display as text "reghdfe is not installed: check skipped"

/******************************************************************************
  3D  SAME RIDER ON BOTH KINDS OF HORSE; BY RIDER STATUS (text)
******************************************************************************/
bysort rkid: egen byte mn = min(nwf3)
bysort rkid: egen byte mx_ = max(nwf3)
gen byte both = mn != mx_
egen tagr = tag(rkid) if both
count if tagr == 1
display as text "Expect: 3172 riders on both a warmblood and a non-warmblood"
fereg gaits nwf3 if both, absorb(cj) cluster(hkid)
display as text "same riders, no rider effect: gaits " %7.3f _b[_d_nwf3]
fereg gaits nwf3 if both, absorb(cj rkid) cluster(hkid)
display as text "same rider: gaits " %7.3f _b[_d_nwf3]
fereg mov nwf3 if both, absorb(cj rkid) cluster(hkid)
display as text "same rider: movements " %7.3f _b[_d_nwf3]
display as text "Expect: no rider effect -0.304, same rider gaits -0.260, movements -0.118"
foreach s in AA Open JR {
    fereg gaits nwf3 if status == "`s'", absorb(cj) cluster(hkid)
    display as text "`s': gaits gap " %7.3f _b[_d_nwf3]
}
display as text "Expect: AA -0.312, Open -0.356, JR -0.308"
drop mn mx_ both tagr

/******************************************************************************
  3E  HOW MUCH OF THE SPREAD BETWEEN HORSES IS BREED (text)
******************************************************************************/
preserve
sort hlink sheet
by hlink: gen fg = grp3[1]                        // the horse's group on its first sheet
collapse (mean) g = gaits m = mov (count) n = gaits (first) fg, by(hlink)
keep if n >= 3
count
display as text "Expect: 18809 horses with 3+ sheets"
summarize g
local vt = r(Var)
bysort fg: egen double gm = mean(g)
summarize gm
display as text "share of the spread in horse averages explained by breed group " %5.3f r(Var) / `vt'
display as text "Expect: 0.235"
summarize g if fg == "Warmblood", detail
local wmed = r(p50)
display as text "median warmblood horse average " %5.2f `wmed' "   Expect: 7.00"
gen byte above = g > `wmed'
gen byte atabove = g >= `wmed'
summarize above if fg != "Warmblood", meanonly
display as text "non-warmbloods above it " %5.3f r(mean) "   Expect: 0.090"
summarize atabove if fg != "Warmblood", meanonly
display as text "non-warmbloods at or above it " %5.3f r(mean) "   Expect: 0.181"
tabstat atabove, by(fg) format(%5.3f)
display as text "Expect at or above: Friesian 0.386, Thoroughbred 0.141"
* pick a random warmblood and a random other horse: how often is the warmblood's average higher (ties count half)
foreach v in g m {
    egen double rk_`v' = rank(`v')
    quietly summarize rk_`v' if fg == "Warmblood"
    local a = r(N)
    display as text "warmblood higher on `v' (g = gaits mark, m = movements): " %5.1f 100 * (r(sum) - `a' * (`a' + 1) / 2) / (`a' * (_N - `a')) "% of the time"
}
display as text "Expect: gaits 78.1%, movements 64.7%"
restore

/* ---- 3E2 more numbers in the text -------------------------------------------------- */
preserve
gen byte mid = gaits > 6.25 & gaits <= 7.25
gen byte hi75 = gaits >= 7.5
foreach v in Warmblood Thoroughbred {
    summarize mid if grp3 == "`v'", meanonly
    display as text "`v': share of sheets with a 6.5 or 7 " %5.1f 100 * r(mean)
}
summarize mid if inlist(sub, "Quarter Horse", "Paint"), meanonly
display as text "Quarter Horse + Paint: share of sheets with a 6.5 or 7 " %5.1f 100 * r(mean)
display as text "Expect (%): Warmblood 70.8, Thoroughbred 81.1, Quarter Horse + Paint 75.3"
summarize hi75 if inlist(sub, "Quarter Horse", "Paint"), meanonly
display as text "Quarter Horse + Paint: 7.5 or more " %5.2f 100 * r(mean) "%   Expect: 1.00"
foreach l in 1 5 {
    fereg gaits nwf3 if lvl == `l', absorb(cj) cluster(hkid)
    display as text "non-warmbloods, gaits gap, same class + judge, level `l' (1 = Training, 5 = Fourth): " %7.3f _b[_d_nwf3]
}
display as text "Expect: Training -0.392, Fourth -0.274"
restore
* horses (matched, hlink): the share averaging a 7 or more, how much breed explains with more sheets per horse, chart 5
preserve
sort hlink sheet
by hlink: gen fg = grp3[1]
gen byte nosub = sub == ""
sort hlink nosub sheet
by hlink: gen fs = sub[1]                         // finer breed on the horse's first sheet that has one
collapse (mean) g = gaits (count) n = gaits (first) fg fs, by(hlink)
keep if n >= 3
gen byte ge7 = round(g, 1e-9) >= 7
summarize ge7 if fg == "Warmblood", meanonly
display as text "warmbloods averaging below 7: " %5.1f 100 * (1 - r(mean)) "%"
foreach v in Friesian Holsteiner {
    summarize ge7 if fs == "`v'", meanonly
    display as text "`v's averaging 7 or more: " %5.1f 100 * r(mean) "%"
}
display as text "Expect (%): warmbloods below 7 41.6; Friesian 38.6, Holsteiner 39.8 at 7 or more"
quietly summarize g if fs != ""
local vs = r(Var)
bysort fs: egen double gs = mean(g)
quietly summarize gs if fs != ""
display as text "explained by breed, every finer breed on its own: " %5.3f r(Var) / `vs' "   Expect: 0.267"
* chart 5: each horse's average gaits mark, twelve of the most common breeds
summarize ge7 if fg != "Warmblood", meanonly
display as text "non-warmbloods averaging 7 or more: " %5.1f 100 * r(mean) "%   Expect: 18.1"
tempfile horses3
quietly save `horses3'
keep if inlist(fs, "Danish", "Dutch (KWPN)", "Hanoverian", "Holsteiner", "Trakehner", "Friesian") | ///
        inlist(fs, "Lusitano", "Andalusian / PRE", "Thoroughbred", "Arabian", "Morgan", "Quarter Horse")
gen byte wb = inlist(fs, "Danish", "Dutch (KWPN)", "Hanoverian", "Holsteiner", "Trakehner")
bysort fs: egen double share = mean(ge7)
gen int bin = floor(round(g, 1e-9) * 10 + 1e-6)          // tenths of a mark: 70 = 7.0 up to 7.1
bysort fs: gen nb = _N
collapse (count) cnt = g (first) nb share wb, by(fs bin)
gen double h = cnt / nb / 0.30                           // height of the bar: share of that breed's horses
gsort -share fs bin
gen int row = 1
replace row = row[_n - 1] + (fs != fs[_n - 1]) if _n > 1
gen base = 12 - row
gen double top = base + h
gen double x = bin / 10 + 0.05
bysort row (bin): gen byte one = _n == 1
gen xn = 5.70
gen xs = 8.42
gen yn = base + 0.3
gen lab = string(100 * share, "%3.0f") + "%"
list fs lab if one, noobs clean
display as text "Expect (%): Danish 65, Hanoverian 65, Dutch (KWPN) 63, Holsteiner 40, Trakehner 40, Friesian 39, Lusitano 21, Andalusian / PRE 17, Thoroughbred 14, Morgan 10, Arabian 8, Quarter Horse 6"
keep if inrange(bin, 58, 83) | one
twoway (rbar base top x if wb & bin < 70 & bin >= 58, barwidth(0.1) color("$GREEN%32") lwidth(none)) (rbar base top x if wb & bin >= 70, barwidth(0.1) color("$GREEN") lwidth(none)) ///
       (rbar base top x if !wb & bin < 70 & bin >= 58, barwidth(0.1) color("$OGREY%32") lwidth(none)) (rbar base top x if !wb & bin >= 70, barwidth(0.1) color("$OGREY") lwidth(none)) ///
       (scatter yn xn if one & wb, msymbol(none) mlabel(fs) mlabpos(9) mlabcolor("$GREEN") mlabsize(small)) (scatter yn xn if one & !wb, msymbol(none) mlabel(fs) mlabpos(9) mlabcolor("$INK") mlabsize(small)) ///
       (scatter yn xs if one, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$INK") mlabsize(medium)), ///
    xline(7, lcolor("$RUST") lwidth(medthick)) text(12.35 7 "the typical warmblood: 7", color("$RUST") size(small) box fcolor("$BG") lcolor("$BG")) text(12.35 8.62 "average a 7" "or more", color("$GREY") size(small)) ///
    title(`"{fontface "Lora":Every breed has horses that average a 7}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Each horse's average gaits mark," ///
         "horses with 3 or more score sheets", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Green names are warmbloods. Dark bars = horses that average" ///
         "a 7 or more. Taller bar = more horses of that breed." ///
         "Twelve of the most common breeds, sorted by the share that averages a 7 or more." ///
         "Source: publicly available score sheets from select" ///
         "recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":Outside the warmbloods, about 1}"' ///
         `"{fontface "Lora":horse in 6 averages a 7 or more.}"', size(medium) color("$RUST") pos(7) span) ///
    ylabel(0(1)11, nolabels noticks glcolor("$GRID")) yscale(range(-0.1 12.7) lcolor(none)) xscale(range(4.6 8.9) lcolor("$GRID")) ///
    xlabel(6 "6" 6.5 "6.5" 7 "7" 7.5 "7.5" 8 "8", grid glcolor("$GRID") labcolor("$GREY") noticks) xtitle("Horse's average gaits mark", color("$GREY") size(small)) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(13) ysize(15)
quietly graph export "$figs/part3_5_horse_averages.png", replace width(1625)
use `horses3', clear
keep if n >= 10
count
display as text "Expect: 6851 horses with 10+ sheets"
quietly summarize g
local v10 = r(Var)
bysort fg: egen double g10 = mean(g)
quietly summarize g10
display as text "explained by breed group, horses with 10+ sheets: " %5.3f r(Var) / `v10' "   Expect: 0.300"
summarize ge7 if fg != "Warmblood", meanonly
display as text "non-warmbloods with 10+ sheets averaging 7 or more: " %5.1f 100 * r(mean) "%   Expect: 11.3"
restore

/******************************************************************************
  3F  WARMBLOOD TYPES AND FINER BREEDS (chart 3)
******************************************************************************/
use "$data/sheets_breeds_all.dta", clear
keep if sub != ""
count
display as text "Expect: 214740 sheets with a finer breed"
egen th = tag(sub hk)
bysort sub: egen nhs = total(th)
gen byte kp = nhs >= 100 & !inlist(sub, "Other", "Other cross", "Other pony/Iberian", "Other warmblood")
egen tk = tag(sub) if kp
count if tk == 1
display as text "Expect: 34 finer breeds with 100+ horses"
tempfile r2f
tempname ph
quietly postfile `ph' str12 box str40 sub byte wb long horses double(gap se) using `r2f'
subgap gaits, keepvar(kp) post(`ph') box(gaits) grpvar(grp3)
postclose `ph'
use `r2f', clear
list sub gap se horses, noobs clean
display as text "Expect: Danish 0.096 (se 0.0158), Hanoverian 0.037, Trakehner -0.170, Thoroughbred -0.380, Quarter Horse -0.527 (se 0.0099)"
display as text "Expect all gaps: Danish 0.096; Westphalian 0.046; Dutch (KWPN) 0.038; Hanoverian 0.037; Oldenburg 0.009; Rhinelander 0.007; Swedish -0.051; Zweibrucker -0.076; Belgian -0.113; Holsteiner -0.142; Friesian -0.151; German Riding Pony -0.155; Canadian WB -0.170; Trakehner -0.170; Dutch Harness -0.187; Friesian cross -0.221; Irish Sport Horse -0.230; Warmblood cross -0.233; American WB -0.250; Lusitano -0.276; Iberian cross -0.307; Andalusian / PRE -0.337; Connemara -0.351; Arabian cross -0.355; TB cross -0.356; Welsh -0.369; Thoroughbred -0.380; Draft cross -0.431; Morgan -0.439; Arabian -0.443; Haflinger -0.525; Quarter Horse -0.527; Paint -0.534; Mustang -0.572"
quietly save "$data/part3_finer_breeds.dta", replace
* chart 3
gen byte kind = cond(wb, 1, cond(inlist(sub, "American WB", "German Riding Pony", "Warmblood cross", "Dutch Harness", "Irish Sport Horse"), 2, 3))
replace sub = "American Warmblood" if sub == "American WB"
replace sub = "Canadian Warmblood" if sub == "Canadian WB"
gsort gap
gen y = _n
gen lo = gap - 1.96 * se
gen hi = gap + 1.96 * se
gen lab = string(gap, "%4.2f")
replace lab = "+" + lab if gap >= 0.005
quietly summarize lo, meanonly
gen x0 = r(min) - 0.02                         // names start left of the longest line
gen x1 = 0.17
quietly summarize gap if sub == "Danish", meanonly
local da = r(mean)
quietly summarize gap if sub == "American Warmblood", meanonly
display as text "Danish minus American Warmblood: " %5.2f `da' - r(mean) "   Expect: about a third of a mark"
local N = _N
twoway (rspike lo hi y if kind == 1, horizontal lcolor("$GREEN%45") lwidth(thick)) ///
       (rspike lo hi y if kind == 2, horizontal lcolor("$LGREEN") lwidth(thick)) ///
       (rspike lo hi y if kind == 3, horizontal lcolor("$OGREY%45") lwidth(thick)) ///
       (scatter y gap if kind == 1, msymbol(circle) mcolor("$GREEN") msize(medlarge)) ///
       (scatter y gap if kind == 2, msymbol(circle) mfcolor("$LGREEN") mlcolor("$GREEN") msize(medlarge)) ///
       (scatter y gap if kind == 3, msymbol(circle) mcolor("$OGREY") msize(medlarge)) ///
       (scatter y x0 if kind == 1, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$GREEN") mlabsize(small)) ///
       (scatter y x0 if kind == 2, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$LGTXT") mlabsize(small)) ///
       (scatter y x0 if kind == 3, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$INK") mlabsize(small)) ///
       (scatter y x1 if kind == 1, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$GREEN") mlabsize(small)) ///
       (scatter y x1 if kind == 2, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$LGTXT") mlabsize(small)) ///
       (scatter y x1 if kind == 3, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$INK") mlabsize(small)), ///
    xline(0, lcolor("$GREEN") lwidth(medthick)) text(`=`N' + 1' 0 "average warmblood", place(c) color("$GREEN") size(small) box fcolor("$BG") lcolor("$BG")) ///
    title(`"{fontface "Lora":Not all warmbloods score the same}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Gaits mark compared with the average" ///
         "warmblood, same class and same judge", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Warmblood types: American Warmbloods, Dutch Harness, Irish" ///
         "Sport Horses, German Riding Ponies and warmblood crosses." ///
         "Warmblood types are not in the average. Line = the range" ///
         "I'm fairly sure of (95%). Breeds with 100 or more horses." ///
         "Source: publicly available score sheets from select" ///
         "recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":American Warmbloods are about a}"' ///
         `"{fontface "Lora":third of a mark behind Danish.}"', size(medium) color("$RUST") pos(7) span) ///
    ylabel(none) yscale(range(0.4 `=`N' + 1.4') off) ///
    xlabel(-0.6(0.2)0, format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-1.02 0.27) lcolor(none)) ///
    xtitle("Marks above or below the average warmblood", color("$GREY") size(small)) ytitle("") ///
    legend(order(4 "Warmbloods" 5 "Warmblood types" 6 "Other breeds") rows(1) pos(12) region(lcolor(none) fcolor(none)) size(small)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(13) ysize(17)
quietly graph export "$figs/part3_3_every_breed.png", replace width(1625)

/******************************************************************************
  4A  THE FOUR BOXES (text)
******************************************************************************/
use "$data/sheets_breeds_all.dta", clear
keep if allbox
count
display as text "Expect: 217009 sheets with a known breed group and all four boxes"
egen th = tag(hlink)
count if th
display as text "Expect: 25806 horses"
drop th
foreach b in gaits imp subm ridermk {
    summarize `b', meanonly
    local m = r(mean)
    count if `b' >= 7.5
    local h = 100 * r(N) / _N
    count if `b' <= 6
    local l = 100 * r(N) / _N
    display as text "`b': average " %5.3f `m' ", 7.5+ " %4.1f `h' "%, 6.0 or less " %4.1f `l' "%"
}
display as text "Expect: gaits 6.874 / 14.8% / 9.7%; impulsion 6.429 / 5.3% / 37.6%"
display as text "Expect: submission 6.162 / 3.1% / 53.1%; rider 6.561 / 6.0% / 17.5%"
* cover: average of each mark by finer breed (breeds with 100+ horses), colour = above or below that mark's average
preserve
keep if sub != ""
count
display as text "Expect: 214115 sheets"
foreach b in gaits imp subm ridermk {
    summarize `b', meanonly
    local all_`b' = r(mean)
    display as text "`b' average, all horses: " %5.3f r(mean)
}
display as text "Expect: gaits 6.874, impulsion 6.429, submission 6.161, rider 6.561"
egen th = tag(sub hk)
bysort sub: egen nhs = total(th)
keep if nhs >= 100 & substr(sub, 1, 5) != "Other"
collapse (mean) gaits imp subm ridermk (max) kind3, by(sub)
count
display as text "Expect: 34 finer breeds"
list sub gaits imp subm ridermk if inlist(sub, "Danish", "Thoroughbred", "Quarter Horse", "Haflinger"), noobs clean
display as text "Expect Danish 7.12 6.63 6.31 6.72; Thoroughbred 6.68 6.20 5.98 6.38"
display as text "Expect Quarter Horse 6.54 6.16 6.07 6.39; Haflinger 6.53 6.15 6.04 6.45 (gaits imp subm rider)"
* the same two breeds lead on every mark
foreach b in gaits imp subm ridermk {
    gsort -`b' sub
    display as text "top four on `b': " sub[1] ", " sub[2] ", " sub[3] ", " sub[4]
}
display as text "Expect: Danish and Westphalian are the first two on all four"
gsort -gaits sub
gen y = _n
replace sub = "American Warmblood" if sub == "American WB"
replace sub = "Canadian Warmblood" if sub == "Canadian WB"
local N = _N
rename (gaits imp subm ridermk) (v1 v2 v3 v4)
reshape long v, i(y) j(x)
gen dv = v - `all_gaits' if x == 1
replace dv = v - `all_imp' if x == 2
replace dv = v - `all_subm' if x == 3
replace dv = v - `all_ridermk' if x == 4
gen byte bin = 1 + (dv > -0.18) + (dv > -0.06) + (dv > 0.06) + (dv > 0.18)
gen xl = x - 0.46
gen xh = x + 0.46
gen x0 = 0.45
gen lab = string(v, "%4.2f")
twoway (rbar xl xh y if bin == 1, horizontal barwidth(0.82) color("176 71 42") lwidth(none)) ///
       (rbar xl xh y if bin == 2, horizontal barwidth(0.82) color("217 149 122") lwidth(none)) ///
       (rbar xl xh y if bin == 3, horizontal barwidth(0.82) color("241 230 214") lwidth(none)) ///
       (rbar xl xh y if bin == 4, horizontal barwidth(0.82) color("143 195 164") lwidth(none)) ///
       (rbar xl xh y if bin == 5, horizontal barwidth(0.82) color("31 122 82") lwidth(none)) ///
       (scatter y x if inrange(bin, 2, 4), msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$INK") mlabsize(small)) ///
       (scatter y x if inlist(bin, 1, 5), msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$BG") mlabsize(small)) ///
       (scatter y x0 if x == 1 & kind3 == 1, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$GREEN") mlabsize(small)) ///
       (scatter y x0 if x == 1 & kind3 == 2, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$LGTXT") mlabsize(small)) ///
       (scatter y x0 if x == 1 & kind3 == 3, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$INK") mlabsize(small)), ///
    title(`"{fontface "Lora":Danish and Westphalian}"' ///
         `"{fontface "Lora":horses lead every mark}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Average collective marks by" ///
         "breed, Training to Fourth Level", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Warmblood types: American Warmbloods, Dutch Harness, Irish" ///
         "Sport Horses, German Riding Ponies and warmblood crosses." ///
         "Dark green names = warmbloods, light green = warmblood types, black = other breeds." ///
         "Colors compare each mark with the average for that box. Sorted by gaits." ///
         "Breeds with 100 or more horses. Rider = the average of the two rider marks." ///
         "Source: publicly available score sheets from select" ///
         "recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":Arabians and TB crosses are}"' ///
         `"{fontface "Lora":lowest on submission and rider.}"', size(medium) color("$RUST") pos(7) span) ///
    xlabel(1 "Gaits" 2 "Impulsion" 3 "Submission" 4 "Rider", labcolor("$INK") noticks nogrid labsize(small)) xscale(alt lcolor(none) range(-1.4 4.5)) ///
    yscale(reverse range(0.4 `=`N' + 0.6') off) ylabel(none) xtitle("") ytitle("") ///
    legend(order(1 "0.18+ lower" 2 "lower" 3 "average" 4 "higher" 5 "0.18+ higher") rows(1) pos(12) symxsize(5) region(lcolor(none) fcolor(none)) size(small)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(13) ysize(17)
quietly graph export "$figs/part4_0_marks_by_breed_table.png", replace width(1625)
restore

/******************************************************************************
  4B  WHICH BOXES SHOW THE BREED GAP (charts 1 and 3, drawn in 4E)
******************************************************************************/
tempfile r3
tempname p3
quietly postfile `p3' str10 box double(plain plain_se same same_se) using `r3'
foreach b in gaits imp subm ridermk mov {
    fereg `b' nwf3, absorb(cj) cluster(hkid)
    local b0 = _b[_d_nwf3]
    local s0 = _se[_d_nwf3]
    local b1 = .
    local s1 = .
    if "`b'" != "mov" {
        fereg `b' nwf3 mov m2 m3, absorb(cj) cluster(hkid)
        local b1 = _b[_d_nwf3]
        local s1 = _se[_d_nwf3]
    }
    display as text "`b': same class + judge " %7.3f `b0' " (" %6.4f `s0' ");  same test " %7.3f `b1' " (" %6.4f `s1' ")"
    post `p3' ("`b'") (`b0') (`s0') (`b1') (`s1')
}
postclose `p3'
display as text "Expect same class + judge: gaits -0.340, impulsion -0.290, submission -0.153, rider -0.166, movements -0.200"
* check: same-test gaps with reghdfe, if it is installed
if `hasrhd' {
    foreach b in gaits imp subm ridermk {
        quietly reghdfe `b' nwf3 mov m2 m3, absorb(cj) vce(cluster hkid)
        display as text "reghdfe check, same test, `b': " %7.3f _b[nwf3] " (se " %6.4f _se[nwf3] ")"
    }
}
* Robustness for the "equally good test": linear and square controls for the movement average, vs the cubic
foreach b in gaits imp subm ridermk {
    quietly fereg `b' nwf3 mov, absorb(cj) cluster(hkid)
    local bl = _b[_d_nwf3]
    quietly fereg `b' nwf3 mov m2, absorb(cj) cluster(hkid)
    display as text "`b' same test, linear control " %7.3f `bl' ", square control " %7.3f _b[_d_nwf3]
}
display as text "Expect linear: gaits -0.230, impulsion -0.123, submission 0.079, rider 0.007"
display as text "Expect square: gaits -0.221, impulsion -0.116, submission 0.077, rider 0.015 (cubic: -0.221 / -0.116 / 0.077 / 0.015)"
display as text "Expect same test: gaits -0.221 (se 0.0033), impulsion -0.116, rider 0.015, submission 0.077 (se 0.0027)"
levelsof lvl, local(lvls)
foreach l of local lvls {
    foreach b in gaits subm {
        fereg `b' nwf3 if lvl == `l', absorb(cj) cluster(hkid)
        display as text "level `l' `b': " %7.3f _b[_d_nwf3]
    }
}
display as text "Expect by level (gaits, submission): Training -0.392, -0.210; First -0.359, -0.149; Second -0.309, -0.109; Third -0.285, -0.132; Fourth -0.274, -0.127"
foreach s in AA Open JR {
    foreach b in gaits imp subm ridermk {
        fereg `b' nwf3 if status == "`s'", absorb(cj) cluster(hkid)
        display as text "`s' `b': " %7.3f _b[_d_nwf3]
    }
}
display as text "Expect AA: -0.312 -0.255 -0.110 -0.120; Open: -0.356 -0.291 -0.144 -0.182; JR: -0.308 -0.259 -0.116 -0.132 (gaits imp subm rider)"
* random pairs: how often does the warmblood have the higher average? (horses with 3+ sheets, ties count half)
preserve
collapse (mean) gaits imp ridermk subm (count) n = gaits (first) nwf3, by(hlink)
keep if n >= 3
count
display as text "Expect: 18807 horses with 3+ sheets"
foreach v in gaits imp ridermk subm {
    replace `v' = round(`v', 1e-9)
    egen double rk_`v' = rank(`v')
    quietly summarize rk_`v' if nwf3 == 0
    local a = r(N)
    display as text "warmblood higher on `v': " %5.1f 100 * (r(sum) - `a' * (`a' + 1) / 2) / (`a' * (_N - `a')) "% of the time"
}
display as text "Expect: gaits 78.1%, impulsion 70.5%, rider 64.5%, submission 60.5%"
restore

/******************************************************************************
  4C  SAME TEST, BY BREED GROUP (text)
******************************************************************************/
foreach g in Friesian Pony/cob Cross/other Iberian Thoroughbred Morgan Arabian QH/Paint/App {
    local s = substr(ustrlower(subinstr("`g'", "/", "", .)), 1, 2)
    gen byte d_`s' = grp3 == "`g'"
}
foreach b in gaits imp subm ridermk {
    fereg `b' d_fr d_po d_cr d_ib d_th d_mo d_ar d_qh mov m2 m3, absorb(cj) cluster(hkid)
    display as text "same test, `b': Quarter Horse/Paint/App " %7.3f _b[_d_d_qh] ", Friesian " %7.3f _b[_d_d_fr]
}
display as text "Expect QH/Paint/App: gaits -0.354, impulsion -0.201, submission 0.138, rider 0.012"
display as text "Expect Friesian: gaits -0.086, impulsion -0.006, submission 0.030, rider 0.032"
drop d_*

/******************************************************************************
  4D  POINTS OF FINAL SCORE (chart 2, drawn in 4E)
******************************************************************************/
* points each box adds to the final %: coefficient x mark / max points x 100 (rider lines averaged, counted x2)
gen double pp_gaits   = 100 * 1 * gaits   / mx
gen double pp_imp     = 100 * 2 * imp     / mx
gen double pp_subm    = 100 * 2 * subm    / mx
gen double pp_ridermk = 100 * 2 * ridermk / mx
gen double pp_all = pp_gaits + pp_imp + pp_subm + pp_ridermk
fereg jpct nwf3, absorb(cj) cluster(hkid)
local pp_final = _b[_d_nwf3]
display as text "final % gap " %7.3f _b[_d_nwf3] "   Expect: -2.053"
foreach b in gaits imp subm ridermk all {
    fereg pp_`b' nwf3, absorb(cj) cluster(hkid)
    local b0 = _b[_d_nwf3]
    local pp_`b' = `b0'
    fereg pp_`b' nwf3 mov m2 m3, absorb(cj) cluster(hkid)
    display as text "points from `b': " %7.3f `b0' ";  same test " %7.3f _b[_d_nwf3]
}
display as text "Expect plain: gaits -0.106, impulsion -0.181, submission -0.098, rider -0.105, all four -0.490"
display as text "Expect same test: gaits -0.069, impulsion -0.071, submission 0.048, rider 0.008, all four -0.083"
* the final score without the gaits and impulsion boxes: how much of the gap goes away?
gen double noGI = 100 * (jpct / 100 * mx - gaits - 2 * imp) / (mx - 30)
fereg noGI nwf3, absorb(cj) cluster(hkid)
display as text "final % gap without gaits and impulsion " %7.2f _b[_d_nwf3] "   Expect: -1.95 (with them -2.053)"
drop noGI

/******************************************************************************
  4E  SAME RIDER, AND CHARTS 1 TO 4
******************************************************************************/
bysort rkid: egen byte mn = min(nwf3)
bysort rkid: egen byte mx_ = max(nwf3)
gen byte both = mn != mx_
egen tagr = tag(rkid) if both
count if tagr == 1
display as text "Expect: 3171 riders"
foreach b in gaits imp subm ridermk mov {
    fereg `b' nwf3 if both, absorb(cj) cluster(hkid)
    local b0 = _b[_d_nwf3]
    local s0_`b' = `b0'
    local s0se_`b' = _se[_d_nwf3]
    fereg `b' nwf3 if both, absorb(cj rkid) cluster(hkid)
    local sr_`b' = _b[_d_nwf3]
    local srse_`b' = _se[_d_nwf3]
    display as text "`b': " %7.3f `b0' " -> same rider " %7.3f _b[_d_nwf3] " (" %6.4f _se[_d_nwf3] "), gap narrows by " %4.0f 100 * (1 - _b[_d_nwf3] / `b0') "%"
}
display as text "Expect same-rider ranges (se): gaits 0.0055, impulsion 0.0060, submission 0.0073, rider 0.0049"
display as text "Expect: gaits -0.304 -> -0.260, impulsion -0.252 -> -0.198, submission -0.118 -> -0.073, rider -0.135 -> -0.080, movements -0.166 -> -0.118"
display as text "Expect (gap narrows by): gaits 15%, impulsion 21%, submission 38%, rider 40%"
drop mn mx_ both tagr
* the numbers for charts 1 to 4, one row per box
preserve
use `r3', clear
foreach v in s0 s0_se s1 s1_se pts {
    gen double `v' = .
}
foreach b in gaits imp subm ridermk mov {
    replace s0    = `s0_`b''   if box == "`b'"
    replace s0_se = `s0se_`b'' if box == "`b'"
    replace s1    = `sr_`b''   if box == "`b'"
    replace s1_se = `srse_`b'' if box == "`b'"
    if "`b'" != "mov" replace pts = `pp_`b'' if box == "`b'"
}
list box plain same s0 s1 pts, noobs clean
gen y5 = 5 * (box == "gaits") + 4 * (box == "imp") + 3 * (box == "mov") + 2 * (box == "ridermk") + 1 * (box == "subm")
gen y4 = cond(box == "gaits", 4, cond(box == "imp", 3, cond(box == "ridermk", 2, 1))) if box != "mov"
gen yp = cond(box == "imp", 4, cond(box == "gaits", 3, cond(box == "ridermk", 2, 1))) if box != "mov"
gen byte top2 = inlist(box, "gaits", "imp")
gen lo = plain - 1.96 * plain_se
gen hi = plain + 1.96 * plain_se
gen lab = string(plain, "%4.2f")
* chart 1: same class, same judge
twoway (rspike lo hi y5 if top2, horizontal lcolor("$RUST%55") lwidth(vthick)) (rspike lo hi y5 if !top2, horizontal lcolor("$GREY%55") lwidth(vthick)) ///
       (scatter y5 plain if top2, msymbol(O) mcolor("$RUST") msize(large)) (scatter y5 plain if !top2, msymbol(O) mcolor("$GREY") msize(large)) ///
       (scatter y5 lo if top2, msymbol(none) mlabel(lab) mlabpos(9) mlabcolor("$RUST") mlabsize(medsmall)) ///
       (scatter y5 lo if !top2, msymbol(none) mlabel(lab) mlabpos(9) mlabcolor("$GREY") mlabsize(medsmall)), ///
    xline(0, lcolor("$GREEN") lwidth(medthick)) text(5.55 0.004 "same as a" "warmblood", place(e) color("$GREEN") size(small)) ///
    text(4 -0.265 "almost as big as the gaits gap", place(e) color("$GREY") size(small)) text(1 -0.13 "a smaller gap than" "on the movements", place(e) justification(left) color("$GREY") size(small)) ///
    title(`"{fontface "Lora":Breed shows up most on gaits and impulsion}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Non-warmbloods compared with warmbloods, same class and same judge", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Warmblood types (American Warmbloods, Dutch Harness, Irish Sport Horses," ///
         "German Riding Ponies, warmblood crosses) count as non-warmbloods here." ///
         "Shaded band through each dot = 95% range. Rider = the average of the two rider marks." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":The gaits gap is about a third of a mark.}"', size(medium) color("$RUST") pos(7) span) ///
    ylabel(5 `""Gaits" "counts x1""' 4 `""Impulsion" "counts x2""' 3 `""Movements" "the test itself""' 2 `""Rider" "counts x2""' 1 `""Submission" "counts x2""', angle(0) labcolor("$INK") noticks nogrid) yscale(lcolor(none) range(0.5 5.8)) ///
    xlabel(-0.3(0.1)0, format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-0.4 0.06)) ///
    xtitle("Non-warmblood mark minus warmblood mark (0-10 scale)", color("$GREY") size(small)) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(16) ysize(10.4)
quietly graph export "$figs/part4_1_breed_shows_up_most.png", replace width(2000)
* chart 2: points off the final score
gen plab = string(pts, "%4.2f")
local fin = string(-1 * (`pp_final'), "%4.2f")
local two = string(-1 * (`pp_gaits' + `pp_imp'), "%4.2f")
twoway (bar pts yp if box == "imp", horizontal color("$RUST") barwidth(0.5)) (bar pts yp if box == "gaits", horizontal color("223 205 149") barwidth(0.5)) ///
       (bar pts yp if inlist(box, "ridermk", "subm"), horizontal color("217 211 196") barwidth(0.5)) ///
       (scatter yp pts, msymbol(none) mlabel(plab) mlabpos(9) mlabcolor("$INK") mlabsize(medium)), ///
    xline(0, lcolor("$GREEN") lwidth(medthick)) ///
    title(`"{fontface "Lora":Impulsion costs more points than gaits}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("What each box takes off a non-warmblood's final score," ///
         "in percentage points, same class and same judge", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Warmblood types (American Warmbloods, Dutch Harness, Irish Sport Horses," ///
         "German Riding Ponies, warmblood crosses) count as non-warmbloods here." ///
         "Impulsion has a smaller gap than gaits in marks, but it counts double." ///
         "Most of the whole gap in the final score comes from the movements." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":Gaits and impulsion together: `two' points out of `fin'.}"', size(medium) color("$RUST") pos(7) span) ///
    ylabel(4 `""Impulsion" "counts x2""' 3 `""Gaits" "counts x1""' 2 `""Rider" "counts x2""' 1 `""Submission" "counts x2""', angle(0) labcolor("$INK") noticks nogrid) yscale(lcolor(none) range(0.5 4.5)) ///
    xlabel(-0.2(0.05)0, format(%4.2f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-0.215 0.01)) ///
    xtitle("Percentage points of the final score", color("$GREY") size(small)) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(16) ysize(10.4)
quietly graph export "$figs/part4_2_impulsion_costs_more.png", replace width(2000)
* chart 3: the same average movement mark
gen lab_a = string(plain, "%4.2f")
gen lab_b = cond(same > 0.005, "+", "") + string(same, "%4.2f")
gen al = plain - 1.96 * plain_se
gen ah = plain + 1.96 * plain_se
gen bl = same - 1.96 * same_se
gen bh = same + 1.96 * same_se
twoway (pcspike y4 plain y4 same, lcolor("223 205 149") lwidth(vthick)) ///
       (rspike al ah y4, horizontal lcolor("$GREY%55") lwidth(vthick)) (rspike bl bh y4, horizontal lcolor("$RUST%55") lwidth(vthick)) ///
       (scatter y4 plain, msymbol(O) mcolor("$GREY") msize(large)) (scatter y4 same, msymbol(O) mcolor("$RUST") msize(large)) ///
       (scatter y4 al, msymbol(none) mlabel(lab_a) mlabpos(9) mlabcolor("$GREY") mlabsize(medsmall)) ///
       (scatter y4 bh, msymbol(none) mlabel(lab_b) mlabpos(3) mlabcolor("$RUST") mlabsize(medsmall)), ///
    xline(0, lcolor("$GREEN") lwidth(medthick)) text(4.55 0.004 "same as a warmblood", place(e) color("$GREEN") size(small)) ///
    title(`"{fontface "Lora":On similar tests, the submission gap flips}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Non-warmbloods compared with warmbloods, same class and same judge", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Warmblood types (American Warmbloods, Dutch Harness, Irish Sport Horses," ///
         "German Riding Ponies, warmblood crosses) count as non-warmbloods here." ///
         "Similar tests = the average movement mark held fixed. Shaded band = 95% range." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":Gaits and impulsion stay lower. The rider gap is almost gone.}"', size(medium) color("$RUST") pos(7) span) ///
    ylabel(4 "Gaits" 3 "Impulsion" 2 "Rider" 1 "Submission", angle(0) labcolor("$INK") noticks nogrid) yscale(lcolor(none) range(0.5 4.8)) ///
    xlabel(-0.3(0.1)0.1, format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-0.4 0.13)) ///
    xtitle("Non-warmblood mark minus warmblood mark (0-10 scale)", color("$GREY") size(small)) ytitle("") ///
    legend(order(4 "All tests" 5 "Tests with the same average movement mark") rows(1) pos(12) size(small) region(lcolor(none) fcolor(none))) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(16) ysize(10.4)
quietly graph export "$figs/part4_3_similar_tests.png", replace width(2000)
drop lab_a lab_b al ah bl bh
* chart 4: riders who showed both kinds of horse
gen shr = string(100 * (1 - s1 / s0), "%3.0f") + "%"
gen xs = 0.13
gen lab_a = string(s0, "%4.2f")
gen lab_b = cond(s1 > 0.005, "+", "") + string(s1, "%4.2f")
gen al = s0 - 1.96 * s0_se
gen ah = s0 + 1.96 * s0_se
gen bl = s1 - 1.96 * s1_se
gen bh = s1 + 1.96 * s1_se
twoway (pcspike y4 s0 y4 s1, lcolor("223 205 149") lwidth(vthick)) ///
       (rspike al ah y4, horizontal lcolor("$GREY%55") lwidth(vthick)) (rspike bl bh y4, horizontal lcolor("$GREEN%55") lwidth(vthick)) ///
       (scatter y4 s0, msymbol(O) mcolor("$GREY") msize(large)) (scatter y4 s1, msymbol(O) mcolor("$GREEN") msize(large)) ///
       (scatter y4 al, msymbol(none) mlabel(lab_a) mlabpos(9) mlabcolor("$GREY") mlabsize(medsmall)) ///
       (scatter y4 bh, msymbol(none) mlabel(lab_b) mlabpos(3) mlabcolor("$GREEN") mlabsize(medsmall)) ///
       (scatter y4 xs, msymbol(none) mlabel(shr) mlabpos(0) mlabcolor("$INK") mlabsize(medium)), ///
    xline(0, lcolor("$GREEN") lwidth(medthick)) text(4.55 0.004 "same as a" "warmblood", place(e) color("$GREEN") size(small)) text(4.55 0.13 "Gap" "narrows by", color("$INK") size(small)) ///
    title(`"{fontface "Lora":Same rider: gaits and impulsion gaps stay widest}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Only riders who showed both a warmblood and a non-warmblood, in both sets of dots", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Warmblood types (American Warmbloods, Dutch Harness, Irish Sport Horses," ///
         "German Riding Ponies, warmblood crosses) count as non-warmbloods here." ///
         "Both dots use the same riders and the same score sheets. Shaded band = 95% range." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":The rider takes about 0.05 of a mark off every gap.}"', size(medium) color("$RUST") pos(7) span) ///
    ylabel(4 "Gaits" 3 "Impulsion" 2 "Rider" 1 "Submission", angle(0) labcolor("$INK") noticks nogrid) yscale(lcolor(none) range(0.5 4.8)) ///
    xlabel(-0.3(0.1)0.1, format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-0.4 0.17)) ///
    xtitle("Non-warmblood mark minus warmblood mark (0-10 scale)", color("$GREY") size(small)) ytitle("") ///
    legend(order(4 "Same class and judge" 5 "Same rider too") rows(1) pos(12) size(small) region(lcolor(none) fcolor(none))) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(16) ysize(10.4)
quietly graph export "$figs/part4_4_same_rider.png", replace width(2000)
drop lab_a lab_b al ah bl bh
restore

/******************************************************************************
  4F  BY FINER BREED, SAME TEST (charts A2, A3)
******************************************************************************/
keep if sub != ""
bysort cj: gen ncj2 = _N
keep if ncj2 >= 2
count
display as text "Expect: 202549 sheets"
egen th = tag(sub hk)
bysort sub: egen nhs = total(th)
gen byte kp = nhs >= 100 & !inlist(sub, "Other", "Other cross", "Other pony/Iberian", "Other warmblood")
egen tk = tag(sub) if kp
count if tk == 1
display as text "Expect: 33 finer breeds with 100+ horses"
tempfile r3f
tempname pf
quietly postfile `pf' str12 box str40 sub byte wb long horses double(gap se) using `r3f'
foreach b in gaits imp ridermk subm {
    subgap `b', keepvar(kp) post(`pf') box(`b') controls(mov m2 m3) grpvar(grp3)
}
postclose `pf'
use `r3f', clear
list box sub gap se if inlist(sub, "Thoroughbred", "Quarter Horse", "American WB", "Danish"), noobs clean sepby(box)
display as text "Expect gaits: TB -0.219, QH -0.362, American WB -0.159, Danish 0.059"
display as text "Expect impulsion: TB -0.149, QH -0.209, American WB -0.106, Danish 0.024"
display as text "Expect rider: TB 0.005, QH 0.012; submission: TB 0.066, QH 0.141"
quietly save "$data/part4_finer_breeds.dta", replace
* checks for the text (one row per breed and mark)
quietly count if box == "gaits" & !wb & gap >= 0
display as text "breeds outside the warmblood group that do NOT get less on gaits: " r(N) "   Expect: 0"
quietly count if box == "subm" & !wb & gap - 1.96 * se <= 0
display as text "breeds outside the warmblood group with no clear extra submission: " r(N) "   Expect: 1 (Dutch Harness)"
quietly summarize gap if box == "ridermk"
display as text "rider marks: from " %5.3f r(min) " to " %5.3f r(max) "   Expect: within about 0.05 of warmbloods"
gen byte kind = cond(wb, 1, cond(inlist(sub, "American WB", "German Riding Pony", "Warmblood cross", "Dutch Harness", "Irish Sport Horse"), 2, 3))
replace sub = "American Warmblood" if sub == "American WB"
replace sub = "Canadian Warmblood" if sub == "Canadian WB"
gen lo = gap - 1.96 * se
gen hi = gap + 1.96 * se
gen lab = string(gap, "%4.2f")
replace lab = "+" + lab if gap > 0.005
* row order: A2 sorted by gaits, A3 by submission (top row = highest)
foreach pr in "gaits gaits imp A2_gaits_and_impulsion_by_breed" "subm subm ridermk A3_submission_and_rider_by_breed" {
    tokenize `pr'
    local sortby `1'
    local p1 `2'
    local p2 `3'
    local fname `4'
    preserve
    bysort sub: egen double key = max(cond(box == "`sortby'", gap, .))
    egen y = group(key sub)
    quietly summarize y, meanonly
    local N = r(max)
    local gl ""
    foreach b in `p1' `p2' {
        local nm = cond("`b'" == "gaits", "Gaits", cond("`b'" == "imp", "Impulsion", cond("`b'" == "subm", "Submission", "Rider")))
        local xl = cond("`sortby'" == "gaits", "-0.4(0.2)0", "0(0.1)0.1")
        local xn = cond("`sortby'" == "gaits", -0.45, -0.07)         // where the breed names end (left panel)
        local xv = cond("`sortby'" == "gaits", 0.10, 0.17)           // where the numbers start
        local xa = cond("`sortby'" == "gaits", -0.45, -0.07)
        if "`b'" == "`p1'" local xa = cond("`sortby'" == "gaits", -0.82, -0.27)
        local xb = cond("`sortby'" == "gaits", 0.20, 0.23)
        local wd = cond("`b'" == "`p1'", 60, 40)
        capture drop x0 x1
        gen x0 = `xn'
        gen x1 = `xv'
        local names ""
        if "`b'" == "`p1'" {
            local names (scatter y x0 if box == "`b'" & kind == 1, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$GREEN") mlabsize(small)) ///
                (scatter y x0 if box == "`b'" & kind == 2, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$LGTXT") mlabsize(small)) ///
                (scatter y x0 if box == "`b'" & kind == 3, msymbol(none) mlabel(sub) mlabpos(9) mlabcolor("$INK") mlabsize(small))
        }
        twoway (rspike lo hi y if box == "`b'" & kind == 1, horizontal lcolor("$GREEN%45") lwidth(thick)) ///
               (rspike lo hi y if box == "`b'" & kind == 2, horizontal lcolor("$LGREEN") lwidth(thick)) ///
               (rspike lo hi y if box == "`b'" & kind == 3, horizontal lcolor("$OGREY%45") lwidth(thick)) ///
               (scatter y gap if box == "`b'" & kind == 1, msymbol(circle) mcolor("$GREEN") msize(medium)) ///
               (scatter y gap if box == "`b'" & kind == 2, msymbol(circle) mfcolor("$LGREEN") mlcolor("$GREEN") msize(medium)) ///
               (scatter y gap if box == "`b'" & kind == 3, msymbol(circle) mcolor("$OGREY") msize(medium)) ///
               (scatter y x1 if box == "`b'" & kind == 1, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$GREEN") mlabsize(small)) ///
               (scatter y x1 if box == "`b'" & kind == 2, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$LGTXT") mlabsize(small)) ///
               (scatter y x1 if box == "`b'" & kind == 3, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$INK") mlabsize(small)) ///
               `names', ///
            xline(0, lcolor("$GREEN") lwidth(medthick)) text(`=`N' + 1' 0 "average warmblood", place(c) color("$GREEN") size(vsmall) box fcolor("$BG") lcolor("$BG")) ///
            title("`nm'", size(medium) color("$INK")) ylabel(none) yscale(range(0.4 `=`N' + 1.4') off) ///
            xlabel(`xl', format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks labsize(small)) xscale(range(`xa' `xb') lcolor(none)) ///
            xtitle("") ytitle("") legend(off) fxsize(`wd') graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(g_`b', replace) nodraw
        local gl `gl' g_`b'
    }
    local ttl = cond("`sortby'" == "gaits", "Breeds low on gaits are low on impulsion", "Other breeds get a bit more on submission")
    local tk = cond("`sortby'" == "gaits", "Haflingers, Paints and Quarter Horses lose most.", "On similar tests, Quarter Horses gain most: +0.14.")
    graph combine `gl', rows(1) ///
        title(`"{fontface "Lora":`ttl'}"', size(large) color("$INK") pos(11) justification(left) span) ///
        subtitle("Compared with the average warmblood with" ///
         "the same movement average, class and judge", size(small) color("$GREY") pos(11) justification(left) span) ///
        note("Warmblood types: American Warmbloods, Dutch Harness, Irish" ///
         "Sport Horses, German Riding Ponies and warmblood crosses." ///
         "Dark green = warmbloods, light green = warmblood types (not" ///
         "in the average warmblood), black names = other breeds." ///
         "Line = the range I'm fairly sure of (95%). Breeds with 100 or more horses." ///
         "Source: publicly available score sheets from select" ///
         "recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
        caption(`"{fontface "Lora":`tk'}"', size(medium) color("$RUST") pos(7) span) ///
        graphregion(color("$BG")) xsize(13) ysize(17)
    quietly graph export "$figs/part4_`fname'.png", replace width(1625)
    graph drop `gl'
    restore
}

/******************************************************************************
  4G  SAME HORSE, NEW RIDER (text)
  How much of a horse's consistency from show to show is left when somebody else rides it?
  One sheet per horse and show (drawn at random), marks compared with the average for the judge
  and level, pairs of shows within a year, horses that have pairs with the same rider AND pairs
  with a new rider. Each horse counts the same. Reported: correlation with a new rider divided by
  the correlation with the same rider, averaged over 20 random draws (one draw moves by a few points).
  Same horse = hlink from Part 0 (same name AND linked by a rider or a horse number), not the name alone.
******************************************************************************/
use "$data/sheets_breeds_all.dta", clear
keep if allbox
gen shows = cond(src == "a", "h" + show_id, ustrregexra(cls, "_.*$", ""))
egen long jgid = group(judge), missing
foreach b in gaits imp ridermk subm {
    quietly fereg `b' nwf3, absorb(jgid lvl) cluster(hkid)
    gen double z_`b' = _d_`b'
    local tot_`b' = 0
    local lo_`b' = 9
    local hi_`b' = 0
}
capture drop _d_*
keep sheet hlink shows rkid date z_*
sort sheet
tempfile zs one
quietly save `zs'
set seed 20261226
forvalues d = 1/20 {
    use `zs', clear
    sort sheet
    gen double u = runiform()
    bysort hlink shows (u sheet): keep if _n == 1
    keep hlink rkid date z_*
    gen long id = _n
    quietly save `one', replace
    rename (id rkid date z_gaits z_imp z_ridermk z_subm) (id2 rkid2 date2 y_gaits y_imp y_ridermk y_subm)
    quietly joinby hlink using `one'
    quietly keep if id < id2 & abs(date - date2) <= 365
    gen byte samer = rkid == rkid2
    bysort hlink (samer): keep if samer[1] != samer[_N]
    bysort hlink samer: gen double w = 1 / _N
    if `d' == 1 {
        egen byte th = tag(hlink)
        count if th
        display as text "Expect: about 1,750 horses"
    }
    foreach b in gaits imp ridermk subm {
        forvalues k = 0/1 {
            quietly {
                gen double t1 = w * (z_`b' + y_`b') if samer == `k'
                summarize t1, meanonly
                local num = r(sum)
                summarize w if samer == `k', meanonly
                local mu = `num' / 2 / r(sum)
                gen double t2 = w * (z_`b' - `mu') * (y_`b' - `mu') if samer == `k'
                gen double t3 = w * ((z_`b' - `mu')^2 + (y_`b' - `mu')^2) / 2 if samer == `k'
                summarize t2, meanonly
                local c = r(sum)
                summarize t3, meanonly
                local c`k' = `c' / r(sum)
                drop t1 t2 t3
            }
        }
        local sh = 100 * `c0' / `c1'
        local tot_`b' = `tot_`b'' + `sh' / 20
        local lo_`b' = cond(`d' == 1, `sh', min(`lo_`b'', `sh'))
        local hi_`b' = max(`hi_`b'', `sh')
    }
}
foreach b in gaits imp ridermk subm {
    display as text "`b': share kept with a new rider " %4.0f `tot_`b'' "% (20 draws: " %3.0f `lo_`b'' " to " %3.0f `hi_`b'' ")"
}
display as text "Expect (average, as in the post): gaits 87%, impulsion 61%, submission 43%, rider 25%, give or take 1-2 points"

/******************************************************************************
  PART 5 STARTS HERE
******************************************************************************/
/******************************************************************************
  5A  ONE ROW PER SHEET: THE WORST MOVEMENT AND THE AVERAGE OF ALL THE OTHERS
******************************************************************************/
* every class, also classes where the judge saw only one horse
use "$data/moves_all.dta", clear
merge m:1 sheet using "$data/sheets_part1_all.dta", keep(match) nogenerate keepusing(cj imp subm ridermk mmx)
keep if !missing(imp, subm, ridermk) & mmx > 0
keep sheet row mv coef mark cj
bysort sheet (row): gen int i = _n                       // place in the test, in sheet order
bysort sheet (mark i): gen double lo = mark[1]           // the worst mark (the first one, if tied)
bysort sheet (mark i): gen int li = i[1]
bysort sheet (mark i): gen double lc = coef[1]
gen byte islow = i == li
gen byte flyrow = islow & ustrregexm(mv, "flying|change of lead|changes? every") & !ustrregexm(mv, "simple")
* marks right before and right after the worst one, against the class average for that movement (same judge)
bysort cj i: egen double avgm = mean(mark)
gen double r  = mark - avgm
gen double r_prev = r if i == li - 1
gen double r_next = r if i == li + 1
gen double pts = mark * coef
gen byte b5 = mark < 5
collapse (sum) sw=pts sc=coef nlow=b5 (count) n=mark (max) r_prev r_next lo li lc fly=flyrow, by(sheet)
merge 1:1 sheet using "$data/sheets_part1_all.dta", keep(match) nogenerate
count
display as text "Expect: 226,350 sheets with all four boxes"
keep if n >= 10
count
display as text "Expect: 226,344 with 10 or more movement marks"
gen double oth = (sw - lo * lc) / (sc - lc)              // average of all the other movements, weighted by coefficient
gen double o1 = oth - 6.4
gen double o2 = o1^2
gen double o3 = o1^3
gen double col = gaits + 2 * imp + 2 * subm + 2 * ridermk   // points in the collective boxes
* the worst mark on the sheet; the comparison is sheets with nothing below 5
gen byte c01 = lo <= 1
gen byte c2  = lo > 1 & lo < 3
gen byte c3  = lo >= 3 & lo < 4
gen byte c4  = lo >= 4 & lo < 5
gen byte chg   = c01 & fly
gen byte notch = c01 & !fly
gen shows = cond(src == "a", "h" + show_id, ustrregexra(cls, "_.*$", ""))
egen long g_show  = group(shows)
egen long g_pair  = group(hk rk lvl), missing            // same horse, same rider, same level
egen long g_judge = group(judge), missing
egen long g_ride  = group(ride)
quietly compress
quietly save "$data/mistakes_sheets.dta", replace

/******************************************************************************
  5B  HOW OFTEN, AND WHAT THE MOVEMENT ITSELF COSTS (text)
******************************************************************************/
summarize c01, meanonly
display as text "share of sheets with a movement at 0 or 1: " %5.2f 100 * r(mean) "%  Expect: 1.64"
table lvl, contents(mean c01 n c01) format(%6.4f)
display as text "Expect (levels 1 to 5, in percent): 1.20, 1.04, 1.04, 2.97, 3.10"
gen byte only = nlow == 1 if c01
summarize only, meanonly
display as text "of those, it was the only mark below 5: " %5.1f 100 * r(mean) "%  Expect: 11.6"
gen double lost = (oth - lo) * lc if c01                 // points lost against the average of the other movements
summarize lost, meanonly
scalar m_lost = r(mean)
display as text "points lost on the movement itself: " %5.2f m_lost "  Expect: 6.97"
forvalues k = 1/2 {
    summarize lost if lc == `k', meanonly
    display as text "   coefficient `k': " %5.2f r(mean)
}
display as text "Expect: 4.83 and 9.76"
gen double lostp = 100 * lost / mx
summarize lostp, meanonly
display as text "   in percent of the test: " %5.2f r(mean) "  Expect: 2.00"
gen double onept = 100 / mx if c01
summarize onept, meanonly
scalar m_onept = r(mean)
* how often is submission the lowest of the four boxes, by the worst movement mark? (chart 1; raw shares)
gen byte worst = cond(lo >= 5, 0, cond(lo >= 4, 1, cond(lo >= 3, 2, cond(lo > 1, 3, 4))))
label define worst 0 "nothing below a 5" 1 "a 4" 2 "a 3" 3 "a 2" 4 "a 0 or 1"
label values worst worst
gen double minoth = min(gaits, imp, ridermk)
gen byte sublow = subm < minoth - 1e-9
table worst, contents(mean sublow n sublow) format(%6.3f)
display as text "Expect (nothing below 5, a 4, a 3, a 2, a 0 or 1, in percent): 34.3 / 48.6 / 64.0 / 72.4 / 74.8"
gen byte sub2 = minoth - subm >= 2 - 1e-9
summarize sub2 if lo < 3 & nlow == 1, meanonly
display as text "one mark of 2 or lower and nothing else below 5: submission 2 or more marks below every other box " %4.1f 100 * r(mean) "% of " %6.0fc r(N) " sheets"
display as text "Expect: 2.0% of 1,849 sheets"
preserve
collapse (mean) sublow, by(worst)
gen double pc = 100 * sublow
gen lab = string(pc, "%3.0f") + "%"
twoway (bar pc worst if worst == 0, color("133 130 123") barwidth(0.62)) (bar pc worst if worst == 1, color("$RUST*0.45") barwidth(0.62)) ///
       (bar pc worst if worst == 2, color("$RUST*0.65") barwidth(0.62)) (bar pc worst if worst == 3, color("$RUST*0.85") barwidth(0.62)) ///
       (bar pc worst if worst == 4, color("$RUST") barwidth(0.62)) ///
       (scatter pc worst, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(large)) ///
       (pcarrowi 66 0.45 58 0.84, lcolor("$GREY") mcolor("$GREY") lwidth(medthin) msize(medium) barbsize(medium)), ///
    text(71 -0.3 "{it:when the worst mark is a 4,}" "{it:it's already a coin flip}", placement(e) justification(left) color("$GREY") size(small)) ///
    title(`"{fontface "Lora":With a 3 or lower, submission is usually the lowest box}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of tests where submission is lower than gaits, impulsion and the rider mark", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    caption(`"{fontface "Lora":With no bad marks, that happens on only 1 test in 3.}"', size(medium) color("$RUST") pos(7)) ///
    xlabel(0 `""nothing" "below a 5""' 1 "a 4" 2 "a 3" 3 "a 2" 4 "a 0 or 1", labcolor("$INK") noticks nogrid) xscale(lcolor("$GRID")) ///
    ylabel(none) yscale(range(0 85) lcolor(none)) xtitle("Worst movement mark on the test", color("$GREY") size(medsmall)) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(16) ysize(9)
quietly graph export "$figs/part5_1_submission_is_the_lowest_box.png", replace width(2000)
restore

/******************************************************************************
  5C  THE REGRESSIONS
  Collective mark on the worst mark (0-1, 2, 3, 4; left out: nothing below 5),
  holding fixed the average of the other movements (with its square and cube).
  Main version: same horse + rider + level, and same judge (fixed effects).
  Standard errors are clustered by show.
******************************************************************************/
capture mata: mata drop fe2()
mata:
void fe2(string scalar vars, string scalar g1, string scalar g2, string scalar touse)
{
    // take out the averages of one or two sets of groups, going back and forth until nothing moves
    real matrix X, S, G, m
    real colvector N1, N2, g
    real scalar i, f, it, ch, nf
    st_view(X = ., ., tokens(vars), touse)
    m  = X
    nf = (g2 == "" ? 1 : 2)
    G  = st_data(., tokens(nf == 1 ? g1 : g1 + " " + g2), touse)
    for (it = 1; it <= (nf == 1 ? 1 : 300); it++) {
        ch = 0
        for (f = 1; f <= nf; f++) {
            g  = G[., f]
            S  = J(max(g), cols(m), 0)
            N1 = J(max(g), 1, 0)
            for (i = 1; i <= rows(m); i++) {
                S[g[i], .] = S[g[i], .] + m[i, .]
                N1[g[i]] = N1[g[i]] + 1
            }
            N2 = N1 :+ (N1 :== 0)
            S  = S :/ N2
            m  = m - S[g, .]
            ch = max((ch, max(abs(S))))
        }
        if (ch < 1e-8) break
    }
    X[., .] = m
}
end
capture program drop twice
program define twice
    * twice <marks> [if], x(<worst-mark dummies>) c(<controls>) a(<one or two groups>) tag(<name>)
    syntax varlist(numeric) [if], X(varlist numeric) A(varlist) TAG(string) [C(varlist numeric)]
    preserve
    marksample touse
    markout `touse' `x' `c'
    quietly keep if `touse'
    * leave out groups with a single sheet, until none is left
    local go 1
    while `go' {
        local before = _N
        foreach g of local a {
            quietly bysort `g': keep if _N > 1
        }
        local go = _N < `before'
    }
    display as text _newline "`tag': " %9.0fc _N " sheets"
    foreach v of local x {
        quietly count if `v' == 1
        display as text "   `v' = 1 on " %8.0fc r(N)
    }
    local dl ""
    foreach v in `varlist' `x' `c' {
        quietly gen double d_`v' = `v'
        local dl `dl' d_`v'
    }
    local dx ""
    foreach v in `x' `c' {
        local dx `dx' d_`v'
    }
    local a1 : word 1 of `a'
    local a2 : word 2 of `a'
    gen byte all1 = 1
    mata: fe2("`dl'", "`a1'", "`a2'", "all1")
    foreach y of local varlist {
        quietly regress d_`y' `dx', noconstant vce(cluster g_show)
        foreach v of local x {
            local b  = _b[d_`v']
            local lo = `b' - 1.96 * _se[d_`v']
            local hi = `b' + 1.96 * _se[d_`v']
            display as text "   `y' `v' " %7.3f `b' "  [" %6.3f `lo' ", " %6.3f `hi' "]"
            post PM ("`tag'") ("`y'") ("`v'") (`b') (`lo') (`hi')
        }
    }
    restore
end
tempfile res
capture postclose PM
quietly postfile PM str16 tag str8 y str8 x double(b lo hi) using `res', replace
local box gaits imp subm ridermk col
local W c01 c2 c3 c4
local O o1 o2 o3
use "$data/mistakes_sheets.dta", clear
twice `box', x(`W') c(`O') a(g_pair g_judge) tag(main)
display as text "Expect: 217,249 sheets; c01 3,516, c2 7,445, c3 18,550, c4 76,741"
display as text "Expect gaits: c01 0.086 [0.075, 0.098], c2 0.077 [0.067, 0.086], c3 0.055 [0.049, 0.061], c4 0.037 [0.033, 0.040]"
display as text "Expect imp: c01 0.068 [0.051, 0.085], c2 0.064 [0.054, 0.074], c3 0.053 [0.047, 0.059], c4 0.038 [0.035, 0.042]"
display as text "Expect subm: c01 -0.430 [-0.455, -0.405], c2 -0.363 [-0.378, -0.348], c3 -0.222 [-0.231, -0.213], c4 -0.068 [-0.072, -0.063]"
display as text "Expect ridermk: c01 -0.037 [-0.050, -0.024], c2 -0.016 [-0.024, -0.008], c3 -0.009 [-0.014, -0.004], c4 0.008 [0.004, 0.011]"
display as text "Expect col: c01 -0.711 [-0.788, -0.634], c2 -0.552 [-0.601, -0.504], c3 -0.300 [-0.328, -0.272], c4 -0.006 [-0.023, 0.010]"
gen long g_cj = cj
twice `box', x(`W') c(`O') a(g_cj) tag(class_judge)
display as text "Expect: 214,944 sheets; c01 3,435, c2 7,386, c3 18,397, c4 75,765"
display as text "Expect gaits: c01 0.222 [0.207, 0.238], c2 0.189 [0.177, 0.200], c3 0.147 [0.140, 0.155], c4 0.086 [0.081, 0.090]"
display as text "Expect imp: c01 0.150 [0.133, 0.167], c2 0.144 [0.133, 0.155], c3 0.124 [0.117, 0.130], c4 0.078 [0.074, 0.082]"
display as text "Expect subm: c01 -0.488 [-0.515, -0.460], c2 -0.419 [-0.436, -0.402], c3 -0.261 [-0.271, -0.251], c4 -0.090 [-0.096, -0.085]"
display as text "Expect ridermk: c01 0.005 [-0.011, 0.020], c2 0.016 [0.007, 0.026], c3 0.023 [0.017, 0.029], c4 0.024 [0.020, 0.028]"
display as text "Expect col: c01 -0.444 [-0.524, -0.364], c2 -0.329 [-0.383, -0.274], c3 -0.081 [-0.112, -0.051], c4 0.109 [0.090, 0.128]"
twice `box' if nlow <= 1, x(`W') c(`O') a(g_pair g_judge) tag(only)
display as text "Expect: 157,028 sheets; c01 382, c2 1,238, c3 4,532, c4 42,385"
display as text "Expect gaits: c01 0.014 [-0.017, 0.046], c2 0.045 [0.027, 0.063], c3 0.028 [0.018, 0.037], c4 0.024 [0.020, 0.027]"
display as text "Expect imp: c01 0.004 [-0.030, 0.037], c2 -0.002 [-0.020, 0.015], c3 0.006 [-0.004, 0.017], c4 0.019 [0.015, 0.023]"
display as text "Expect subm: c01 -0.415 [-0.468, -0.363], c2 -0.294 [-0.318, -0.271], c3 -0.195 [-0.208, -0.181], c4 -0.069 [-0.074, -0.064]"
display as text "Expect ridermk: c01 -0.068 [-0.093, -0.044], c2 -0.039 [-0.056, -0.022], c3 -0.030 [-0.038, -0.021], c4 -0.004 [-0.007, -0.000]"
display as text "Expect col: c01 -0.946 [-1.103, -0.790], c2 -0.627 [-0.708, -0.545], c3 -0.408 [-0.450, -0.366], c4 -0.084 [-0.101, -0.066]"
twice `box' if lvl <= 3, x(`W') c(`O') a(g_pair g_judge) tag(trn_2nd)
display as text "Expect: 156,246 sheets; c01 1,679, c2 4,021, c3 10,457, c4 48,861"
display as text "Expect gaits: c01 0.075 [0.057, 0.092], c2 0.076 [0.064, 0.088], c3 0.058 [0.050, 0.066], c4 0.034 [0.030, 0.038]"
display as text "Expect imp: c01 0.061 [0.035, 0.087], c2 0.064 [0.050, 0.077], c3 0.054 [0.046, 0.062], c4 0.033 [0.029, 0.037]"
display as text "Expect subm: c01 -0.422 [-0.458, -0.386], c2 -0.396 [-0.417, -0.376], c3 -0.238 [-0.250, -0.226], c4 -0.073 [-0.079, -0.068]"
display as text "Expect ridermk: c01 -0.017 [-0.037, 0.004], c2 -0.016 [-0.028, -0.005], c3 -0.008 [-0.015, -0.002], c4 0.006 [0.003, 0.010]"
display as text "Expect col: c01 -0.682 [-0.798, -0.565], c2 -0.623 [-0.689, -0.556], c3 -0.327 [-0.363, -0.291], c4 -0.034 [-0.052, -0.015]"
twice `box' if lvl >= 4, x(chg notch c2 c3 c4) c(`O') a(g_pair g_judge) tag(third_fourth)
display as text "Expect: 60,996 sheets; chg 1,208, notch 629, c2 3,424, c3 8,091, c4 27,878"
display as text "Expect gaits: chg 0.118 [0.096, 0.139], notch 0.081 [0.049, 0.112], c2 0.081 [0.067, 0.095], c3 0.056 [0.046, 0.065], c4 0.045 [0.039, 0.052]"
display as text "Expect imp: chg 0.097 [0.073, 0.121], notch 0.057 [0.018, 0.096], c2 0.070 [0.055, 0.085], c3 0.058 [0.048, 0.067], c4 0.051 [0.044, 0.058]"
display as text "Expect subm: chg -0.372 [-0.408, -0.337], notch -0.508 [-0.559, -0.458], c2 -0.309 [-0.330, -0.288], c3 -0.186 [-0.200, -0.172], c4 -0.049 [-0.056, -0.041]"
display as text "Expect ridermk: chg -0.064 [-0.084, -0.044], notch -0.031 [-0.058, -0.004], c2 -0.015 [-0.027, -0.003], c3 -0.009 [-0.018, -0.000], c4 0.011 [0.005, 0.017]"
display as text "Expect col: chg -0.561 [-0.676, -0.446], notch -0.884 [-1.047, -0.721], c2 -0.427 [-0.494, -0.360], c3 -0.220 [-0.263, -0.176], c4 0.071 [0.042, 0.101]"
twice r_prev, x(`W') a(g_pair g_judge) tag(before)
display as text "Expect: 196,858 sheets; c01 3,403, c2 7,084, c3 17,821, c4 72,845"
display as text "Expect r_prev: c01 -0.952 [-0.995, -0.908], c2 -0.642 [-0.668, -0.615], c3 -0.411 [-0.425, -0.398], c4 -0.146 [-0.153, -0.140]"
twice r_next, x(`W') a(g_pair g_judge) tag(after)
display as text "Expect: 214,819 sheets; c01 3,504, c2 7,402, c3 18,452, c4 76,248"
display as text "Expect r_next: c01 -0.940 [-0.993, -0.887], c2 -0.688 [-0.719, -0.658], c3 -0.478 [-0.495, -0.462], c4 -0.239 [-0.248, -0.229]"
* two or more judges on the same ride (source A only): compared with the other judge
bysort ride: gen int nj = _N
twice `box' if src == "a" & nj >= 2, x(`W') c(`O') a(g_ride g_judge) tag(two_judges)
display as text "Expect: 49,443 sheets; c01 714, c2 1,522, c3 3,781, c4 17,027"
display as text "Expect gaits: c01 0.033 [-0.012, 0.078], c2 0.006 [-0.026, 0.038], c3 0.002 [-0.018, 0.023], c4 -0.005 [-0.016, 0.007]"
display as text "Expect imp: c01 0.018 [-0.034, 0.069], c2 0.008 [-0.025, 0.042], c3 0.016 [-0.005, 0.037], c4 0.017 [0.005, 0.030]"
display as text "Expect subm: c01 -0.190 [-0.262, -0.117], c2 -0.170 [-0.210, -0.130], c3 -0.093 [-0.114, -0.072], c4 -0.038 [-0.050, -0.026]"
display as text "Expect ridermk: c01 -0.063 [-0.107, -0.020], c2 -0.028 [-0.056, -0.001], c3 -0.016 [-0.034, 0.001], c4 0.001 [-0.009, 0.011]"
display as text "Expect col: c01 -0.437 [-0.692, -0.183], c2 -0.374 [-0.517, -0.231], c3 -0.185 [-0.264, -0.105], c4 -0.043 [-0.090, 0.004]"
* level by level: all tests, and tests where the 0 or 1 was the only mark below 5
forvalues l = 1/5 {
    twice `box' if lvl == `l', x(`W') c(`O') a(g_pair g_judge) tag(lvl`l')
    twice `box' if lvl == `l' & nlow <= 1, x(`W') c(`O') a(g_pair g_judge) tag(only`l')
}
display as text "Expect lvl1: 57,686 sheets, c01 674; subm c01 -0.404 [-0.457, -0.350]"
display as text "Expect only1: 49,627 sheets, c01 103; subm c01 -0.454 [-0.541, -0.368]"
display as text "Expect lvl2: 60,465 sheets, c01 621; subm c01 -0.392 [-0.448, -0.335]"
display as text "Expect only2: 48,335 sheets, c01 68; subm c01 -0.460 [-0.587, -0.332]"
display as text "Expect lvl3: 38,061 sheets, c01 383; subm c01 -0.493 [-0.568, -0.417]"
display as text "Expect only3: 24,563 sheets, c01 36; subm c01 -0.446 [-0.634, -0.259]"
display as text "Expect lvl4: 39,082 sheets, c01 1,155; subm c01 -0.416 [-0.454, -0.378]"
display as text "Expect only4: 21,800 sheets, c01 108; subm c01 -0.367 [-0.456, -0.277]"
display as text "Expect lvl5: 21,888 sheets, c01 681; subm c01 -0.418 [-0.468, -0.368]"
display as text "Expect only5: 12,579 sheets, c01 66; subm c01 -0.344 [-0.446, -0.243]"
* over time: through 2022 against since 2023 (new USEF tests), all judges, then only the judges who scored in both periods
gen byte era = year >= 2023
gen byte nojudge = judge == ""
bysort g_judge: egen byte era0 = min(era)
bysort g_judge: egen byte era1 = max(era)
gen byte botheras = era0 != era1 & !nojudge
egen tagj = tag(g_judge) if botheras
count if tagj == 1
display as text "Expect: 177 judges in both periods"
twice `box' if !era, x(`W') c(`O') a(g_pair g_judge) tag(to2022)
twice `box' if era, x(`W') c(`O') a(g_pair g_judge) tag(from2023)
twice `box' if !era & botheras, x(`W') c(`O') a(g_pair g_judge) tag(to2022_same)
twice `box' if era & botheras, x(`W') c(`O') a(g_pair g_judge) tag(from2023_same)
* the same in five periods (chart 5)
local ends "2016 2019 2022 2024 2026"
local i = 0
foreach y0 in 2013 2017 2020 2023 2025 {
    local ++i
    local y1 : word `i' of `ends'
    twice `box' if inrange(year, `y0', `y1'), x(`W') c(`O') a(g_pair g_judge) tag(per`y0')
}
display as text "Expect to2022: 110,859 sheets, c01 1,600; subm c01 -0.486 [-0.523, -0.448]"
display as text "Expect from2023: 105,856 sheets, c01 1,896; subm c01 -0.387 [-0.419, -0.355]"
display as text "Expect to2022_same: 96,118 sheets, c01 1,398; subm c01 -0.507 [-0.546, -0.468]"
display as text "Expect from2023_same: 90,318 sheets, c01 1,685; subm c01 -0.384 [-0.419, -0.349]"
display as text "Expect per2013: 24,258 sheets, c01 292; subm c01 -0.439 [-0.534, -0.345]"
display as text "Expect per2017: 45,148 sheets, c01 634; subm c01 -0.483 [-0.538, -0.429]"
display as text "Expect per2020: 40,905 sheets, c01 658; subm c01 -0.513 [-0.574, -0.452]"
display as text "Expect per2023: 50,726 sheets, c01 903; subm c01 -0.392 [-0.439, -0.345]"
display as text "Expect per2025: 54,426 sheets, c01 975; subm c01 -0.390 [-0.432, -0.348]"
* the two rider lines apart (the score sheet lists "accuracy of test" under the use of the aids)
twice ridaids ridseat, x(`W') c(`O') a(g_pair g_judge) tag(rider_lines)
display as text "Expect: 217,206 sheets; ridaids c01 -0.139 [-0.157, -0.120], c2 -0.090, c3 -0.049, c4 -0.006; ridseat c01 0.064 [0.051, 0.078], c2 0.059, c3 0.032, c4 0.021"
postclose PM
use `res', clear
quietly save "$data/mistakes_results.dta", replace
quietly export delimited using "$data/mistakes_results.csv", replace
summarize b if tag == "main" & y == "col" & x == "c01", meanonly
display as text "points lost in the collective boxes: " %5.2f -r(mean) " = " %4.1f 100 * -r(mean) / m_lost "% of the points lost on the movement, " %4.2f -r(mean) * m_onept "% of the test"
display as text "Expect: 0.71 = 10.2%, 0.21%"

/******************************************************************************
  5D  CHARTS
******************************************************************************/
* (chart 1, the share of tests where submission is the lowest box, is in section B)
* chart 2: every collective mark, by the worst mark on the test; one panel each, all drawn the same way
use "$data/mistakes_results.dta", clear
keep if tag == "main" & y != "col"
gen double pos = cond(x == "c4", 1, cond(x == "c3", 2, cond(x == "c2", 3, 4)))
gen byte panel = cond(y == "subm", 1, cond(y == "ridermk", 2, cond(y == "imp", 3, 4)))
label define panel 1 "Submission" 2 "Rider" 3 "Impulsion" 4 "Gaits"
label values panel panel
gen lab = string(b, "%5.2f")
replace lab = "+" + lab if b > 0
gen byte lpos = cond(b > 0, 12, 6)
sort panel pos
list panel x b lo hi, noobs sepby(panel)
* notes with arrows: from (ax1, ay1) to (ax2, ay2), two lines of text per panel
gen double ay1 = cond(panel == 1, 0.08, -0.24) if pos == 1 & panel != 3
gen double ax1 = cond(panel == 1, 1.85, cond(panel == 2, 3.1, 3.2)) if pos == 1 & panel != 3
gen double ay2 = cond(panel == 1, -0.045, cond(panel == 2, -0.12, 0.06)) if pos == 1 & panel != 3
gen double ax2 = cond(panel == 1, 1.15, cond(panel == 2, 3.9, 3.95)) if pos == 1 & panel != 3
gen double nx = cond(panel == 1, 1.9, cond(panel == 2, 1, 0.6)) if pos <= 2 & panel != 3
gen double ny = cond(panel == 1, 0.13, -0.28) - 0.045 * (pos - 1) if pos <= 2 & panel != 3
gen str60 nt = ""
replace nt = cond(pos == 1, "{it:a 4 barely}", "{it:matters}") if panel == 1 & pos <= 2
replace nt = cond(pos == 1, "{it:the rider mark}", "{it:hardly moves}") if panel == 2 & pos <= 2
replace nt = cond(pos == 1, "{it:gaits and impulsion even}", "{it:go up a tiny bit}") if panel == 4 & pos <= 2
twoway (line b pos if panel == 1, lcolor("$RUST*0.4")) (line b pos if panel > 1, lcolor("$GREEN*0.4")) ///
       (rcap lo hi pos if panel == 1, lcolor("$RUST") lwidth(medthick)) (rcap lo hi pos if panel > 1, lcolor("$GREEN") lwidth(medthick)) ///
       (scatter b pos if panel == 1, mcolor("$RUST") msize(medlarge) mlabel(lab) mlabvposition(lpos) mlabgap(3) mlabcolor("$RUST") mlabsize(small)) ///
       (scatter b pos if panel > 1, mcolor("$GREEN") msize(medlarge) mlabel(lab) mlabvposition(lpos) mlabgap(3) mlabcolor("$GREEN") mlabsize(small)) ///
       (pcarrow ay1 ax1 ay2 ax2, lcolor("$GREY") mcolor("$GREY") lwidth(medthin) msize(medium) barbsize(medium)) ///
       (scatter ny nx, msymbol(none) mlabel(nt) mlabpos(3) mlabgap(0) mlabcolor("$GREY") mlabsize(small)), ///
    by(panel, rows(1) legend(off) ///
       title(`"{fontface "Lora":A bad mark lowers submission, not the other boxes}"', size(large) color("$INK") pos(11) justification(left) span) ///
       subtitle("Change in each collective mark, by the worst movement mark on the test", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
       note("Compared with the same horse and rider's tests where nothing scored below a 5, allowing for the judge and the rest of the test." ///
            "Line = the range I'm fairly sure of (95%); some are smaller than the dot." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
       caption(`"{fontface "Lora":After a 0 or 1, submission drops by almost half a mark.}"', size(medium) color("$RUST") pos(7) span) ///
       graphregion(color("$BG")) plotregion(color("$BG"))) ///
    subtitle(, fcolor("$BG") lcolor("$BG") color("$INK") size(medium) pos(11)) yline(0, lcolor("$GREY")) ///
    xlabel(1 "4" 2 "3" 3 "2" 4 "0-1", noticks labcolor("$GREY")) xscale(range(0.5 4.5) lcolor("$GRID")) ///
    ylabel(-0.4 "-0.4" -0.2 "-0.2" 0 "0", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) yscale(range(-0.56 0.2) lcolor(none)) ///
    xtitle("Worst movement mark on the test", color("$GREY")) ytitle("Change in the collective mark, in points", color("$GREY")) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(15.6) ysize(8)
quietly graph export "$figs/part5_2_submission_drops.png", replace width(2440)

* chart 3: is it just a bad ride? the drop in submission, five ways
use "$data/mistakes_results.dta", clear
keep if y == "subm" & ((x == "c01" & inlist(tag, "main", "only", "two_judges")) | (tag == "third_fourth" & inlist(x, "chg", "notch")))
assert _N == 5
gen byte row = cond(tag == "main", 5, cond(tag == "only", 4, cond(x == "chg", 3, cond(x == "notch", 2, 1))))
gen lab = string(b, "%5.2f")
gsort -row
list tag x b lo hi, noobs
twoway (rcap lo hi row, horizontal lcolor("$RUST") lwidth(medthick)) ///
       (scatter row b, mcolor("$RUST") msize(large) mlabel(lab) mlabpos(12) mlabgap(2) mlabcolor("$RUST") mlabsize(medsmall)) ///
       (pcarrowi 4.4 -0.18 4.05 -0.35, lcolor("$GREY") mcolor("$GREY") lwidth(medthin) msize(medium) barbsize(medium)) (pcarrowi 2.6 -0.2 2.95 -0.325, lcolor("$GREY") mcolor("$GREY") lwidth(medthin) msize(medium) barbsize(medium)) (pcarrowi 1 -0.32 1 -0.275, lcolor("$GREY") mcolor("$GREY") lwidth(medthin) msize(medium) barbsize(medium)), ///
    text(4.4 -0.175 "{it:one bad mark}" "{it:is enough}", placement(e) justification(left) color("$GREY") size(small)) ///
    text(2.55 -0.195 "{it:a missed change}" "{it:costs a bit less}", placement(e) justification(left) color("$GREY") size(small)) ///
    text(1 -0.6 "{it:both judges saw the same horse,}" "{it:so part of it may be the ride}", placement(e) justification(left) color("$GREY") size(small)) ///
    xline(0, lcolor("$GREY")) ///
    title(`"{fontface "Lora":Submission drops even when the rest was fine}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Change in the submission mark when a movement gets a 0 or 1", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Compared with the same horse and rider's tests where nothing scored below a 5, allowing for the judge and the rest of the test." ///
         "Last row: the judge who gave the 0 or 1, compared with the other judge of the same ride. Line = the range I'm fairly sure of (95%)." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":When two judges score the same ride, the drop is about half as big.}"', size(medium) color("$RUST") pos(7) span) ///
    ylabel(5 "Every test with a 0 or 1" 4 "It was the only mark below a 5" 3 `""Missed flying change" "Third and Fourth Level""' 2 `""Any other movement" "Third and Fourth Level""' 1 "Two judges, same ride", angle(0) noticks nogrid labsize(small) labcolor("$INK")) ///
    yscale(range(0.5 5.6) lcolor(none)) xscale(range(-0.6 0.03) lcolor("$GRID")) ///
    xlabel(-0.6 "-0.6" -0.4 "-0.4" -0.2 "-0.2" 0 "no change", grid glcolor("$GRID") labcolor("$GREY") noticks) ///
    xtitle("Change in the submission mark, in points", color("$GREY")) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part5_3_not_just_a_bad_ride.png", replace width(2000)

* chart 4: level by level
use "$data/mistakes_results.dta", clear
keep if y == "subm" & x == "c01" & ustrregexm(tag, "^(lvl|only)[1-5]$")
assert _N == 10
gen byte lvl  = real(substr(tag, -1, 1))
gen byte only = substr(tag, 1, 4) == "only"
gen lab = string(b, "%5.2f")
sort only lvl
list only lvl b lo hi, noobs sepby(only)
keep if !only                                            // the chart shows all tests with a 0 or 1; the only-bad-mark rows are listed above
twoway (rcap lo hi lvl, lcolor("$RUST") lwidth(medthick)) ///
       (scatter b lvl, mcolor("$RUST") msize(large) mlabel(lab) mlabpos(3) mlabgap(3) mlabcolor("$INK") mlabsize(medium)) ///
       (pcarrowi -0.17 2.9 -0.4 3, lcolor("$GREY") mcolor("$GREY") lwidth(medthin) msize(medium) barbsize(medium)), ///
    text(-0.11 2.05 "{it:Second looks the toughest, but its range}" "{it:overlaps with the other levels}", placement(e) justification(left) color("$GREY") size(small)) ///
    yline(0, lcolor("$GREY")) ///
    title(`"{fontface "Lora":It happens at every level}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Change in the submission mark when a movement gets a 0 or 1", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Compared with the same horse and rider's tests where nothing scored below a 5, allowing for the judge and the rest of the test." ///
         "Line = the range I'm fairly sure of (95%)." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":From Training to Fourth, the drop is 0.4 to 0.5.}"', size(medium) color("$RUST") pos(7) span) ///
    xlabel(1 "Training" 2 "First" 3 "Second" 4 "Third" 5 "Fourth", noticks labcolor("$INK")) xscale(range(0.5 5.5) lcolor("$GRID")) ///
    ylabel(-0.6 "-0.6" -0.4 "-0.4" -0.2 "-0.2" 0 "no change", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) yscale(range(-0.7 0.03) lcolor(none)) ///
    xtitle("") ytitle("Change in the submission mark, in points", color("$GREY")) ///
    legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part5_4_every_level.png", replace width(2000)

* chart 5: over time, five periods
use "$data/mistakes_results.dta", clear
keep if y == "subm" & x == "c01"
foreach t in to2022 from2023 to2022_same from2023_same {      // the years together: wide bars, big numbers, bottom line
    summarize b if tag == "`t'", meanonly
    assert r(N) == 1
    local v_`t' = r(mean)
    local s_`t' = string(r(mean), "%5.2f")
}
keep if ustrregexm(tag, "^per20[0-9][0-9]$")
assert _N == 5
gen int y0 = real(substr(tag, 4, 4))
sort y0
gen byte pos = _n
gen lab = string(b, "%5.2f")
list y0 b lo hi, noobs
twoway (pci `v_to2022' 0.55 `v_to2022' 3.45, lcolor("133 130 123*0.35") lwidth(vvthick)) (pci `v_from2023' 3.55 `v_from2023' 5.45, lcolor("$RUST*0.35") lwidth(vvthick)) ///
       (rcap lo hi pos if y0 < 2023, lcolor("133 130 123") lwidth(medthick)) (rcap lo hi pos if y0 >= 2023, lcolor("$RUST") lwidth(medthick)) ///
       (scatter b pos if y0 < 2023, mcolor("133 130 123") msize(large) mlabel(lab) mlabpos(4) mlabgap(3) mlabcolor("133 130 123") mlabsize(small)) ///
       (scatter b pos if y0 >= 2023, mcolor("$RUST") msize(large) mlabel(lab) mlabpos(4) mlabgap(3) mlabcolor("$RUST") mlabsize(small)) ///
       (pcarrowi -0.07 3.2 -0.09 3.46, lcolor("$GREY") mcolor("$GREY") lwidth(medthin) msize(medium) barbsize(medium)) (pcarrowi -0.31 1.25 -0.465 1.6, lcolor("$GREY") mcolor("$GREY") lwidth(medthin) msize(medium) barbsize(medium)) (pcarrowi -0.49 4.6 -0.41 4.6, lcolor("$GREY") mcolor("$GREY") lwidth(medthin) msize(medium) barbsize(medium)), ///
    xline(3.5, lcolor("$GREY") lpattern(dash)) ///
    text(-0.20 1.72 "`s_to2022'", placement(e) color("$INK") size(huge)) text(-0.27 1.74 "through 2022", placement(e) color("$GREY") size(small)) ///
    text(-0.16 4.2 "`s_from2023'", placement(e) color("$RUST") size(huge)) text(-0.23 4.22 "since 2023", placement(e) color("$RUST") size(small)) ///
    text(-0.065 2.5 "{it:new USEF tests}" "{it:come out}", placement(e) justification(left) color("$GREY") size(small)) ///
    text(-0.29 0.58 "{it:almost half a mark}", placement(e) justification(left) color("$GREY") size(small)) ///
    text(-0.53 4.2 "{it:about 0.1 less, in both}" "{it:groups of years}", placement(e) justification(left) color("$GREY") size(small)) ///
    yline(0, lcolor("$GREY")) ///
    title(`"{fontface "Lora":Since 2023, a bad mark costs less on submission}"', size(large) color("$INK") pos(11) justification(left) span) ///
    subtitle("Change in the submission mark when a movement gets a 0 or 1", size(medsmall) color("$GREY") pos(11) justification(left) span) ///
    note("Compared with the same horse and rider's tests where nothing scored below a 5, allowing for the judge and the rest of the test." ///
         "Wide bar = all those years together. Thin line = the range I'm fairly sure of (95%)." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7) span) ///
    caption(`"{fontface "Lora":It's not just new judges: the ones who scored in both periods went from `s_to2022_same' to `s_from2023_same'.}"', size(medium) color("$RUST") pos(7) span) ///
    xlabel(1 "2013-16" 2 "2017-19" 3 "2020-22" 4 "2023-24" 5 "2025-26", noticks labcolor("$INK")) xscale(range(0.5 5.5) lcolor("$GRID")) ///
    ylabel(-0.6 "-0.6" -0.4 "-0.4" -0.2 "-0.2" 0 "no change", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) yscale(range(-0.7 0.03) lcolor(none)) ///
    xtitle("") ytitle("Change in the submission mark, in points", color("$GREY")) ///
    legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part5_5_over_time.png", replace width(2000)

graph drop _all
log close

* ---- Copy outputs to the synced output folder ------------------------------------
* Runs AFTER the log is closed. Set syncout to a folder to copy the outputs there;
* leave it "" to skip the copy. Missing folders are created.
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
