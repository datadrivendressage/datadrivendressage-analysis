/******************************************************************************
  DATA DRIVEN DRESSAGE: THE COLLECTIVE MARKS SERIES
  ONE REPLICATION FILE FOR THE WHOLE SERIES
    Part 0  Build the judge sheets (once, from the raw files)
    Part 1  Which collective mark wins the class?          sections A-F
    Part 2  Which breeds get the good gaits marks?          sections P0, 2A-2F
    Part 3  Do the other collective marks care about breed? sections 3A-3F
    Part 4  Can a 6 mover become a 7?                       sections 4A-4G
    Part 5  Same horse, less experienced rider              sections 5A-5E
    Part 6  Which gait gets the best score?                 sections 6A-6G
    Part 7  Which gait improves the most?                   sections 7A-7H
    Part 8  The FEI dropped the gaits mark                  sections 8A-8G
    Part 9  The FEI's last collective mark                  sections 9A-9F
    Part 10 Do two judges agree on the collective marks?    sections 10A-10D
    Part 11 What does it all mean for the 63%?               sections 11A-11D
    Part 12 Should the MER use one of the collectives?      sections 12A-12E
    Part 13 What happens if we remove the collectives?      sections 13A-13F
    Part 14 The round-up                                    sections 14A-14C

  PART 1 SECTIONS

          A  The four collective marks: how often each mark is given (chart 1)
          B  How often the top mark in each box wins the class        (chart 2)
          C  Best mover vs the top horse on another box (head to head) (chart 3, main)
          D  Best mover vs best test (the movements alone)            (text)
          E  Take one box off the sheet: does the winner change?      (text)
          F  How closely each box goes with the movements             (text)
          G  Can a 6 mover score 70%? Final score at each mark          (chart 1b)
          H  Which collective mark matters most for the final score     (chart 4)

  HOW TO RUN
      Set global root (and outroot, if different) below and run the file.
      It runs on its own from the raw score-sheet files.

  FOLDERS
      In raw:
        score sheets/
          result_source_a_movement_scores_all_levels_2013.csv ... _2026.csv
          show_source_b_scoresheets_2019.csv ... _2026.csv
        fei/dressage_judging_data/   (Parts 8-9 only) the unzipped international results folder (1_main_analysis, 2_source_detail, ...)
      In outroot (NOT the synced root):
        output/collectives_series/   this do-file's own folder (made by the file):
          data/       sheets_part1.dta (one row per judge sheet)
          figures/    part1_1_four_marks.png, part1_2_top_mark_wins.png,
                      part1_3_best_mover_vs_the_rest.png
          logs/       collectives_series.log
          (each part adds its own data and figures, named part2_..., part3_... and so on)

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
    2013-2014   the collective boxes come without names (labelled "Errors" with
                a positive coefficient; the real errors line has coefficient -1).
                On these tests they always come in the order 1,2,2,1,1,1:
                gaits, impulsion, submission, two rider lines, harmony.
  Each section lists the numbers it should reproduce ("Expect:").
******************************************************************************/

clear all
set more off
version 16
set varabbrev off                          // names must be typed in full (an abbreviation once dropped the wrong variable)

* >>> CHANGE THIS LINE to your own folder <<<
global root  "."
global raw   "$root/raw"
global ss    "$raw/score sheets"
global intl  "$raw/fei/dressage_judging_data"    // international results (Parts 8-9): raw/fei/dressage_judging_data
* Lowest level kept: 0 = Intro, 1 = Training (highest is always Fourth).
global lvlo  1
* Outputs go OUTSIDE the root, in this do-file's own folder.
global outroot "D:/datadrivendressage"         // <-- where outputs and logs go
global post  "collectives_series"             // <-- name of this series' folder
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
log using "$logs/collectives_series.log", replace text
* stop now, not halfway through, if a raw folder is missing
capture confirm file "$ss/result_source_a_movement_scores_all_levels_2013.csv"
if _rc {
    display as error "Score sheets not found. Set global root to the folder that holds raw/score sheets."
    exit 601
}
capture confirm file "$intl/1_main_analysis/rides.dta"
if _rc {
    display as error "International data not found. Unzip it so that global intl points to the dressage_judging_data folder."
    exit 601
}

/******************************************************************************
  PART 0  BUILD THE JUDGE SHEETS
******************************************************************************/
* ---- 0.1 result_source_a: one file per year, judges in columns 1-7 ----------
tempfile yr acc rat
local first 1
forvalues y = 2013/2026 {
    display as text "reading result_source_a `y'"
    quietly import delimited using "$ss/result_source_a_movement_scores_all_levels_`y'.csv", ///
        clear varnames(1) encoding("utf-8") stringcols(_all) bindquote(strict) maxquotedrows(unlimited)
    gen long row = _n                         // file order (used to name the 2013-14 boxes)
    keep if inlist(level, "Intro", "Trn", "1st", "2nd", "3rd", "4th")
    keep row year level show_id class_id class_name ride_control_id rider horse horse_id movement coefficient show_start movement_label ride_total_pct ///
         judge?_name judge?_position judge?_score judge?_rating
    local js ""
    forvalues j = 1/7 {                                // which judge columns this year's file has (checked while the whole file is in memory)
        capture confirm variable judge`j'_score
        if _rc == 0 local js `js' `j'
    }
    quietly save `yr', replace
    foreach j of local js {
        use row year level show_id class_id class_name ride_control_id rider horse horse_id movement coefficient show_start movement_label ride_total_pct ///
            judge`j'_name judge`j'_position judge`j'_score judge`j'_rating using `yr', clear
        rename (judge`j'_name judge`j'_position judge`j'_score judge`j'_rating) (judge pos mark_s rating)
        drop if mark_s == "" | ustrtrim(pos) == ""          // no judge seat: can't tell whose sheet it is
        preserve                                            // judge ratings, one row per judge, year and rating
        keep judge year rating
        bysort judge year rating: keep if _n == 1
        if `first' == 0 append using `rat'
        quietly save `rat', replace
        restore
        drop rating
        if `first' == 0 append using `acc'
        quietly save `acc', replace
        local first 0
    }
}
* ---- judge ratings (section 10D): the highest rating printed for each judge that year
use `rat', clear
replace rating = ustrtrim(subinstr(subinstr(rating, char(34), "", .), char(39), "", .))   // some come in quotes
gen byte o = cond(ustrregexm(rating, "[345]\*|FEI"), 4, cond(substr(rating, 1, 1) == "S", 3, ///
             cond(substr(rating, 1, 1) == "R", 2, cond(substr(rating, 1, 1) == "r", 1, 0))))
drop if o == 0
bysort judge year (o): keep if _n == _N
gen jrate = cond(o == 4, "FEI", cond(o == 3, "S", cond(o == 2, "R", "r")))
keep judge year jrate
destring year, replace
quietly save "$data/judge_year_ratings.dta", replace

use `acc', clear
gen src = "srA"
gen double date = date(substr(show_start, 1, 10), "YMD")    // show start date
format date %td
gen double opct = real(subinstr(ride_total_pct, "%", "", .))   // official final % of the ride (after error deductions; all judges averaged)
* ride ids repeat across years and organizers, so a sheet is year + show + class + ride + judge seat
gen sheet = "h" + year + "_" + show_id + "_" + class_id + "_" + ride_control_id + "_" + pos
gen cls   = "h" + year + "_" + show_id + "_" + class_id
gen lvl   = 0*(level == "Intro") + 1*(level == "Trn") + 2*(level == "1st") + 3*(level == "2nd") + 4*(level == "3rd") + 5*(level == "4th")
gen double coef = real(coefficient)
gen double mark = real(mark_s)              // a non-number (e.g. a blank code) becomes missing and drops the sheet below

* ---- movement-by-movement marks, numbered lines only (sections 4G and 6A-6C) ----
preserve
gen double k = real(movement_label)
keep if !missing(k)
keep sheet k row movement coef mark
bysort sheet k (row): keep if _n == 1
quietly compress
quietly save "$data/moves_srA.dta", replace
restore

* ---- 0.2 name the unnamed 2013-14 collective boxes by position ----------------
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
count if tags & patall == "122111"
display as text "sheets with unnamed boxes named by position.  Expect: 6,547"
keep if patall == "122111"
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
drop newname ce row
gen ss_division = ""
keep src sheet cls lvl judge rider horse movement coef mark year date opct show_id class_id horse_id class_name ss_division
tempfile srA
quietly save `srA'

* ---- 0.3 Show_source_b: one row per mark ---------------------------------------
tempfile ssd
local first 1
forvalues y = 2019/2026 {
    display as text "reading Show_source_b `y'"
    quietly import delimited using "$ss/show_source_b_scoresheets_`y'.csv", clear varnames(1) ///
        encoding("utf-8") stringcols(_all) bindquote(strict) maxquotedrows(unlimited)
    keep if show_type == "Recognized"
    keep show_id class_date class_no class_name division sheet_id judge_name horse rider item_text coef mark total
    if `first' == 0 append using `ssd'
    quietly save `ssd', replace
    local first 0
}
use `ssd', clear
gen cn = ustrlower(ustrtrim(ustrregexra(class_name, "\s+", " ")))
gen lw = ustrregexs(1) if ustrregexm(cn, "\b(intro|introductory|training|first|second|third|fourth)\b")
gen lvl = cond(inlist(lw, "intro", "introductory"), 0, cond(lw == "training", 1, cond(lw == "first", 2, ///
          cond(lw == "second", 3, cond(lw == "third", 4, cond(lw == "fourth", 5, .))))))
drop if missing(lvl)
drop if ustrregexm(cn, "freestyle|musical|kur|pas de|quadrille|equitation|seat|western|eventing|in.hand|materiale|para|young horse|dsh|sport horse")
gen src   = "ss"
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
rename division ss_division
replace show_id = ""                          // srA-only join keys stay blank here
gen class_id = ""
gen horse_id = ""
keep src sheet cls lvl judge rider horse movement coef mark year date opct show_id class_id horse_id class_name ss_division
append using `srA'

* ---- 0.4 one row per judge sheet --------------------------------------------
gen mv = ustrlower(ustrtrim(ustrregexra(movement, "\s+", " ")))
drop if ustrregexm(mv, "^errors?\b")          // the "Errors" line is not a mark
replace mark = . if !inrange(mark, 0, 10)
gen byte isg = ustrregexm(mv, "^(gaits|paces)")   // 2011-14 tests call it "Paces"
gen byte isimp  = ustrregexm(mv, "^impulsion")
gen byte issubm = ustrregexm(mv, "^submission")
gen byte isrid  = ustrregexm(mv, "^riders?\b") | ustrregexm(mv, "^rider.s\b")
gen byte isharm = ustrregexm(mv, "^harmony")
gen double pts = mark * coef
gen double mx  = 10 * coef
gen byte iscol = isg | isimp | issubm | isrid | isharm
gen double mpts = cond(iscol, 0, pts)          // movements only: no collective boxes
gen double mmx  = cond(iscol, 0, mx)
gen byte miss = missing(mark)
gen double g    = mark if isg
gen double v_imp  = mark if isimp
gen double v_subm = mark if issubm
gen double v_rid  = mark if isrid
gen byte n_imp = isimp & !missing(mark)
gen byte n_subm = issubm & !missing(mark)
gen byte n_rid = isrid & !missing(mark)
preserve
bysort sheet: keep if _n == 1
keep sheet src cls lvl judge rider horse year date opct show_id class_id horse_id class_name ss_division
tempfile info
quietly save `info'
restore
collapse (sum) pts mx mpts mmx ng=isg nmiss=miss s_imp=v_imp s_subm=v_subm s_rid=v_rid n_imp n_subm n_rid ///
         (max) gaits=g, by(sheet)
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
* keep only classes where the judge saw more than one horse
gen hk = ustrlower(ustrtrim(ustrregexra(horse, "\s+", " ")))
gen rk = ustrlower(ustrtrim(ustrregexra(rider, "\s+", " ")))
destring year, replace
egen tagh = tag(cls judge hk) if hk != ""
replace tagh = 0 if missing(tagh)
bysort cls judge: egen nh = total(tagh)
keep if nh >= 2
drop tagh nh
* this post: Training to Fourth Level, gaits mark 4 or more (a handful of typos or eliminations below)
quietly save "$data/sheets_alllevels.dta", replace       // every level, for Part 4 chart 4
keep if inrange(lvl, $lvlo, 5) & gaits >= 4
egen cj = group(cls judge), missing
bysort cj: gen ncj = _N
keep if ncj >= 2
* one ride = the sheet id without the judge seat (result_source_a); Show_source_b sheets are one ride each
gen ride = ustrregexra(sheet, "_[^_]*$", "") if src == "srA"
replace ride = sheet if src == "ss"
count
display as text "Expect: 212,493 judge sheets (Training-Fourth, gaits 4+, classes with 2+ horses)"
quietly save "$data/sheets_part1.dta", replace

/******************************************************************************
  A  THE FOUR COLLECTIVE MARKS (chart 1)
******************************************************************************/
use "$data/sheets_part1.dta", clear
keep if !missing(imp, subm, ridermk) & mmx > 0
count
display as text "Expect: 209,652 sheets with all four boxes"
foreach b in gaits imp subm ridermk {
    summarize `b', meanonly
    display as text "`b' average " %5.3f r(mean)
}
display as text "Expect: gaits 6.871, imp 6.433, subm 6.166, ridermk 6.569"
* round to the nearest half point (halves round to the even half-point, as in the Python run), 5.5 or less / 8 or more
foreach b in gaits imp subm ridermk {
    gen double x2 = `b' * 2
    gen double r2 = round(x2)
    replace r2 = cond(mod(floor(x2), 2) == 0, floor(x2), floor(x2) + 1) if abs(x2 - floor(x2) - 0.5) < 1e-9
    gen double r_`b' = min(max(r2 / 2, 5.5), 8)
    drop x2 r2
    tab r_`b'
}
display as text "Expect gaits: 5.5- 1.0, 6 8.9, 6.5 24.4, 7 51.0, 7.5 10.2, 8+ 4.6"
display as text "Expect imp:   5.5- 7.8, 6 29.3, 6.5 34.9, 7 22.5, 7.5 4.0, 8+ 1.4"
display as text "Expect subm:  5.5- 20.6, 6 32.3, 6.5 30.1, 7 13.9, 7.5 2.3, 8+ 0.9"
display as text "Expect rider: 5.5- 4.1, 6 30.1, 6.5 18.3, 7 41.4, 7.5 3.3, 8+ 2.9"
* classes where every horse gets the same mark
egen tagc = tag(cj)
foreach b in gaits imp subm ridermk {
    bysort cj: egen lo_`b' = min(`b')
    bysort cj: egen hi_`b' = max(`b')
    gen byte same_`b' = lo_`b' == hi_`b'
    summarize same_`b' if tagc, meanonly
    display as text "`b': share of classes where every horse gets the same mark " %5.3f r(mean)
}
display as text "Expect: gaits 0.163, imp 0.102, subm 0.081, ridermk 0.054"
* chart 1 (Dec 22 review): every mark from 5 to 8.5, tails grouped (below 5, 9 or more).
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
display as text "Expect gaits: <5 0.057, 5 0.284, 5.5 0.620, 6 8.853, 6.5 24.385, 7 51.008, 7.5 10.167, 8 4.425, 8.5 0.137, 9+ 0.063"
display as text "Expect imp:   <5 0.319, 5 2.201, 5.5 5.329, 6 29.348, 6.5 34.894, 7 22.472, 7.5 4.022, 8 1.357, 8.5 0.037, 9+ 0.020"
display as text "Expect subm:  <5 2.674, 5 6.877, 5.5 11.005, 6 32.251, 6.5 30.107, 7 13.885, 7.5 2.321, 8 0.831, 8.5 0.026, 9+ 0.023"
display as text "Expect rider: <5 0.325, 5 1.172, 5.5 7.228, 6 25.425, 6.5 40.841, 7 18.839, 7.5 5.047, 8 1.038, 8.5 0.077, 9+ 0.007"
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
  B  HOW OFTEN THE TOP MARK IN EACH BOX WINS (chart 2)
******************************************************************************/
* same sample as A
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
display as text "Expect: gaits 0.711 / 0.272 / 15,839; imp 0.823 / 0.280 / 17,942; subm 0.835 / 0.281 / 19,222; ridermk 0.820 / 0.270 / 23,086"
* the best mover's edge by class size
gen nb = cond(n <= 3, 1, cond(n <= 5, 2, cond(n <= 8, 3, 4)))
forvalues s = 1/4 {
    summarize jwin if sole_gaits & nb == `s', meanonly
    local w = r(mean)
    summarize luck if sole_gaits & nb == `s', meanonly
    display as text "class size group `s': top gaits wins " %5.3f `w' "  luck " %5.3f r(mean)
}
display as text "Expect: 2-3 horses 0.785/0.435, 4-5 0.715/0.229, 6-8 0.672/0.148, 9+ 0.589/0.080"
* chart 2
preserve
use `res', clear
gen y = 5 - _n
gen lw = string(100 * win, "%3.0f") + "%"
gen ll = string(100 * luck, "%3.0f") + "%"
gen wg = win if box == "gaits"
gen wo = win if box != "gaits"
twoway (rspike luck win y, horizontal lcolor("$GRID") lwidth(thick)) ///
       (scatter y luck, msymbol(circle) msize(large) mcolor("$CTX") mlabel(ll) mlabpos(9) mlabcolor("$GREY")) ///
       (scatter y wg, msymbol(circle) msize(vlarge) mcolor("$GREEN")) ///
       (scatter y wo, msymbol(circle) msize(vlarge) mcolor("$RUST")) ///
       (scatter y win, msymbol(none) mlabel(lw) mlabpos(3) mlabcolor("$INK") mlabsize(medium)), ///
    ylabel(4 "Top gaits mark" 3 "Top impulsion mark" 2 "Top submission mark" 1 "Top rider mark", angle(0) labcolor("$INK") noticks nogrid) ///
    xlabel(0 "0%" .2 "20%" .4 "40%" .6 "60%" .8 "80%" 1 "100%", labcolor("$GREY") noticks glcolor("$GRID")) ///
    yscale(range(0.5 4.5) lcolor(none)) xscale(range(0 1.05) lcolor("$GRID")) ///
    xtitle("Share of classes won", color("$GREY") size(small)) ytitle("") ///
    title(`"{fontface "Lora":The top gaits mark wins 7 classes in 10. The top mark in any other box wins more than 8.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("How often the horse with the single highest mark in each box also gets the highest final score from that judge", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Grey dots: luck alone (1 divided by the number of horses). Ties for the top mark left out." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    legend(off) graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part1_2_top_mark_wins.png", replace width(1920)
restore

/******************************************************************************
  C  BEST MOVER VS THE REST: HEAD TO HEAD (chart 3, main)
******************************************************************************/
* classes where one horse has the top gaits mark and a DIFFERENT horse has the top mark in another box
preserve
keep if sole_gaits
keep cj sheet jpct
rename (sheet jpct) (g_sheet g_jpct)
tempfile tg
quietly save `tg'
restore
tempfile h2h
quietly postfile Q str12 box long classes double(mover other) using `h2h', replace
foreach b in subm ridermk imp {
    preserve
    keep if sole_`b'
    keep cj sheet jpct
    rename (sheet jpct) (o_sheet o_jpct)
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
    restore
}
postclose Q
display as text "Expect: subm 3,459 classes 0.327 / 0.659; ridermk 3,458 0.313 / 0.671; imp 1,431 0.266 / 0.720"
* chart 3
preserve
use `h2h', clear
gen y = 4 - _n
gen right = 1 - mover
gen lo = string(100 * other, "%3.0f") + "%"
gen lm = "Best mover " + string(100 * mover, "%3.0f") + "%"
gen name = cond(box == "subm", "Submission horse ", cond(box == "ridermk", "Rider horse ", "Impulsion horse ")) + lo
gen x0 = 0.02
gen x1 = 0.98
gen one = 1
twoway (rbar right one y, horizontal barwidth(0.56) color("$GREEN") lcolor("$BG")) ///
       (bar other y, horizontal barwidth(0.56) color("$RUST") lcolor("$BG")) ///
       (scatter y x0, msymbol(none) mlabel(name) mlabpos(3) mlabcolor("$BG") mlabsize(medium)) ///
       (scatter y x1, msymbol(none) mlabel(lm) mlabpos(9) mlabcolor("$BG") mlabsize(medium)), ///
    ylabel(3 "Top submission vs top gaits" 2 "Top rider vs top gaits" 1 "Top impulsion vs top gaits", angle(0) labcolor("$INK") noticks nogrid) ///
    xlabel(0 "0%" .5 "50%" 1 "100%", labcolor("$GREY") noticks nogrid) xline(.5, lcolor("$BG") lpattern(dash)) ///
    yscale(range(0.5 3.5) lcolor(none)) xscale(range(0 1) lcolor("$GRID")) ///
    xtitle("Share of classes where that horse places higher", color("$GREY") size(small)) ytitle("") ///
    title(`"{fontface "Lora":Best mover vs best submission: submission wins 2 to 1.}"', size(vlarge) color("$INK") pos(11) justification(left)) ///
    subtitle("Classes where one horse has the top gaits mark and a different horse has the top mark in another box: which places higher", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    note("Only classes where each top mark belongs to a single horse. The rest of the time the two tie on the final score." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    legend(off) graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part1_3_best_mover_vs_the_rest.png", replace width(1920)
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
display as text "Expect: 15,679 classes; same 0.687; differ 4,913: best test 0.903, best mover 0.075"
gen double gl = g_gaits - m_gaits
gen double ml = m_mov - g_mov
gen mlb = cond(ml <= 1, 1, cond(ml <= 2, 2, cond(ml <= 3, 3, 4)))   // under 1 / 1-2 / 2-3 / 3+ points
gen glb = cond(gl <= 0.5, 1, cond(gl <= 1, 2, 3))
table mlb glb, contents(mean gw n gw) format(%5.3f)
display as text "Expect (best mover still higher): movements gap under 1: 0.269 (gaits lead 0.5), 0.398 (lead 1); 1-2: 0.030, 0.076; 2-3: 0.002, 0.007; 3+: 0, 0"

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
display as text "Expect: 20,968 classes"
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
display as text "Expect: gaits 0.32%, impulsion 1.53%, submission 1.61%, rider marks 0.90%"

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
display as text "Expect: gaits 0.597, imp 0.750, subm 0.797, ridermk 0.806"

/******************************************************************************
  G  CAN A 6 MOVER SCORE 70%? FINAL SCORE AT EACH MARK (chart 1b)
******************************************************************************/
use "$data/sheets_part1.dta", clear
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
foreach b in gaits imp subm ridermk {
    display as text _n "`b': median final % and share 70%+ at each mark"
    tabstat jpct ge70, by(r_`b') statistics(n p50 mean) format(%7.3f) nototal
}
display as text "Expect gaits (median, share 70+): 5.5- 56.071 .002, 6 58.590 .001, 6.5 61.552 .004, 7 64.559 .051, 7.5 68.250 .316, 8+ 71.176 .632"
display as text "Expect imp:   5.5- 56.286 .000, 6 60.741 .000, 6.5 64.286 .009, 7 67.738 .198, 7.5 71.346 .695, 8+ 74.028 .880"
display as text "Expect subm:  5.5- 58.000 .001, 6 62.375 .002, 6.5 65.694 .033, 7 69.028 .361, 7.5 72.368 .830, 8+ 74.483 .924"
display as text "Expect rider: 5.5- 54.655 .000, 6 60.152 .000, 6.5 63.000 .003, 7 66.351 .104, 7.5 70.556 .594, 8+ 73.000 .867"
count if gaits == 6
local n6 = r(N)
count if gaits == 6 & ge70
display as text "gaits 6.0: " r(N) " of " `n6' " sheets at 70%+.  Expect: 23 of 18,560"
summarize jpct if gaits == 6, detail
display as text "gaits 6.0: 90th percentile " %6.3f r(p90) ".  Expect: 63.333"
foreach v in imp subm ridermk movpct {
    summarize `v' if gaits == 6 & ge70, meanonly
    display as text "  those 23, average `v' " %6.2f r(mean)
}
display as text "Expect: imp 7.07, subm 7.37, ridermk 7.40, movpct 71.5"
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
twoway (rspike p10 p90 x, lwidth(vthick) lcolor("$RUST%40")) ///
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
* show: result_source_a "h" + show id (any year); Show_source_b the first part of the class key
gen show = "h" + show_id if src == "srA"
replace show = ustrregexs(1) if src == "ss" & ustrregexm(cls, "^(s[^_]*)_")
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
tabstat ge70, by(band) statistics(n mean) format(%6.3f)
tab band if tagh70 == 1
display as text "Expect share 70%+ by usual gaits: under 6.25 .005 (3,705 sheets; 16 horses with a 70), 6.25-6.5 .011, 6.6-6.9 .036, 7.0 .082, 7.1-7.4 .201, 7.4+ .391"

/******************************************************************************
  H  WHICH COLLECTIVE MARK MATTERS MOST FOR THE FINAL SCORE? (chart 4)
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
display as text "Expect: p_mov 0.7897, p_gaits 0.0200, p_imp 0.0575, p_subm 0.0762, p_rider 0.0566"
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
display as text "R2 of the four marks " %6.4f R2_15 ".  Expect: 0.8751"
foreach b of local B {
    display as text "`b': dominance share of R2 " %6.4f dom_`b' / R2_15
}
display as text "Expect: gaits 0.1375, imp 0.2441, subm 0.3195, ridermk 0.2989"
regress d_jpct d_gaits d_imp d_subm d_ridermk, noconstant
display as text "Expect per +1 mark (others fixed): gaits 1.376, imp 2.077, subm 2.772, ridermk 2.878"
* chart 4: two bar panels (left: own points; right: share of predictive power)
local o_gaits = dom_gaits / R2_15
local o_imp = dom_imp / R2_15
local o_subm = dom_subm / R2_15
local o_ridermk = dom_ridermk / R2_15
local r2pct = string(100 * R2_15, "%3.0f")
local movpct = string(100 * `sh_p_mov', "%3.0f")
clear
set obs 8
gen panel = cond(_n <= 4, 1, 2)
gen box = mod(_n - 1, 4) + 1
gen double v = .
replace v = 100 * `sh_p_gaits' if panel == 1 & box == 1
replace v = 100 * `sh_p_imp'   if panel == 1 & box == 2
replace v = 100 * `sh_p_subm'  if panel == 1 & box == 4
replace v = 100 * `sh_p_rider' if panel == 1 & box == 3
replace v = 100 * `o_gaits'    if panel == 2 & box == 1
replace v = 100 * `o_imp'      if panel == 2 & box == 2
replace v = 100 * `o_subm'     if panel == 2 & box == 4
replace v = 100 * `o_ridermk'  if panel == 2 & box == 3
* box order bottom to top: gaits, impulsion, rider, submission
label define boxl4 1 "Gaits" 2 "Impulsion" 3 "Rider" 4 "Submission"
label values box boxl4
label define panl 1 "Its own points" 2 "How well it predicts the final score"
label values panel panl
gen lab = cond(v < 10, string(v, "%3.1f"), string(v, "%3.0f")) + "%"
gen vg = v if box == 1
gen vo = v if box != 1
twoway (bar vo box, horizontal color("$RUST") barwidth(0.6)) (bar vg box, horizontal color("$GREEN") barwidth(0.6)) ///
       (scatter box v, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$INK") mlabsize(medsmall)), ///
    by(panel, rows(1) xrescale note("") legend(off) graphregion(color("$BG")) ///
       title(`"{fontface "Lora":Submission goes with the final score most. Gaits, least.}"', size(large) color("$INK") pos(11) justification(left)) ///
       subtitle("Same class, same judge: how much of the gap in final scores each collective mark accounts for", size(medsmall) color("$GREY") pos(11) justification(left)) ///
       caption("Left: each box's own points as a share of the gap in final scores (the movements make up the other `movpct'%)." ///
               "Right: the four marks together predict `r2pct'% of the gap; bars split that between them (dominance analysis)." ///
               "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7))) ///
    subtitle(, color("$INK") fcolor("$BG") lcolor("$BG") size(medsmall)) ///
    ylabel(1 "Gaits" 2 "Impulsion" 3 "Rider" 4 "Submission", angle(0) noticks nogrid labcolor("$INK")) ///
    xlabel(none) xscale(range(0) lcolor(none)) yscale(lcolor(none)) xtitle("Share of the gap in final scores", color("$GREY") size(small)) ytitle("") ///
    legend(off) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part1_4_which_mark_matters_most.png", replace width(1920)


/******************************************************************************
  PARTS 2 AND 3 START HERE
******************************************************************************/
/******************************************************************************
  PARTS 2 AND 3  BREEDS
    Part 2  Which breeds get the good gaits marks?
    Part 3  Do the other collective marks care about breed?

          P0  Breed and rider status for each sheet
          2A  What a gaits mark looks like                       (text; old chart x_)
          2B  Which breeds get the high and low marks             (charts 1, 1b, 2)
          2C  Same class, same judge: gaits vs the movements      (text)
          2D  Same rider on both kinds of horse; by rider status  (text)
          2E  How much of the spread between horses is breed      (text)
          2F  Warmblood types and finer breeds                    (chart 3)
          3A  The four boxes; average marks by finer breed        (cover table)
          3B  Which boxes show the breed gap, same test           (feeds chart 1; older charts x_*)
          3C  Same test, by breed group                           (text)
          3D  Points of final score                               (feeds chart 1)
          3E  Same rider; the gap three ways + points             (chart 1, main)
          3F  Same test, by finer breed                           (charts 2a, 2b = files 3a, 3b)

  Uses $data/sheets_part1.dta from Part 0 (the same sheets and levels as Part 1)
  and these raw files for breed and rider status:
      $raw/xwalks/xwalk_breed.csv
      $raw/shows/result_source_a_recognized_20XX_final.csv (all years)
      $raw/shows/result_source_a_list_recognized_2026_with_breed.csv
      $raw/shows/sC_json_horses_2026_batch_XX.csv (all batches)
      $raw/breeds/list_horse_breeds_archive_fixed.csv
      $raw/breeds/list_horse_breeds_2026.csv

  DEFINITIONS
    Breed group  from the horse's registered breed, mapped to warmblood /
                 pony-Iberian / other light breeds / crosses with the breed
                 crosswalk, then split into Friesian, Iberian, Pony/cob,
                 Thoroughbred, Arabian, Morgan, Quarter Horse-Paint-Appaloosa.
    Finer breed  warmblood types (Hanoverian, Oldenburg, ...) and single breeds.
    Where it comes from: the breed listed for that horse in that class in the
                 result_source_a results; otherwise any breed listing with the
                 same horse name, if all listings for that name agree.
    Status       the division in the class name (AA, Open, JR/YR); otherwise
                 the rider's division that year in this sample (JR first, then
                 AA, then Open); otherwise, for result_source_a sheets, the
                 rider's division that year in all result_source_a results.
    Same class, same judge   regression with class x judge fixed effects,
                 standard errors clustered by horse.
    Same test    the same, also holding the movements % fixed (cubic).
  Expect lines come from python/p23_expect.py (same steps as this block).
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
    syntax varname [if], keepvar(varname) post(string) box(string) [controls(varlist)]
    marksample touse, novarlist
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
    count if `touse' & fine == "Warmblood"
    local nwb = r(N)
    local wexp ""
    levelsof _sid if `touse' & fine == "Warmblood", local(wids)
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
        levelsof fine if _sid == `i', local(fg) clean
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
* ---- result_source_a results (breed by class, rider divisions)
local hf : dir "$raw/shows" files "result_source_a_recognized_20*_final.csv"
local hf : list sort hf
local hf `"`hf' "result_source_a_list_recognized_2026_with_breed.csv""'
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
* rider's division by year in all result_source_a results
use `hres', clear
gen rk = ustrlower(ustrtrim(ustrregexra(rider, "\s+", " ")))
divof class_name dv
keep if dv != "" & !missing(year)
rideryear dv hdiv
bysort rk year: keep if _n == 1
keep rk year hdiv
quietly save `hr'
* ---- breed by horse name: every listing (results, other results site's horse lists, breed lists)
use `hres', clear
gen hk = ustrlower(ustrtrim(ustrregexra(horse, "\s+", " ")))
keep hk fine sub
keep if fine != "" & sub != "" & hk != ""
quietly save `nm'
local ff : dir "$raw/shows" files "sC_json_horses_2026_batch_*.csv"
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
foreach f in list_horse_breeds_archive_fixed list_horse_breeds_2026 {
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
quietly save "$data/breed_names.dta", replace          // breed by horse name, also for section 8G

* ---- attach to the sheets
use "$data/sheets_part1.dta", clear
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
replace division = "" if src == "ss"
replace division = "AA"   if src == "ss" & ustrtrim(ss_division) == "Amateur"
replace division = "Open" if src == "ss" & ustrtrim(ss_division) == "Open"
replace division = "JR"   if src == "ss" & inlist(ustrtrim(ss_division), "JR/YR", "Junior")
rideryear division sdiv
merge m:1 rk year using `hr', keep(master match) nogenerate
gen status = division
replace status = sdiv if status == ""
replace status = hdiv if status == "" & src == "srA"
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
display as text "Expect: 212495 sheets in this sample"
count if known
display as text "Expect: 203055 with a known breed group"
count if allbox
display as text "Expect: 200219 with a known breed group and all four boxes"
tab grp, missing
tab status, missing
quietly save "$data/sheets_breeds.dta", replace

/******************************************************************************
  2A  WHAT A GAITS MARK LOOKS LIKE (chart 2)
******************************************************************************/
use "$data/sheets_breeds.dta", clear
gen byte bin = 0*(gaits <= 5.75) + 1*(gaits > 5.75 & gaits <= 6.25) + 2*(gaits > 6.25 & gaits <= 6.75) + ///
               3*(gaits > 6.75 & gaits <= 7.25) + 4*(gaits > 7.25 & gaits <= 7.75) + 5*(gaits > 7.75)
label define binl 0 "5.5 or less" 1 "6.0" 2 "6.5" 3 "7.0" 4 "7.5" 5 "8.0 or more"
label values bin binl
tab bin
display as text "Expect (%): 5.5- 1.0, 6.0 8.8, 6.5 24.4, 7.0 51.1, 7.5 10.1, 8.0+ 4.6"
summarize gaits
display as text "Expect: mean 6.871, sd 0.487"
tabstat gaits, by(lvl) format(%5.2f)
display as text "Expect level means: Training 6.88, First 6.88, Second 6.83, Third 6.87, Fourth 6.90"
* the horse's usual mark (most common; ties -> the lower mark), horses with 3+ sheets
bysort hk: egen double usual = mode(gaits), minmode
bysort hk: gen nh = _N
gen byte same = gaits == usual if nh >= 3
summarize same, meanonly
display as text "share of sheets with the horse's usual mark " %5.3f r(mean)
display as text "Expect: 0.590"
preserve
collapse (mean) g = gaits (count) n = gaits, by(hk)
keep if n >= 3
foreach p in 10 50 90 {
    qlin g, p(0.`p')
    display as text "horse averages p`p' " %5.2f r(q)
}
display as text "Expect: p10 6.43, p50 6.86, p90 7.29"
restore
* chart 2: warmbloods vs other breeds, share of sheets at each mark
preserve
keep if known
gen byte wb = grp == "Warmblood"
contract wb bin, freq(n)
bysort wb: egen tot = total(n)
gen double share = 100 * n / tot
gen x = bin + cond(wb, -0.2, 0.2)
gen lab = string(share, "%3.0f") + "%"
twoway (bar share x if wb, color("$GREEN") barwidth(0.38)) (bar share x if !wb, color("$RUST") barwidth(0.38)) ///
       (scatter share x, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(vsmall)), ///
    title(`"{fontface "Lora":Most gaits marks are a 6.5 or a 7.0. Breed shows up at the top and the bottom.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of judges' sheets with each gaits mark, warmbloods vs all other breeds", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Source: publicly available score sheets from select recognized US shows, 2013-2026 (horses with a known breed).", size(vsmall) color("$GREY") pos(7)) ///
    xlabel(0 "5.5 or less" 1 "6.0" 2 "6.5" 3 "7.0" 4 "7.5" 5 "8.0 or more", labcolor("$GREY") noticks nogrid) ///
    ylabel(0 "0%" 20 "20%" 40 "40%" 60 "60%", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
    xtitle("Gaits mark", color("$GREY") size(small)) ytitle("Share of sheets", color("$GREY") size(small)) ///
    legend(order(1 "Warmbloods" 2 "Other breeds") rows(1) pos(11) ring(0) region(lcolor(none) fcolor(none)) size(small)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) yscale(lcolor(none)) xscale(lcolor("$GRID")) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part2_x_spread_wb_vs_other.png", replace width(1920)
restore

/******************************************************************************
  2B  WHICH BREEDS GET THE HIGH MARKS (chart 1, main)
******************************************************************************/
keep if known
gen byte hi = gaits >= 7.5
gen byte lo6 = gaits <= 6
tabstat hi lo6, by(grp) format(%5.3f)
display as text "Expect 7.5+ (%): WB 23.2, Friesian 11.0, Pony 5.0, Cross 5.0, Iberian 4.7, TB 3.3, Morgan 1.7, Arabian 1.9, QH/Paint/App 1.0"
display as text "Expect 6.0 or less (%): WB 5.3, TB 15.9, QH/Paint/App 23.8"
* robustness: each horse counts once, early vs late years, amateur vs open riders
preserve
collapse (mean) hi, by(grp hk)
tabstat hi, by(grp) format(%5.3f)
restore
gen era = cond(year <= 2019, "2013-2019", "2020-2026")
table grp era, contents(mean hi) format(%5.3f)
table grp status if inlist(status, "AA", "Open"), contents(mean hi) format(%5.3f)
display as text "Expect WB: horse-weighted 23.2, 2013-19 23.5, 2020-26 23.0, AA 20.2, Open 31.6 (%)"
display as text "Expect QH/Paint/App: horse-weighted 1.3, 2013-19 1.0, 2020-26 1.0, AA 0.5, Open 1.6 (%)"
* chart 1 (Dec 22 review): two panels by breed, share of sheets at 7.5 or more (left) and 6.0 or less (right)
preserve
collapse (mean) hi lo6, by(grp)
replace hi = 100 * hi
replace lo6 = 100 * lo6
gsort -hi
list grp hi lo6, noobs
display as text "Expect (7.5+ / 6.0 or less, %): Warmblood 23.2 / 5.3; Friesian 11.0 / 6.5; Pony/cob 5.0 / 14.1; Cross/other 5.0 / 14.6; Iberian 4.7 / 14.5; Thoroughbred 3.3 / 15.9; Arabian 1.9 / 18.9; Morgan 1.7 / 17.8; QH/Paint/App 1.0 / 23.8"
gen y = _N - _n + 1
gen nm = grp
replace nm = "Warmbloods" if grp == "Warmblood"
replace nm = "Friesians" if grp == "Friesian"
replace nm = "Ponies, cobs" if grp == "Pony/cob"
replace nm = "Crosses" if grp == "Cross/other"
replace nm = "Iberians" if grp == "Iberian"
replace nm = "Thoroughbreds" if grp == "Thoroughbred"
replace nm = "Morgans" if grp == "Morgan"
replace nm = "Arabians" if grp == "Arabian"
replace nm = "QHs, Paints" if grp == "QH/Paint/App"
mklab y nm
gen labh = string(hi, "%3.0f") + "%"
gen labl = string(lo6, "%3.0f") + "%"
gen full = 30
twoway (bar full y, horizontal color("$GRID") barwidth(0.62)) (bar hi y, horizontal color("$GREEN") barwidth(0.62)) ///
       (scatter y hi, msymbol(none) mlabel(labh) mlabpos(3) mlabcolor("$INK") mlabsize(large)), ///
    title("7.5 or more", color("$GREEN") size(large) pos(11)) ylabel(1/9, valuelabel angle(0) labcolor("$INK") noticks nogrid labsize(large)) ///
    xscale(range(0 30) off) yscale(lcolor(none)) xtitle("") ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(c1a, replace) nodraw
twoway (bar full y, horizontal color("$GRID") barwidth(0.62)) (bar lo6 y, horizontal color("$RUST") barwidth(0.62)) ///
       (scatter y lo6, msymbol(none) mlabel(labl) mlabpos(3) mlabcolor("$INK") mlabsize(large)), ///
    title("6.0 or less", color("$RUST") size(large) pos(11)) ylabel(1/9, nolabels noticks nogrid) ///
    xscale(range(0 30) off) yscale(lcolor(none)) xtitle("") ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(c1b, replace) nodraw
graph combine c1a c1b, rows(1) imargin(small) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Warmbloods get most of the high gaits marks. Quarter Horses and Paints get the most low ones.}"', size(medium) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of judges' sheets with a gaits mark of 7.5 or more (left) and 6.0 or less (right), by breed", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Each judge's sheet counts once. Horses grouped by registered breed." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026 (horses with a known breed).", size(vsmall) color("$GREY") pos(7)) ///
    xsize(10) ysize(10)
quietly graph export "$figs/part2_1_top_and_bottom_marks.png", replace width(1600)
restore

* chart 1b (Dec 22 review): one 100% bar per breed (finer breed; warmbloods as one row), breeds with 600+ sheets,
* share of sheets at each gaits mark (nearest half point, 5.5 or less / 8 or more), sorted by average gaits mark
preserve
use "$data/sheets_breeds.dta", clear
keep if sub != "" & sub != "Other"
gen row = cond(grp == "Warmblood", "All warmbloods", sub)
bysort row: gen long nrow = _N
keep if nrow >= 600
count
display as text "Expect: 199,750 sheets in 24 breeds"
gen double r = min(max(round(gaits * 2) / 2, 5.5), 8)
bysort row: egen double avg = mean(gaits)
contract row avg nrow r, freq(n)
bysort row: egen tot = total(n)
gen double share = 100 * n / tot
bysort row (r): gen byte first = _n == 1
gsort -avg row r
list row avg nrow if first, noobs
display as text "Expect top 3: All warmbloods 7.02 (111,611); German Riding Pony 6.90 (2,981); Friesian 6.88 (5,308)"
display as text "Expect bottom 3: Quarter Horse 6.54 (5,117); Haflinger 6.53 (1,006); Mustang 6.53 (619)"
list row r share if inlist(row, "All warmbloods", "Quarter Horse", "Thoroughbred"), sepby(row) noobs
display as text "Expect All warmbloods: 5.5 0.5, 6 4.8, 6.5 16.1, 7 55.3, 7.5 15.6, 8 7.7"
display as text "Expect Quarter Horse: 5.5 2.3, 6 21.2, 6.5 42.8, 7 32.8, 7.5 0.8, 8 0.1"
display as text "Expect Thoroughbred:  5.5 1.4, 6 14.5, 6.5 34.0, 7 46.8, 7.5 2.9, 8 0.5"
egen rank = group(avg row)
* stacked bars: cumulative shares left to right, one series per mark
fillin rank r
replace share = 0 if missing(share)
bysort rank (r): gen double cum = sum(share)
bysort rank (row): replace row = row[_N]
bysort rank (avg): replace avg = avg[1]
gen lab = string(share, "%3.0f") + "%" if share >= 5
gen double mid = cum - share / 2
gen nm = row + "  (" + string(avg, "%4.2f") + ")"
mklab rank nm
twoway (bar cum rank if r == 8, horizontal color("$GREEN") barwidth(0.74) lcolor("$BG")) ///
       (bar cum rank if r == 7.5, horizontal color("126 168 147") barwidth(0.74) lcolor("$BG")) ///
       (bar cum rank if r == 7, horizontal color("214 209 196") barwidth(0.74) lcolor("$BG")) ///
       (bar cum rank if r == 6.5, horizontal color("226 180 156") barwidth(0.74) lcolor("$BG")) ///
       (bar cum rank if r == 6, horizontal color("$RUST") barwidth(0.74) lcolor("$BG")) ///
       (bar cum rank if r == 5.5, horizontal color("138 69 41") barwidth(0.74) lcolor("$BG")) ///
       (scatter rank mid, msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$INK") mlabsize(small)), ///
    title(`"{fontface "Lora":Warmbloods spill up to 7.5 and 8. Most other breeds spill down to 6.5 and 6.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of judges' sheets getting each gaits mark, by breed, sorted by average gaits mark (in brackets)", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Gaits mark rounded to the nearest half point. Warmblood types are shown separately later in the post. Labels shown for shares of 5% or more." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level, breeds with 600+ sheets.", size(vsmall) color("$GREY") pos(7)) ///
    ylabel(1(1)24, valuelabel angle(0) labcolor("$INK") noticks nogrid labsize(medsmall)) xscale(range(0 100) off) yscale(lcolor(none)) ///
    xtitle("") ytitle("") legend(order(6 "5.5 or less" 5 "6" 4 "6.5" 3 "7" 2 "7.5" 1 "8 or more") rows(1) pos(12) region(lcolor(none) fcolor(none)) size(medsmall)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(10) ysize(12)
quietly graph export "$figs/part2_1b_spread_by_breed.png", replace width(2000)
restore

* chart 2 (Dec 22 review): share of sheets that belong to a warmblood, by the gaits mark on that sheet
preserve
gen byte wb = grp == "Warmblood"
summarize wb, meanonly
local base = 100 * r(mean)
gen double r = min(max(round(gaits * 2) / 2, 5.5), 8)
collapse (mean) wb, by(r)
replace wb = 100 * wb
list r wb, noobs
display as text "all sheets " %4.1f `base'
local bl : display %3.0f `base'
local bl = trim("`bl'")
display as text "Expect (% warmblood): 5.5 31.4, 6 30.3, 6.5 37.4, 7 60.7, 7.5 84.8, 8 92.0; all sheets 56.0"
gen x = _n
gen lab = string(wb, "%3.0f") + "%"
gen above = wb > `base'
twoway (bar wb x if above, color("$GREEN") barwidth(0.66)) (bar wb x if !above, color("$RUST") barwidth(0.66)) ///
       (scatter wb x, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(large)), ///
    yline(`base', lcolor("$INK") lpattern(dash) lwidth(medthick)) ///
    text(`=`base' + 4' 0.6 "All sheets: `bl'% warmblood", place(e) color("$INK") size(medium)) ///
    title(`"{fontface "Lora":The higher the gaits mark, the more likely the horse is a warmblood.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of judges' sheets that belong to a warmblood, by the gaits mark on that sheet", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level, horses with a known breed.", size(vsmall) color("$GREY") pos(7)) ///
    xlabel(1 "5.5 or less" 2 "6" 3 "6.5" 4 "7" 5 "7.5" 6 "8 or more", labcolor("$INK") noticks nogrid labsize(medlarge)) ///
    ylabel(0 "0%" 25 "25%" 50 "50%" 75 "75%" 100 "100%", angle(0) glcolor("$GRID") labcolor("$GREY") noticks labsize(medium)) ///
    yscale(range(0 108) lcolor(none)) xscale(lcolor("$GRID")) xtitle("Gaits mark on the sheet", color("$GREY") size(medium)) ///
    ytitle("Share that are warmbloods", color("$GREY") size(medium)) legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part2_2_guess_the_breed.png", replace width(2000)
restore

/******************************************************************************
  2C  SAME CLASS, SAME JUDGE: GAITS VS THE MOVEMENTS (text)
******************************************************************************/
foreach g in Friesian Pony/cob Cross/other Iberian Thoroughbred Morgan Arabian QH/Paint/App {
    local s = substr(ustrlower(subinstr("`g'", "/", "", .)), 1, 2)
    gen byte d_`s' = grp == "`g'"
}
* d_fr d_po d_cr d_ib d_th d_mo d_ar d_qh
foreach y in gaits mov {
    fereg `y' d_fr d_po d_cr d_ib d_th d_mo d_ar d_qh, absorb(cj) cluster(hkid)
    display as text "`y': gap vs warmbloods, same class + judge (marks)"
    foreach s in fr po cr ib th mo ar qh {
        display as text "   `s' " %7.3f _b[_d_d_`s']
    }
}
display as text "Expect gaits: Friesian -0.132, Pony -0.324, Cross -0.317, Iberian -0.302, TB -0.352, Morgan -0.413, Arabian -0.416, QH -0.494"
display as text "Expect movements: Friesian -0.092, Pony -0.130, Cross -0.202, Iberian -0.143, TB -0.269, Morgan -0.240, Arabian -0.310, QH -0.271"
foreach y in gaits mov jpct {
    fereg `y' nwf, absorb(cj) cluster(hkid)
    display as text "all non-warmbloods, `y': " %7.3f _b[_d_nwf] " (se " %6.4f _se[_d_nwf] ")"
}
display as text "Expect: gaits -0.331 (se 0.0049), movements -0.195 (se 0.0054), final % -1.998 (se 0.0538)"
* check (outside review, Dec 24): the same gaps with reghdfe, if it is installed (ssc install ftools, then ssc install reghdfe).
* reghdfe drops singleton classes and counts the absorbed degrees of freedom; the estimates should agree to about the 3rd decimal.
capture which reghdfe
local hasrhd = _rc == 0
if `hasrhd' {
    foreach y in gaits mov jpct {
        quietly reghdfe `y' nwf, absorb(cj) vce(cluster hkid)
        display as text "reghdfe check, all non-warmbloods, `y': " %7.3f _b[nwf] " (se " %6.4f _se[nwf] ")"
    }
}
else display as text "reghdfe is not installed: check skipped"

/******************************************************************************
  2D  SAME RIDER ON BOTH KINDS OF HORSE; BY RIDER STATUS (text)
******************************************************************************/
bysort rkid: egen byte mn = min(nwf)
bysort rkid: egen byte mx_ = max(nwf)
gen byte both = mn != mx_
egen tagr = tag(rkid) if both
count if tagr == 1
display as text "Expect: 2958 riders on both a warmblood and a non-warmblood"
fereg gaits nwf if both, absorb(cj) cluster(hkid)
display as text "same riders, no rider effect: gaits " %7.3f _b[_d_nwf]
fereg gaits nwf if both, absorb(cj rkid) cluster(hkid)
display as text "same rider: gaits " %7.3f _b[_d_nwf]
fereg mov nwf if both, absorb(cj rkid) cluster(hkid)
display as text "same rider: movements " %7.3f _b[_d_nwf]
display as text "Expect: no rider effect -0.310, same rider gaits -0.266, movements -0.121"
foreach s in AA Open JR {
    fereg gaits nwf if status == "`s'", absorb(cj) cluster(hkid)
    display as text "`s': gaits gap " %7.3f _b[_d_nwf]
}
display as text "Expect: AA -0.301, Open -0.347, JR -0.299"
drop mn mx_ both tagr

/******************************************************************************
  2E  HOW MUCH OF THE SPREAD BETWEEN HORSES IS BREED (text)
******************************************************************************/
preserve
sort hk sheet
by hk: gen fg = grp[1]                        // the horse's group on its first sheet
collapse (mean) g = gaits (count) n = gaits (first) fg, by(hk)
keep if n >= 3
count
display as text "Expect: 15945 horses with 3+ sheets"
summarize g
local vt = r(Var)
bysort fg: egen double gm = mean(g)
summarize gm
display as text "share of the spread in horse averages explained by breed group " %5.3f r(Var) / `vt'
display as text "Expect: 0.226"
summarize g if fg == "Warmblood", detail
local wmed = r(p50)
display as text "median warmblood horse average " %5.2f `wmed' "   Expect: 7.00"
gen byte above = g > `wmed'
gen byte atabove = g >= `wmed'
summarize above if fg != "Warmblood", meanonly
display as text "non-warmbloods above it " %5.3f r(mean) "   Expect: 0.083"
summarize atabove if fg != "Warmblood", meanonly
display as text "non-warmbloods at or above it " %5.3f r(mean) "   Expect: 0.158"
tabstat atabove, by(fg) format(%5.3f)
display as text "Expect at or above: Friesian 0.371, Thoroughbred 0.129"
restore

/******************************************************************************
  2F  WARMBLOOD TYPES AND FINER BREEDS (chart 3)
******************************************************************************/
use "$data/sheets_breeds.dta", clear
keep if sub != ""
count
display as text "Expect: 200635 sheets with a finer breed"
egen th = tag(sub hk)
bysort sub: egen nhs = total(th)
gen byte kp = nhs >= 100 & !inlist(sub, "Other", "Other cross", "Other pony/Iberian", "Other warmblood")
egen tk = tag(sub) if kp
count if tk == 1
display as text "Expect: 32 finer breeds with 100+ horses"
tempfile r2f
tempname ph
quietly postfile `ph' str12 box str40 sub byte wb long horses double(gap se) using `r2f'
subgap gaits, keepvar(kp) post(`ph') box(gaits)
postclose `ph'
use `r2f', clear
list sub gap se horses, noobs clean
display as text "Expect: Danish 0.107 (se 0.0157), Hanoverian 0.050, Trakehner -0.146, Thoroughbred -0.365, Quarter Horse -0.506 (se 0.0103)"
quietly save "$data/part2_finer_breeds.dta", replace
* chart 3
replace sub = "American Warmblood" if sub == "American WB"
replace sub = "Canadian Warmblood" if sub == "Canadian WB"
gsort gap
gen y = _n
mklab y sub
gen lo = gap - 1.96 * se
gen hi = gap + 1.96 * se
gen lab = string(gap, "%4.2f")
replace lab = "+" + lab if gap > 0.005
local N = _N
twoway (rcap lo hi y, horizontal lcolor("$CTX") msize(zero)) ///
       (scatter y gap if wb & abs(gap) >= 1.96 * se, mcolor("$GREEN") msize(medium)) ///
       (scatter y gap if !wb & abs(gap) >= 1.96 * se, mcolor("$RUST") msize(medium)) ///
       (scatter y gap if abs(gap) < 1.96 * se, mcolor("$CTX") msize(medium)) ///
       (scatter y gap, msymbol(none) mlabel(lab) mlabpos(3) mlabgap(8) mlabcolor("$INK") mlabsize(vsmall)), ///
    xline(0, lcolor("$INK") lwidth(thin)) ///
    title(`"{fontface "Lora":Danish and Dutch warmbloods lead on gaits. Trakehners and Holsteiners score about like Friesians.}"', size(medlarge) color("$INK") pos(11) justification(left)) ///
    subtitle("Gaits mark compared with the average warmblood, same class, same judge (green = warmblood type)", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Lines show the range the true value likely falls in. Breeds with at least 100 horses." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026.", size(vsmall) color("$GREY") pos(7)) ///
    ylabel(1/`N', valuelabel angle(0) labcolor("$INK") noticks nogrid labsize(vsmall)) yscale(lcolor(none)) ///
    xlabel(-0.6(0.2)0.2, format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-0.65 0.3)) ///
    xtitle("Gaits mark compared with the average warmblood (marks)", color("$GREY") size(small)) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(9) ysize(12)
quietly graph export "$figs/part2_3_warmblood_types.png", replace width(1600)

/******************************************************************************
  3A  THE FOUR BOXES (text)
******************************************************************************/
use "$data/sheets_breeds.dta", clear
keep if allbox
foreach b in gaits imp subm ridermk {
    summarize `b', meanonly
    local m = r(mean)
    count if `b' >= 7.5
    local h = 100 * r(N) / _N
    count if `b' <= 6
    local l = 100 * r(N) / _N
    display as text "`b': average " %5.3f `m' ", 7.5+ " %4.1f `h' "%, 6.0 or less " %4.1f `l' "%"
}
display as text "Expect: gaits 6.874 / 15.0% / 9.8%; impulsion 6.434 / 5.5% / 37.2%"
display as text "Expect: submission 6.166 / 3.2% / 52.8%; rider 6.568 / 6.2% / 17.3%"
* cover: average of each mark by finer breed (breeds with 100+ horses), colour = above or below that mark's average
preserve
keep if sub != ""
count
display as text "Expect: 197305 sheets"
foreach b in gaits imp subm ridermk {
    summarize `b', meanonly
    local all_`b' = r(mean)
    display as text "`b' average, all horses: " %5.3f r(mean)
}
display as text "Expect: gaits 6.874, impulsion 6.434, submission 6.165, rider 6.568"
egen th = tag(sub hk)
bysort sub: egen nhs = total(th)
keep if nhs >= 100 & substr(sub, 1, 5) != "Other"
gen byte wb = grp == "Warmblood"
collapse (mean) gaits imp subm ridermk (max) wb, by(sub)
count
display as text "Expect: 32 finer breeds"
list sub gaits imp subm ridermk if inlist(sub, "Danish", "Thoroughbred", "Quarter Horse", "Haflinger"), noobs clean
display as text "Expect Danish 7.12 6.63 6.31 6.72; Thoroughbred 6.68 6.21 5.98 6.38"
display as text "Expect Quarter Horse 6.54 6.15 6.06 6.39; Haflinger 6.53 6.16 6.04 6.45 (gaits imp subm rider)"
gsort -gaits sub
gen y = _n
replace sub = "American Warmblood" if sub == "American WB"
replace sub = "Canadian Warmblood" if sub == "Canadian WB"
replace sub = sub + " (WB)" if wb
mklab y sub
local N = _N
rename (gaits imp subm ridermk) (v1 v2 v3 v4)
reshape long v, i(y) j(x)
gen dv = v - `all_gaits' if x == 1
replace dv = v - `all_imp' if x == 2
replace dv = v - `all_subm' if x == 3
replace dv = v - `all_ridermk' if x == 4
gen bin = 1 + (dv > -0.18) + (dv > -0.06) + (dv > 0.06) + (dv > 0.18)
gen xl = x - 0.45
gen xh = x + 0.45
gen lab = string(v, "%4.2f")
local nt = "Each mark has its own average (all horses): gaits " + string(`all_gaits', "%4.2f") + ", impulsion " + string(`all_imp', "%4.2f") + ", submission " + string(`all_subm', "%4.2f") + ", rider " + string(`all_ridermk', "%4.2f") + "."
twoway (rbar xl xh y if bin == 1, horizontal barwidth(0.85) color("176 71 42") lwidth(none)) ///
       (rbar xl xh y if bin == 2, horizontal barwidth(0.85) color("217 149 122") lwidth(none)) ///
       (rbar xl xh y if bin == 3, horizontal barwidth(0.85) color("241 230 214") lwidth(none)) ///
       (rbar xl xh y if bin == 4, horizontal barwidth(0.85) color("143 195 164") lwidth(none)) ///
       (rbar xl xh y if bin == 5, horizontal barwidth(0.85) color("31 122 82") lwidth(none)) ///
       (scatter y x if abs(dv) <= 0.2, msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$INK") mlabsize(vsmall)) ///
       (scatter y x if abs(dv) > 0.2, msymbol(none) mlabel(lab) mlabpos(0) mlabcolor(white) mlabsize(vsmall)), ///
    title(`"{fontface "Lora":The top warmblood breeds lead on all four collective marks.}"' `"{fontface "Lora":Arabians, Thoroughbreds and stock breeds score lowest.}"', size(medium) color("$INK") pos(11) justification(left)) ///
    subtitle("Average collective mark by breed, Training to Fourth Level. Green = above that mark's average, rust = below.", size(vsmall) color("$GREY") pos(11) justification(left)) ///
    note("`nt'" ///
         "Darkest colours: 0.18 or more above or below. The two rider marks are averaged. Breeds with 100+ horses, sorted by gaits. (WB) = warmblood breed." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026.", size(vsmall) color("$GREY")) ///
    ylabel(1/`N', valuelabel angle(0) labcolor("$INK") noticks nogrid labsize(vsmall)) yscale(reverse lcolor(none)) ///
    xlabel(1 "Gaits" 2 "Impulsion" 3 "Submission" 4 "Rider", labcolor("$INK") noticks nogrid labsize(small)) xscale(alt lcolor(none) range(0.5 4.5)) ///
    xtitle("") ytitle("") legend(off) graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(10) ysize(15)
quietly graph export "$figs/part3_0_marks_by_breed_table.png", replace width(1600)
restore

/******************************************************************************
  3B  WHICH BOXES SHOW THE BREED GAP (chart 2)
******************************************************************************/
tempfile r3
tempname p3
quietly postfile `p3' str10 box double(plain plain_se same same_se) using `r3'
foreach b in gaits imp subm ridermk mov {
    fereg `b' nwf, absorb(cj) cluster(hkid)
    local b0 = _b[_d_nwf]
    local s0 = _se[_d_nwf]
    local b1 = .
    local s1 = .
    if "`b'" != "mov" {
        fereg `b' nwf mov m2 m3, absorb(cj) cluster(hkid)
        local b1 = _b[_d_nwf]
        local s1 = _se[_d_nwf]
    }
    display as text "`b': same class + judge " %7.3f `b0' " (" %6.4f `s0' ");  same test " %7.3f `b1' " (" %6.4f `s1' ")"
    post `p3' ("`b'") (`b0') (`s0') (`b1') (`s1')
}
postclose `p3'
display as text "Expect same class + judge: gaits -0.332, impulsion -0.281, submission -0.151, rider -0.159, movements -0.196"
* check (outside review, Dec 24): same-test gaps with reghdfe, if it is installed
if `hasrhd' {
    foreach b in gaits imp subm ridermk {
        quietly reghdfe `b' nwf mov m2 m3, absorb(cj) vce(cluster hkid)
        display as text "reghdfe check, same test, `b': " %7.3f _b[nwf] " (se " %6.4f _se[nwf] ")"
    }
}
* Robustness for the "equally good test" (Dec 23 technical note): linear and square controls for the movement average, vs the cubic
foreach b in gaits imp subm ridermk {
    quietly fereg `b' nwf mov, absorb(cj) cluster(hkid)
    local bl = _b[_d_nwf]
    quietly fereg `b' nwf mov m2, absorb(cj) cluster(hkid)
    display as text "`b' same test, linear control " %7.3f `bl' ", square control " %7.3f _b[_d_nwf]
}
display as text "Expect linear: gaits -0.224, impulsion -0.117, submission 0.077, rider 0.010"
display as text "Expect square: gaits -0.215, impulsion -0.111, submission 0.075, rider 0.017 (cubic: -0.215 / -0.111 / 0.075 / 0.017)"
display as text "Expect same test: gaits -0.215 (se 0.0034), impulsion -0.111, rider 0.017, submission 0.075 (se 0.0028)"
levelsof lvl, local(lvls)
foreach l of local lvls {
    foreach b in gaits subm {
        fereg `b' nwf if lvl == `l', absorb(cj) cluster(hkid)
        display as text "level `l' `b': " %7.3f _b[_d_nwf]
    }
}
display as text "Expect by level (gaits, submission): Training -0.379, -0.207; First -0.347, -0.153; Second -0.301, -0.095; Third -0.285, -0.125; Fourth -0.273, -0.124"
foreach s in AA Open JR {
    foreach b in gaits imp subm ridermk {
        fereg `b' nwf if status == "`s'", absorb(cj) cluster(hkid)
        display as text "`s' `b': " %7.3f _b[_d_nwf]
    }
}
display as text "Expect AA: -0.302 -0.246 -0.111 -0.118; Open: -0.349 -0.284 -0.138 -0.173; JR: -0.300 -0.255 -0.113 -0.134 (gaits imp subm rider)"
* older charts, no longer in the post (x_*): gap by box, same test, same test dot chart
preserve
use `r3', clear
gen y = 0
replace y = 4 if box == "gaits"
replace y = 3 if box == "imp"
replace y = 2 if box == "ridermk"
replace y = 1 if box == "subm"
label define boxl 4 "Gaits" 3 "Impulsion" 2 "Rider" 1 "Submission"
label values y boxl
summarize plain if box == "mov", meanonly
local mv = r(mean)
drop if box == "mov"
gen lab0 = string(plain, "%4.2f")
gen lab1 = string(same, "%4.2f")
replace lab1 = "+" + lab1 if same > 0.005
* chart 2
twoway (bar plain y, horizontal color("$RUST") barwidth(0.6)) ///
       (scatter y plain, msymbol(none) mlabel(lab0) mlabpos(9) mlabcolor("$INK") mlabsize(small)), ///
    xline(`mv', lcolor("$INK") lpattern(dash)) xline(0, lcolor("$INK")) ///
    title(`"{fontface "Lora":Breed shows up most on gaits and impulsion, least on submission and the rider marks.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Collective mark of non-warmbloods compared with warmbloods, same class, same judge. Dashed line: the average movement.", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Source: publicly available score sheets from select recognized US shows, 2013-2026 (horses with a known breed).", size(vsmall) color("$GREY") pos(7)) ///
    ylabel(1/4, valuelabel angle(0) labcolor("$INK") noticks nogrid) yscale(lcolor(none)) ///
    xlabel(-0.4(0.1)0, format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-0.45 0.02)) ///
    xtitle("Mark compared with warmbloods (marks)", color("$GREY") size(small)) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part3_x_gap_by_box.png", replace width(1920)
* chart 1 (main)
twoway (bar same y if same < 0, horizontal color("$RUST") barwidth(0.6)) ///
       (bar same y if same >= 0, horizontal color("$GREEN") barwidth(0.6)) ///
       (scatter y same if same < 0, msymbol(none) mlabel(lab1) mlabpos(9) mlabcolor("$INK") mlabsize(medium)) ///
       (scatter y same if same >= 0, msymbol(none) mlabel(lab1) mlabpos(3) mlabcolor("$INK") mlabsize(medium)), ///
    xline(0, lcolor("$INK")) ///
    title(`"{fontface "Lora":Same test, different marks: non-warmbloods get less on gaits and impulsion, a bit more on submission.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Collective mark of non-warmbloods compared with warmbloods that rode an equally good test (same movement marks), same class, same judge", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Source: publicly available score sheets from select recognized US shows, 2013-2026 (horses with a known breed).", size(vsmall) color("$GREY") pos(7)) ///
    ylabel(1/4, valuelabel angle(0) labcolor("$INK") noticks nogrid) yscale(lcolor(none)) ///
    xlabel(-0.3(0.1)0.1, format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-0.3 0.15)) ///
    xtitle("<- less than a warmblood      Mark compared with warmbloods, same test (marks)      more ->", color("$GREY") size(small)) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part3_x_same_test_different_boxes.png", replace width(1920)
* appendix chart A1 (dot chart, same look as 3a/3b)
gen lo = same - 1.96 * same_se
gen hi = same + 1.96 * same_se
twoway (rcap lo hi y, horizontal lcolor("$CTX") msize(zero)) ///
       (scatter y same if same < 0 & abs(same) >= 1.96 * same_se, mcolor("$RUST") msize(large)) ///
       (scatter y same if same > 0 & abs(same) >= 1.96 * same_se, mcolor("$GREEN") msize(large)) ///
       (scatter y same if abs(same) < 1.96 * same_se, mcolor("$CTX") msize(large)) ///
       (scatter y same, msymbol(none) mlabel(lab1) mlabpos(12) mlabgap(4) mlabcolor("$INK") mlabsize(small)), ///
    xline(0, lcolor("$INK")) ///
    title(`"{fontface "Lora":All breeds together: for the same test, less on gaits and impulsion, a little more on submission.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Collective mark of all non-warmbloods compared with warmbloods that rode an equally good test, same class, same judge", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Lines show the range the true value likely falls in." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026 (horses with a known breed).", size(vsmall) color("$GREY") pos(7)) ///
    ylabel(1/4, valuelabel angle(0) labcolor("$INK") noticks nogrid) yscale(lcolor(none)) ///
    xlabel(-0.3(0.1)0.1, format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-0.3 0.15)) ///
    xtitle("Mark compared with warmbloods, same test (marks)", color("$GREY") size(small)) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part3_x_A1_collective_marks_overall.png", replace width(1920)
restore

/******************************************************************************
  3C  SAME TEST, BY BREED GROUP (text)
******************************************************************************/
foreach g in Friesian Pony/cob Cross/other Iberian Thoroughbred Morgan Arabian QH/Paint/App {
    local s = substr(ustrlower(subinstr("`g'", "/", "", .)), 1, 2)
    gen byte d_`s' = grp == "`g'"
}
foreach b in gaits imp subm ridermk {
    fereg `b' d_fr d_po d_cr d_ib d_th d_mo d_ar d_qh mov m2 m3, absorb(cj) cluster(hkid)
    display as text "same test, `b': Quarter Horse/Paint/App " %7.3f _b[_d_d_qh] ", Friesian " %7.3f _b[_d_d_fr]
}
display as text "Expect QH/Paint/App: gaits -0.335, impulsion -0.192, submission 0.130, rider 0.010"
display as text "Expect Friesian: gaits -0.076, impulsion -0.001, submission 0.027, rider 0.032"
drop d_*

/******************************************************************************
  3D  POINTS OF FINAL SCORE (text)
******************************************************************************/
* points each box adds to the final %: coefficient x mark / max points x 100 (rider lines averaged, counted x2)
gen double pp_gaits   = 100 * 1 * gaits   / mx
gen double pp_imp     = 100 * 2 * imp     / mx
gen double pp_subm    = 100 * 2 * subm    / mx
gen double pp_ridermk = 100 * 2 * ridermk / mx
gen double pp_all = pp_gaits + pp_imp + pp_subm + pp_ridermk
fereg jpct nwf, absorb(cj) cluster(hkid)
local pp_final = _b[_d_nwf]
display as text "final % gap " %7.3f _b[_d_nwf] "   Expect: -2.008"
foreach b in gaits imp subm ridermk all {
    fereg pp_`b' nwf, absorb(cj) cluster(hkid)
    local b0 = _b[_d_nwf]
    local pp_`b' = `b0'
    fereg pp_`b' nwf mov m2 m3, absorb(cj) cluster(hkid)
    display as text "points from `b': " %7.3f `b0' ";  same test " %7.3f _b[_d_nwf]
}
display as text "Expect plain: gaits -0.104, impulsion -0.177, submission -0.097, rider -0.102, all four -0.480"
display as text "Expect same test: gaits -0.067, impulsion -0.069, submission 0.046, rider 0.009, all four -0.082"

/******************************************************************************
  3E  SAME RIDER (text)
******************************************************************************/
bysort rkid: egen byte mn = min(nwf)
bysort rkid: egen byte mx_ = max(nwf)
gen byte both = mn != mx_
egen tagr = tag(rkid) if both
count if tagr == 1
display as text "Expect: 2944 riders"
foreach b in gaits imp subm ridermk mov {
    fereg `b' nwf if both, absorb(cj) cluster(hkid)
    local b0 = _b[_d_nwf]
    fereg `b' nwf if both, absorb(cj rkid) cluster(hkid)
    local sr_`b' = _b[_d_nwf]
    local srse_`b' = _se[_d_nwf]
    display as text "`b': " %7.3f `b0' " -> same rider " %7.3f _b[_d_nwf] " (" %6.4f _se[_d_nwf] ")"
}
display as text "Expect same-rider ranges (se): gaits 0.0058, impulsion 0.0062, submission 0.0075, rider 0.0051"
display as text "Expect: gaits -0.311 -> -0.267, impulsion -0.258 -> -0.202, submission -0.121 -> -0.076, rider -0.139 -> -0.081, movements -0.171 -> -0.122"
drop mn mx_ both tagr
* chart 1 (main): the gap three ways (same class + judge, same rider, same test) and points off the final score
preserve
use `r3', clear
gen double rider = .
gen double rider_se = .
gen double pts = .
foreach b in gaits imp subm ridermk mov {
    replace rider = `sr_`b'' if box == "`b'"
    replace rider_se = `srse_`b'' if box == "`b'"
    if "`b'" != "mov" replace pts = `pp_`b'' if box == "`b'"
}
list box plain rider same pts, noobs clean
gen y = 5 * (box == "gaits") + 4 * (box == "imp") + 3 * (box == "ridermk") + 2 * (box == "subm") + 1 * (box == "mov")
label define y3w 5 "Gaits (counts x1)" 4 "Impulsion (counts x2)" 3 "Rider (counts x2)" 2 "Submission (counts x2)" 1 "Average movement"
label values y y3w
gen y1 = y + 0.26
gen y2 = y
gen y3 = y - 0.26
foreach v in plain rider same {
    gen lo_`v' = `v' - 1.96 * `v'_se
    gen hi_`v' = `v' + 1.96 * `v'_se
    gen lab_`v' = string(`v', "%4.2f")
    replace lab_`v' = "+" + lab_`v' if `v' > 0.005
    gen lx_`v' = cond(`v' < 0, lo_`v', hi_`v')
}
gen px = 0.21
gen plab = string(pts, "%4.2f") + " pts" if pts < .
gen fx = 0.005
gen flab = "already held fixed" if box == "mov"
summarize pts, meanonly
local p4 = r(sum)
local t1 = "Final score: " + string(`pp_final', "%4.2f") + " pts"
local t2 = "the four boxes: " + string(`p4', "%4.2f") + " pts"
twoway (bar plain y1, horizontal barwidth(0.22) color("$RUST") lwidth(none)) ///
       (bar rider y2, horizontal barwidth(0.22) color("224 180 106") lwidth(none)) ///
       (bar same y3, horizontal barwidth(0.22) color("$GREEN") lwidth(none)) ///
       (rcap lo_plain hi_plain y1, horizontal lcolor("$INK") msize(zero)) ///
       (rcap lo_rider hi_rider y2, horizontal lcolor("$INK") msize(zero)) ///
       (rcap lo_same hi_same y3, horizontal lcolor("$INK") msize(zero)) ///
       (scatter y1 lx_plain, msymbol(none) mlabel(lab_plain) mlabpos(9) mlabcolor("$INK") mlabsize(vsmall)) ///
       (scatter y2 lx_rider, msymbol(none) mlabel(lab_rider) mlabpos(9) mlabcolor("$INK") mlabsize(vsmall)) ///
       (scatter y3 lx_same if same < 0, msymbol(none) mlabel(lab_same) mlabpos(9) mlabcolor("$INK") mlabsize(vsmall)) ///
       (scatter y3 lx_same if same >= 0 & same < ., msymbol(none) mlabel(lab_same) mlabpos(3) mlabcolor("$INK") mlabsize(vsmall)) ///
       (scatter y3 fx if box == "mov", msymbol(none) mlabel(flab) mlabpos(3) mlabcolor("$GREY") mlabsize(vsmall)) ///
       (scatter y px, msymbol(none) mlabel(plab) mlabpos(0) mlabcolor("$RUST") mlabsize(medsmall)), ///
    xline(0, lcolor("$INK")) ///
    text(5.6 0.21 "Points off the" "final score", color("$INK") size(vsmall)) ///
    text(1 0.21 "`t1'" "`t2'", color("$GREY") size(vsmall)) ///
    title(`"{fontface "Lora":Non-warmbloods lose most on gaits and impulsion.}"' `"{fontface "Lora":For the same test, they get a bit more on submission.}"', size(medium) color("$INK") pos(11) justification(left)) ///
    subtitle("Collective mark of non-warmbloods compared with warmbloods, three ways", size(small) color("$GREY") pos(11) justification(left)) ///
    note("Marks on the 0-10 scale. Black lines show the range the true value likely falls in. Same rider = riders who showed both a warmblood and a non-warmblood." ///
         "Same test = holding the movement marks fixed. Points = how much of the final-score gap each box accounts for (same class, same judge)." ///
         "Source: publicly available score sheets from select recognized US shows, 2013-2026 (horses with a known breed).", size(vsmall) color("$GREY")) ///
    ylabel(5 "Gaits (counts x1)" 4 "Impulsion (counts x2)" 3 "Rider (counts x2)" 2 "Submission (counts x2)" 1 "Average movement", angle(0) labcolor("$INK") noticks nogrid) yscale(lcolor(none) range(0.6 5.8)) ///
    xlabel(-0.4(0.1)0.1, format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks) xscale(range(-0.45 0.27)) ///
    xtitle("Mark compared with warmbloods (0-10 scale)", color("$GREY") size(small)) ytitle("") ///
    legend(order(1 "Same class, same judge" 2 "Same rider" 3 "Same test (same movement marks)") rows(1) pos(12) size(small) region(lcolor(none) fcolor("$BG"))) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12) ysize(11)
quietly graph export "$figs/part3_1_breed_gap_three_ways.png", replace width(1800)
restore

/******************************************************************************
  3F  BY FINER BREED, SAME TEST (charts 3a, 3b)
******************************************************************************/
keep if sub != ""
bysort cj: gen ncj2 = _N
keep if ncj2 >= 2
count
display as text "Expect: 196448 sheets"
egen th = tag(sub hk)
bysort sub: egen nhs = total(th)
gen byte kp = nhs >= 100 & !inlist(sub, "Other", "Other cross", "Other pony/Iberian", "Other warmblood")
egen tk = tag(sub) if kp
count if tk == 1
display as text "Expect: 32 finer breeds with 100+ horses"
tempfile r3f
tempname pf
quietly postfile `pf' str12 box str40 sub byte wb long horses double(gap se) using `r3f'
foreach b in gaits imp ridermk subm {
    subgap `b', keepvar(kp) post(`pf') box(`b') controls(mov m2 m3)
}
postclose `pf'
use `r3f', clear
list box sub gap se if inlist(sub, "Thoroughbred", "Quarter Horse", "American WB", "Danish"), noobs clean sepby(box)
display as text "Expect gaits: TB -0.208, QH -0.345, American WB -0.148, Danish 0.068"
display as text "Expect impulsion: TB -0.142, QH -0.203, American WB -0.100, Danish 0.028"
display as text "Expect rider: TB 0.006, QH 0.011; submission: TB 0.061, QH 0.138"
quietly save "$data/part3_finer_breeds.dta", replace
replace sub = "American Warmblood" if sub == "American WB"
replace sub = "Canadian Warmblood" if sub == "Canadian WB"
gen lo = gap - 1.96 * se
gen hi = gap + 1.96 * se
gen col = cond(abs(gap) < 1.96 * se, 0, cond(gap > 0, 1, 2))
gen lab = string(gap, "%4.2f")
replace lab = "+" + lab if gap > 0.005
* row order: 3a sorted by gaits, 3b by submission (top row = highest)
foreach pr in "gaits gaits imp 3a_gaits_and_impulsion_by_breed" "subm ridermk subm 3b_rider_and_submission_by_breed" {
    tokenize `pr'
    local sortby `1'
    local p1 `2'
    local p2 `3'
    local fname `4'
    preserve
    bysort sub: egen double key = max(cond(box == "`sortby'", gap, .))
    egen y = group(key sub)
    mklab y sub
    summarize y, meanonly
    local N = r(max)
    local gl ""
    foreach b in `p1' `p2' {
        local nm = cond("`b'" == "gaits", "Gaits", cond("`b'" == "imp", "Impulsion", cond("`b'" == "subm", "Submission", "Rider")))
        local xl = cond("`sortby'" == "gaits", "-0.4(0.1)0.1", "-0.1(0.1)0.2")
        twoway (rcap lo hi y if box == "`b'", horizontal lcolor("$CTX") msize(zero)) ///
               (scatter y gap if box == "`b'" & col == 1, mcolor("$GREEN") msize(medium)) ///
               (scatter y gap if box == "`b'" & col == 2, mcolor("$RUST") msize(medium)) ///
               (scatter y gap if box == "`b'" & col == 0, mcolor("$CTX") msize(medium)), ///
            xline(0, lcolor("$INK")) title("`nm'", size(medium) color("$INK")) ///
            ylabel(1/`N', valuelabel angle(0) labcolor("$INK") noticks nogrid labsize(vsmall)) yscale(lcolor(none)) ///
            xlabel(`xl', format(%3.1f) labcolor("$GREY") glcolor("$GRID") noticks labsize(small)) ///
            xtitle("") ytitle("") legend(off) graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(g_`b', replace) nodraw
        local gl `gl' g_`b'
    }
    local ttl = cond("`sortby'" == "gaits", "For the same test, the breeds that lose most on gaits also lose most on impulsion.", ///
                     "Rider and submission marks stay close to warmbloods for every breed. Most get a little more on submission.")
    graph combine `gl', rows(1) ycommon ///
        title(`"{fontface "Lora":`ttl'}"', size(medium) color("$INK") pos(11) justification(left)) ///
        subtitle("Collective mark compared with the average warmblood that rode an equally good test (same movement marks), same class, same judge", size(vsmall) color("$GREY") pos(11) justification(left)) ///
        note("Marks on the 0-10 scale (x axis: mark compared with the average warmblood). Lines show the range the true value likely falls in. Breeds with at least 100 horses." ///
             "Source: publicly available score sheets from select recognized US shows, 2013-2026.", size(vsmall) color("$GREY")) ///
        graphregion(color("$BG")) xsize(10) ysize(13)
    quietly graph export "$figs/part3_`fname'.png", replace width(1600)
    graph drop `gl'
    restore
}

/******************************************************************************
  PART 4 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 4  CAN A 6 MOVER BECOME A 7?  (sections 4A-4F)
    4A  Everyone at each level: average of each mark                     (text)
    4B  Same horse across levels, vs its own Training marks              (chart 3)
    4C  Same horse, same level, per year at that level                   (text)
    4D  First-year average vs any later year: share reaching 7+ (7.5+)   (charts 1-2, cover)
    4E  Training cohort 2013-2022: shown at Third / Fourth within 4 years (text; chart 4b)
    4F  Breeds: Third/Fourth within 4 years, gaits by level, same horse  (chart 4, main)
  Sample: Part 0 sheets with all four collective marks (Training-Fourth).
  Movements = movements-only % / 10, on the same 0-10 scale as the boxes.
  Fixed-effect regressions use the fereg program from Parts 2-3 (coefficients
  match Python exactly; standard errors use Stata's small-sample factor).
******************************************************************************/
use "$data/sheets_part1.dta", clear
keep if !missing(imp, subm, ridermk) & mmx > 0
capture drop mov
gen double mov = movpct / 10
count
display as text "Expect: 209652 sheets with all four boxes"
quietly save "$data/part4_sheets.dta", replace

* ---- 4A everyone at each level
table lvl, contents(mean gaits mean imp mean subm mean ridermk mean mov) format(%5.3f)
display as text "Expect: gaits by level 1-5 6.877 6.880 6.834 6.867 6.904"

* ---- 4B same horse across levels (horse + judge fixed effects), vs Training
bysort hk lvl: gen byte _t = _n == 1
bysort hk: egen nlv = total(_t)
drop _t
forvalues k = 2/5 {
    gen byte L`k' = lvl == `k'
}
capture drop hkid jid
egen long hkid = group(hk)
egen long jid = group(judge)
count if nlv >= 2
display as text "Expect: 174553 sheets"
tempfile p4b
quietly postfile P4B str8 mark byte lvl double(chg se) using `p4b', replace
foreach y in gaits imp subm ridermk mov {
    fereg `y' L2 L3 L4 L5 if nlv >= 2, absorb(hkid jid) cluster(hkid)
    post P4B ("`y'") (1) (0) (0)
    forvalues k = 2/5 {
        post P4B ("`y'") (`k') (_b[_d_L`k']) (_se[_d_L`k'])
    }
    display as text "`y' by Fourth vs Training " %6.3f _b[_d_L5]
}
postclose P4B
display as text "Expect: by Fourth gaits -0.199, impulsion -0.384, submission -0.426, rider -0.219, movements -0.466"
preserve
use `p4b', clear
gen str12 nm = cond(mark == "gaits", "Gaits", cond(mark == "imp", "Impulsion", cond(mark == "subm", "Submission", cond(mark == "ridermk", "Rider", "Movements"))))
list mark lvl chg se, noobs sepby(mark)
twoway (connected chg lvl if mark == "gaits", lcolor("$GREEN") mcolor("$GREEN") lwidth(thick)) ///
       (connected chg lvl if mark == "imp", lcolor("$RUST") mcolor("$RUST")) ///
       (connected chg lvl if mark == "subm", lcolor("$RUST") mcolor("$RUST") lpattern(dash)) ///
       (connected chg lvl if mark == "ridermk", lcolor("$CTX") mcolor("$CTX")) ///
       (connected chg lvl if mark == "mov", lcolor("$INK") mcolor("$INK") lpattern(shortdash)), ///
    title(`"{fontface "Lora":Moving up costs every mark. Gaits and rider, the least.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Same horses, change in each mark vs their own Training Level marks (judge differences held fixed)", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xlabel(1 "Training" 2 "First" 3 "Second" 4 "Third" 5 "Fourth", labcolor("$GREY") noticks nogrid) ///
    ylabel(, angle(0) glcolor("$GRID") labcolor("$GREY") noticks format(%4.1f)) xtitle("Level", color("$GREY")) ytitle("Change in mark (0-10)", color("$GREY")) ///
    legend(order(1 "Gaits" 2 "Impulsion" 3 "Submission" 4 "Rider" 5 "Movements") rows(1) region(color("$BG") lcolor("$BG"))) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part4_3_moving_up_costs_every_mark.png", replace width(1920)
restore

* ---- 4C same horse, same level: per year at that level (horse x level + judge fixed effects)
egen long hlid = group(hk lvl)
bysort hlid: egen double d0 = min(date)
gen double yrs = (date - d0) / 365.25
bysort hlid date: gen byte _t = _n == 1
bysort hlid: egen ndt = total(_t)
drop _t
count if ndt >= 3
display as text "Expect: 146774 sheets"
foreach y in gaits imp subm ridermk mov {
    fereg `y' yrs if ndt >= 3, absorb(hlid jid) cluster(hkid)
    display as text "`y' per year at the same level " %7.3f _b[_d_yrs]
}
display as text "Expect: gaits -0.014, impulsion -0.008, submission 0.002, rider -0.008, movements -0.005"

* ---- 4D first-year average vs any later year (horse-years with 3+ sheets)
use "$data/part4_sheets.dta", clear
bysort hk year: gen ny = _N
keep if ny >= 3
foreach m in gaits subm imp ridermk {
    bysort hk year: egen double a_`m' = mean(`m')
}
bysort hk year: keep if _n == 1
bysort hk (year): gen byte first = _n == 1
foreach m in gaits subm imp ridermk {
    gen double t_`m' = a_`m' if !first
    by hk: egen double b_`m' = max(t_`m')
}
keep if first & !missing(b_gaits)
count
display as text "Expect: 6723 horses with 3+ sheets in their first year and in a later year"
tempfile p4d
quietly postfile P4D str8 mark str4 start long horses double reach7 reach75 using `p4d', replace
foreach m in gaits subm imp ridermk {
    local i 0
    foreach r in "0 6.25 6" "6.25 6.75 65" "6.75 7.25 7" "7.25 99 75" {
        tokenize `r'
        quietly count if a_`m' >= `1' & a_`m' < `2'
        local nn = r(N)
        quietly count if a_`m' >= `1' & a_`m' < `2' & b_`m' >= 7
        local r7 = 100 * r(N) / `nn'
        quietly count if a_`m' >= `1' & a_`m' < `2' & b_`m' >= 7.5
        post P4D ("`m'") ("`3'") (`nn') (`r7') (100 * r(N) / `nn')
        display as text "`m' first year about `3': " %6.0fc `nn' " horses, later year 7+: " %5.1f `r7' "%"
    }
}
postclose P4D
display as text "Expect: gaits about 6/6.5/7/7.5+: 6.9 / 17.8 / 46.7 / 86.4% (203 / 1670 / 3642 / 1208 horses)"
display as text "Expect: start about 6, later 7+: gaits 6.9, rider 3.4, impulsion 2.2, submission 1.9"
display as text "Expect: start 7.5+, later 7+: gaits 86.4, rider 62.7, impulsion 59.9, submission 41.6"
display as text "Expect: rider 6/6.5/7: 3.4 / 7.9 / 27.0; impulsion 2.2 / 5.2 / 24.1; submission 1.9 / 4.2 / 14.8"
display as text "Expect (cover): gaits later year 7.5+ by start 6/6.5/7/7.5+: 0.5 / 0.9 / 3.1 / 22.5%"
* Caveat (Dec 23): do first-year 6 movers keep showing? Horses whose first year with 3+ sheets is 2025 or earlier,
* share with a LATER year of 3+ sheets, by first-year gaits band (same bands as above)
preserve
use "$data/part4_sheets.dta", clear
bysort hk year: gen ny = _N
keep if ny >= 3
bysort hk year: egen double a_g = mean(gaits)
bysort hk year: keep if _n == 1
bysort hk (year): gen byte first = _n == 1
by hk: gen byte back = _N > 1
keep if first & year <= 2025
foreach r in "0 6.25 6" "6.25 6.75 65" "6.75 7.25 7" "7.25 99 75" {
    tokenize `r'
    quietly count if a_g >= `1' & a_g < `2'
    local nn = r(N)
    quietly count if a_g >= `1' & a_g < `2' & back
    display as text "first-year gaits about `3': " %6.0fc `nn' " horses, back for a later full year " %5.1f 100 * r(N) / `nn' "%"
}
restore
display as text "Expect: back for a later full year, about 6/6.5/7/7.5+: 34.3 / 42.5 / 48.8 / 53.6% (591 / 3934 / 7458 / 2254 horses)"
preserve
use `p4d', clear
keep if mark == "gaits"
gen x = _n
gen lab = string(reach7, "%3.0f") + "%  (7.5+: " + cond(reach75 < 1, "<1", string(reach75, "%3.0f")) + "%)"
forvalues i = 1/4 {
    local h`i' = string(horses[`i'], "%9.0fc")
}
twoway (bar reach7 x, color("$GREEN") barwidth(0.62)) (scatter reach7 x, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK")), ///
    title(`"{fontface "Lora":Can a 6 mover become a 7? About 1 in 15 do.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Horses by first-year average gaits mark: share that later have a year averaging 7 or more (in brackets: 7.5 or more)", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xlabel(1 `""First year ~6" "`h1' horses""' 2 `""First year ~6.5" "`h2' horses""' 3 `""First year ~7" "`h3' horses""' 4 `""First year 7.5+" "`h4' horses""', labcolor("$INK") noticks nogrid) ylabel(none) yscale(range(0 100) lcolor(none)) ///
    xtitle("First-year average gaits mark", color("$GREY")) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part4_1_can_a_6_mover_become_a_7.png", replace width(1920)
use `p4d', clear
gen x = cond(start == "6", 1, cond(start == "65", 2, cond(start == "7", 3, 4)))
gen panel = cond(mark == "gaits", 1, cond(mark == "ridermk", 2, cond(mark == "imp", 3, 4)))
label define p4pan 1 "Gaits" 2 "Rider" 3 "Impulsion" 4 "Submission"
label values panel p4pan
gen lab = cond(reach7 < 9.5, string(reach7, "%3.1f"), string(reach7, "%3.0f")) + "%"
twoway (bar reach7 x if x == 1, color("$RUST") barwidth(0.7)) (bar reach7 x if x > 1, color("$GREEN") barwidth(0.7)) ///
       (scatter reach7 x, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(medsmall)), ///
    by(panel, rows(1) note("") legend(off) graphregion(color("$BG")) ///
       title(`"{fontface "Lora":Few 6s become 7s, but high gaits marks stay high}"', size(large) color("$INK") pos(11) justification(left)) ///
       subtitle("Share of horses that later had a year averaging 7+ on a mark, by their first-year average on that mark", size(medsmall) color("$GREY") pos(11) justification(left)) ///
       caption("About 6 = first-year average under 6.25, about 6.5 = 6.25 to under 6.75, and so on." ///
               "Source: publicly available score sheets from select recognized US shows, 2013-2026 (Training to Fourth Level; horses with 3+ judges' sheets in their first year and in a later year).", size(vsmall) color("$GREY") pos(7))) ///
    subtitle(, color("$INK") fcolor("$BG") lcolor("$BG") size(medium)) ///
    xlabel(1 "6" 2 "6.5" 3 "7" 4 "7.5+", labcolor("$INK") noticks nogrid labsize(medium)) ylabel(none) yscale(range(0 100) lcolor(none)) ///
    xtitle("First-year average", color("$GREY") size(small)) ytitle("") legend(off) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part4_2_six_to_seven_every_mark.png", replace width(1920)
restore

* ---- 4E Training cohort: shown at Third / Fourth within 4 years of first showing at Training
* cohort: 3+ Training sheets, first Training year 2013-2022; breed group = first known group in sheet-id order
* Dec 24 (outside review): measured going FORWARD from the first Training sheet. Baseline gaits = average of the
* Training sheets in the horse's first Training year only; outcomes count only sheets dated after its first Training
* sheet; horses shown at Third or higher before their first Training sheet are left out.
use "$data/sheets_breeds.dta", clear
keep if lvl == 1
gen byte _nk = grp == ""
bysort hk (_nk sheet): gen g1 = grp[1]
bysort hk: gen n = _N
by hk: egen y0 = min(year)
by hk: egen double d0 = min(date)
by hk: egen double g = mean(cond(year == y0, gaits, .))
by hk: keep if _n == 1
keep if n >= 3 & y0 <= 2022
keep hk g n y0 d0 g1
tempfile coh
quietly save `coh'
use hk lvl date using "$data/sheets_alllevels.dta", clear
keep if lvl >= 4 & !missing(lvl)
collapse (min) dup = date, by(hk)
merge 1:1 hk using `coh', keep(using match) nogenerate
count if dup < d0
display as text "Expect: 157 horses shown at Third or higher before their first Training sheet (left out)"
drop if dup < d0
drop dup
quietly save `coh', replace
* highest level on ANY of the horse's sheets (all levels, before the Training-Fourth / gaits filter) after its first
* Training sheet and up to 4 years after y0
use hk lvl year date using "$data/sheets_alllevels.dta", clear
merge m:1 hk using `coh', keep(match) nogenerate
keep if year <= y0 + 4 & date > d0
collapse (max) top = lvl, by(hk)
merge 1:1 hk using `coh', nogenerate
gen byte third  = top >= 4 & !missing(top)
gen byte fourth = top >= 5 & !missing(top)
count
display as text "Expect: 3806 horses"
gen band = cond(g < 6.25, 1, cond(g < 6.75, 2, cond(g < 7.25, 3, cond(g < 7.75, 4, 5))))
tabstat third fourth, by(band) statistics(n mean) format(%5.3f)
display as text "Expect: reached Third within 4 years by Training gaits about 6/6.5/7/7.5/8+: 7.5 / 9.3 / 18.1 / 31.6 / 36.5%"
display as text "Expect: reached Fourth within 4 years: 2.7 / 3.9 / 7.1 / 19.1 / 19.0% (187 / 1003 / 1883 / 607 / 126 horses)"
preserve
keep if inlist(g1, "Warmblood", "Cross/other", "Iberian", "Pony/cob", "Thoroughbred", "QH/Paint/App", "Friesian", "Morgan", "Arabian")
rename g1 grp
collapse (mean) third fourth (count) cohort = n, by(grp)
tempfile reach
quietly save `reach'
restore
* chart 4b (backup chart, not in the post): by Training gaits band
collapse (mean) third fourth (count) horses = n, by(band)
replace third = 100 * third
replace fourth = 100 * fourth
gen l3 = string(third, "%3.0f") + "%"
gen l4 = string(fourth, "%3.0f") + "%"
gen x3 = band - 0.18
gen x4 = band + 0.18
twoway (bar third x3, color("$CTX") barwidth(0.34)) (bar fourth x4, color("$GREEN") barwidth(0.34)) ///
       (scatter third x3, msymbol(none) mlabel(l3) mlabpos(12) mlabcolor("$INK")) (scatter fourth x4, msymbol(none) mlabel(l4) mlabpos(12) mlabcolor("$INK")), ///
    title(`"{fontface "Lora":Better Training movers go further}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Horses grouped by their average gaits mark in their first Training year: share shown at Third / Fourth within 4 years", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Gaits = average in the horse's first Training year; shows counted after its first Training sheet. Few horses average 8+, so that group is uncertain." "Source: publicly available score sheets from select recognized US shows (horses first shown at Training 2013-2022, 3+ Training sheets).", size(vsmall) color("$GREY") pos(7)) ///
    xlabel(1 "About 6" 2 "About 6.5" 3 "About 7" 4 "About 7.5" 5 "8 or more", labcolor("$INK") noticks nogrid) ylabel(none) yscale(range(0 50) lcolor(none)) ///
    xtitle("Average gaits mark at Training Level", color("$GREY")) ytitle("") ///
    legend(order(1 "Third" 2 "Fourth") rows(1) pos(11) ring(1) region(color("$BG") lcolor("$BG"))) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(7.2)
quietly graph export "$figs/part4_4b_reach_within_4_years.png", replace width(1920)

* ---- 4F breeds: gaits by level and the same horse by Fourth (known breed groups), chart 4
use "$data/sheets_breeds.dta", clear
keep if known & !missing(imp, subm, ridermk) & mmx > 0
gen byte wb = grp == "Warmblood"
table lvl wb, contents(mean gaits) format(%5.3f)
display as text "Expect: warmbloods Training 7.097, Fourth 6.986; other breeds Training 6.706, Fourth 6.703"
forvalues k = 2/5 {
    gen byte L`k' = lvl == `k'
}
capture drop jid
egen long jid = group(judge)
bysort wb hk lvl: gen byte _t = _n == 1
bysort wb hk: egen nlv = total(_t)
forvalues w = 1(-1)0 {
    fereg gaits L2 L3 L4 L5 if wb == `w' & nlv >= 2, absorb(hkid jid) cluster(hkid)
    display as text cond(`w', "warmbloods", "other breeds") ": same horse, Fourth vs Training gaits " %6.3f _b[_d_L5]
}
display as text "Expect: warmbloods -0.260, other breeds -0.156"
* Do the big movers drop out? Each horse's gaits average in its first Training year,
* and whether it has a Fourth sheet dated after its first Training sheet (Dec 24 outside review: forward in time only)
preserve
bysort hk: egen double f4 = min(cond(lvl == 5, date, .))
keep if lvl == 1
bysort hk: egen y0 = min(year)
by hk: egen double d0 = min(date)
gen byte _nfy = year != y0
bysort hk (_nfy sheet): replace wb = wb[1]      // group = first first-year Training sheet's group (sheet-id order), as in the Python run
by hk: egen double tg = mean(cond(year == y0, gaits, .))
by hk: keep if _n == 1
gen byte r4 = f4 > d0 & !missing(f4)
forvalues w = 1(-1)0 {
    foreach r in "0 6.25 6" "6.25 6.75 65" "6.75 7.25 7" "7.25 99 75" {
        tokenize `r'
        quietly count if wb == `w' & tg >= `1' & tg < `2'
        local nn = r(N)
        quietly count if wb == `w' & tg >= `1' & tg < `2' & r4
        display as text cond(`w', "warmbloods", "other breeds") " Training gaits about `3': " %6.0fc `nn' " horses, later show at Fourth " %5.1f 100 * r(N) / `nn' "%"
    }
    quietly summarize tg if wb == `w', meanonly
    local ta = r(mean)
    quietly summarize tg if wb == `w' & r4, meanonly
    display as text cond(`w', "warmbloods", "other breeds") " Training gaits average: all " %4.2f `ta' ", those that later show at Fourth " %4.2f r(mean)
}
restore
display as text "Expect: warmbloods later at Fourth, Training about 6/6.5/7/7.5+: 5.3 / 5.6 / 10.4 / 18.0% (95 / 484 / 2308 / 1651 horses); Training average all 7.11, reach Fourth 7.26"
display as text "Expect: other breeds 4.3 / 5.0 / 5.7 / 9.7%; Training average all 6.71, reach Fourth 6.76"
* one row per breed group
drop _t nlv
bysort grp hk lvl: gen byte _t = _n == 1
bysort grp hk: egen nlv = total(_t)
tempfile p4f
tempname P4F
quietly postfile `P4F' str16 grp double(trn fou L5 L5se) long horses using `p4f', replace
foreach b in "Warmblood" "Cross/other" "Iberian" "Pony/cob" "Thoroughbred" "QH/Paint/App" "Friesian" "Morgan" "Arabian" {
    quietly summarize gaits if grp == "`b'" & lvl == 1, meanonly
    local t = r(mean)
    quietly summarize gaits if grp == "`b'" & lvl == 5, meanonly
    local f = r(mean)
    fereg gaits L2 L3 L4 L5 if grp == "`b'" & nlv >= 2, absorb(hkid jid) cluster(hkid)
    local bb = _b[_d_L5]
    local ss = _se[_d_L5]
    quietly egen _hh = tag(hk) if grp == "`b'" & nlv >= 2
    quietly count if _hh == 1
    local hh = r(N)
    drop _hh
    post `P4F' ("`b'") (`t') (`f') (`bb') (`ss') (`hh')
    display as text "`b': gaits Training " %4.2f `t' ", Fourth " %4.2f `f' ", same horse by Fourth " %6.3f `bb' " (" %6.0fc `hh' " horses)"
}
quietly postclose `P4F'
display as text "Expect (Training / Fourth / same horse): WB 7.10 / 6.99 / -0.260, crosses 6.72 / 6.74 / -0.174, Iberians 6.77 / 6.68 / -0.188,"
display as text "   ponies 6.72 / 6.73 / -0.129, TB 6.71 / 6.63 / -0.229, QH 6.57 / 6.49 / -0.187,"
display as text "   Friesians 6.90 / 6.92 / -0.063, Morgans 6.64 / 6.63 / -0.183, Arabians 6.65 / 6.57 / -0.197"
display as text "Expect same-horse counts: WB 6481, crosses 1734, Iberians 775, ponies 773, TB 788, QH 463, Friesians 287, Morgans 216, Arabians 261"
use `p4f', clear
merge 1:1 grp using `reach', nogenerate
list grp cohort third fourth, noobs clean
display as text "Expect within 4 years Third / Fourth (cohort): WB 25.1 / 12.4 (1773), crosses 13.5 / 4.8 (652), Iberians 20.6 / 9.1 (165),"
display as text "   ponies 14.3 / 7.1 (294), TB 7.5 / 2.9 (307), QH 4.9 / 3.4 (267),"
display as text "   Friesians 11.7 / 0.9 (111), Morgans 5.9 / 3.0 (101), Arabians 10.0 / 1.8 (110)"
quietly summarize cohort
local nco = string(r(sum), "%9.0fc")
quietly summarize cohort if inlist(grp, "Iberian", "Friesian", "Morgan", "Arabian")
local smin = r(min)
local smax = r(max)
quietly summarize horses
local nsh = string(r(sum), "%9.0fc")
gsort -trn
gen y = _N - _n + 1
gen nm = ""
replace nm = "Warmbloods" if grp == "Warmblood"
replace nm = "Crosses, other" if grp == "Cross/other"
replace nm = "Iberians" if grp == "Iberian"
replace nm = "Ponies, cobs" if grp == "Pony/cob"
replace nm = "Thoroughbreds" if grp == "Thoroughbred"
replace nm = "QHs, Paints" if grp == "QH/Paint/App"
replace nm = "Friesians" if grp == "Friesian"
replace nm = "Morgans" if grp == "Morgan"
replace nm = "Arabians" if grp == "Arabian"
mklab y nm
replace third = 100 * third
replace fourth = 100 * fourth
gen y3 = y + 0.17
gen y4 = y - 0.17
gen l3 = string(third, "%3.0f") + "%"
gen l4 = string(fourth, "%3.0f") + "%"
gen lo = L5 - 1.96 * L5se
gen hi = L5 + 1.96 * L5se
gen l5 = subinstr(string(L5, "%4.2f"), "0.", ".", 1)
gen xl = 0.03
local yl
forvalues i = 1/`=_N' {
    local yl `yl' `=y[`i']' "`=nm[`i']'"
}
* left: reached Third / Fourth within 4 years
twoway (bar third y3, horizontal color("224 180 106") barwidth(0.33)) (bar fourth y4, horizontal color("$GREEN") barwidth(0.33)) ///
       (scatter y3 third, msymbol(none) mlabel(l3) mlabpos(3) mlabcolor("$INK") mlabsize(medsmall)) ///
       (scatter y4 fourth, msymbol(none) mlabel(l4) mlabpos(3) mlabcolor("$INK") mlabsize(medsmall)), ///
    title("Reached within 4 years", size(medium) color("$INK") pos(11) justification(left)) ///
    ylabel(`yl', angle(0) labcolor("$INK") labsize(medium) noticks nogrid) yscale(range(0.5 9.5) lcolor(none)) xscale(range(0 50) lcolor(none)) xlabel(none) ///
    xtitle("") ytitle("") legend(order(1 "Third" 2 "Fourth") rows(1) pos(12) region(color("$BG") lcolor("$BG")) size(small)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p4f1, replace) nodraw
* middle: average gaits mark at Training and Fourth
twoway (pcspike y trn y fou, lcolor("$CTX") lwidth(medthick)) (scatter y trn, mcolor("$CTX") msize(medlarge)) (scatter y fou, mcolor("$GREEN") msize(medlarge)), ///
    title("Average gaits mark", size(medium) color("$INK") pos(11) justification(left)) ///
    ylabel(none) yscale(range(0.5 9.5) lcolor(none)) xscale(range(6.4 7.2)) xlabel(6.5 6.75 7, labcolor("$GREY") labsize(small) grid glcolor("$GRID")) ///
    xtitle("") ytitle("") legend(order(2 "Training" 3 "Fourth") rows(1) pos(12) region(color("$BG") lcolor("$BG")) size(small)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) fxsize(60) name(p4f2, replace) nodraw
* right: same horses at Fourth vs their own Training
twoway (rspike lo hi y, horizontal lcolor("$RUST%45") lwidth(thick)) (scatter y L5, mcolor("$RUST") msize(medlarge)) ///
       (scatter y xl, msymbol(none) mlabel(l5) mlabpos(3) mlabcolor("$INK") mlabsize(medsmall)), ///
    title("Same horses, Fourth vs Training", size(medium) color("$INK") pos(11) justification(left)) ///
    xline(0, lcolor("$GREY")) ylabel(none) yscale(range(0.5 9.5) lcolor(none)) xscale(range(-0.4 0.12)) ///
    xlabel(-0.3 "-0.3" -0.2 "-0.2" -0.1 "-0.1" 0 "0", labcolor("$GREY") labsize(small) grid glcolor("$GRID")) ///
    xtitle("") ytitle("") legend(off) graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) fxsize(60) name(p4f3, replace) nodraw
graph combine p4f1 p4f2 p4f3, rows(1) imargin(small) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Warmbloods go furthest; most breeds slip on gaits}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Breed by breed: who moves up the levels, and what happens to the gaits mark on the way", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Left: reached that level within 4 years of first showing at Training, counting only later shows (`nco' horses with 3+ Training sheets, first shown 2013-2022); smaller breeds have only `smin'-`smax' horses, read loosely." ///
            "Middle: all judges' sheets. Right: `nsh' horses seen at two or more levels, each compared with its own Training gaits marks, judge differences held fixed; line = 95% range." ///
            "Source: publicly available score sheets from select recognized US shows, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(16) ysize(11.5)
quietly graph export "$figs/part4_4_reach_fourth_by_breed.png", replace width(2000)

/******************************************************************************
  PART 4G STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 4, SECTION 4G  DOES THE IMPULSION MARK FOLLOW THE TROT?   (chart 2b)
  Also builds the walk, trot and canter averages that Part 6 uses.
  Plain gait movements = the ones that show the gait itself (working, collected,
  medium, extended, lengthenings, circles, free walk). Left out: lateral work,
  flying and simple changes, turns on the haunches, pirouettes, halts, rein back
  and transition scores. A movement that names no gait keeps the gait of the
  movement before it (trot at the start of the test).
  Only the result_source_a files number their movements, so only they are used.
******************************************************************************/
use "$data/sheets_part1.dta", clear
keep sheet
tempfile four
quietly save `four'
use "$data/moves_srA.dta", clear
merge m:1 sheet using `four', keep(match) nogenerate
gen mvl = ustrlower(movement)
* sort each movement NAME once, then join back
preserve
keep mvl
bysort mvl: keep if _n == 1
gen byte can = ustrregexm(mvl, "canter|flying|change of lead|tempi|changes every|simple change")
gen byte wlk = ustrregexm(mvl, "walk|haunches") & !can
gen gait = cond(wlk, "walk", cond(can, "canter", cond(ustrregexm(mvl, "trot"), "trot", "")))
gen byte skip = ustrregexm(mvl, "halt|rein back|reinback|salute|transition")
gen byte tech = ustrregexm(mvl, "shoulder|travers|renvers|half.?pass|leg.?yield|haunches|pirou|flying|change of lead|changes every|tempi|simple")
gen byte cc = ustrregexm(mvl, "counter")      // counter-canter, for the Part 6 check
keep mvl gait skip tech cc
tempfile names4g
quietly save `names4g'
restore
merge m:1 mvl using `names4g', nogenerate
sort sheet k
by sheet: replace gait = gait[_n - 1] if gait == "" & _n > 1
replace gait = "trot" if gait == ""
gen byte plain = !skip & !tech
gen double cf_all   = coef
gen double cf_plain = coef * plain
foreach v in walk trot canter {
    gen byte n_`v' = plain & gait == "`v'"
    gen double s_`v' = cond(n_`v' == 1, mark, 0)
    gen byte n_nc_`v' = plain & !cc & gait == "`v'"
    gen double s_nc_`v' = cond(n_nc_`v' == 1, mark, 0)
}
collapse (sum) s_walk s_trot s_canter n_walk n_trot n_canter s_nc_* n_nc_* cf_all cf_plain, by(sheet)
foreach v in walk trot canter {
    gen double `v' = s_`v' / n_`v' if n_`v' > 0
    gen double `v'_nc = s_nc_`v' / n_nc_`v' if n_nc_`v' > 0     // without counter-canter
}
drop s_* n_*
drop if missing(walk, trot, canter)
merge 1:1 sheet using "$data/sheets_part1.dta", keep(match) nogenerate
egen double avg4 = rowmean(gaits imp subm ridermk) if !missing(gaits, imp, subm, ridermk)
quietly save "$data/gait_marks_all.dta", replace      // every sheet, for Part 7
keep if !missing(imp, subm, ridermk)                  // all four boxes, for 4G and Part 6
count
display as text "Expect: 195,367 sheets with all four boxes and a walk, trot and canter average"
quietly save "$data/gait_marks.dta", replace

* each collective mark per extra point on each gait, same class and judge
capture drop clsid
egen long clsid = group(cls)
tempfile p4g
quietly postfile P4G str8 mark byte x double(b se) using `p4g', replace
foreach y in gaits imp subm ridermk {
    fereg `y' walk trot canter, absorb(cj) cluster(clsid)
    post P4G ("`y'") (1) (_b[_d_trot]) (_se[_d_trot])
    post P4G ("`y'") (2) (_b[_d_canter]) (_se[_d_canter])
    post P4G ("`y'") (3) (_b[_d_walk]) (_se[_d_walk])
    display as text "`y' per +1 mark: trot " %5.3f _b[_d_trot] "  canter " %5.3f _b[_d_canter] "  walk " %5.3f _b[_d_walk]
}
postclose P4G
display as text "Expect gaits:      trot 0.261  canter 0.119  walk 0.250"
display as text "Expect impulsion:  trot 0.448  canter 0.243  walk 0.129"
display as text "Expect submission: trot 0.412  canter 0.464  walk 0.127"
display as text "Expect rider:      trot 0.397  canter 0.270  walk 0.110"
use `p4g', clear
keep if mark == "imp"
gen lab = "+" + string(b, "%4.2f")
twoway (bar b x if x == 1, color("$GREEN") barwidth(0.62)) (bar b x if x > 1, color("$CTX") barwidth(0.62)) ///
       (scatter b x, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK")), ///
    title(`"{fontface "Lora":The impulsion mark follows the trot the most.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("How much higher the impulsion mark is when the marks on one gait's movements are 1 point higher", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Same class and judge, same marks on the other two gaits." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xlabel(1 "Trot" 2 "Canter" 3 "Walk", labcolor("$INK") noticks nogrid) ylabel(0(0.1)0.5, angle(0) format(%3.1f) glcolor("$GRID") labcolor("$GREY") noticks) ///
    xtitle("") ytitle("Difference in the impulsion mark", color("$GREY")) legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part4_2b_impulsion_follows_the_trot.png", replace width(2000)

/******************************************************************************
  PART 5 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 5  SAME HORSE, LESS EXPERIENCED RIDER  (sections 5A-5E)
    5A  Sample, rider status (juniors counted with amateurs), scores vs class x judge
    5B  Show days, rider spells, switches and kept-rider windows
    5C  Pro gets off: Open rider -> amateur or junior, vs horses that kept their Open rider   (charts 1-2)
    5D  Pro gets on: amateur or junior -> Open rider, vs horses that kept their amateur/junior (chart 2)
    5E  Gaits vs each other mark (is the gaits change different?)                            (text)
  Design (same steps as editorial/python/part5_final.py):
    scores   each mark minus the mean of the OTHER sheets in the same class x judge (3+ sheets)
    days     horse x level x show date with one rider; average of its sheets; status = most common
             non-blank status that day (ties: AA)
    spells   runs of show days with the same rider (per horse x level, by date); status = most common
             non-blank day status (ties: AA)
    switch   two back-to-back spells, each 2+ days, 365 days or less apart: last up to 4 days before
             (e = -4..-1) and first up to 4 after (e = 0..3)
    kept     every spell of 6+ days with status Open or AA, split in the middle (first "after" day =
             floor(days / 2)), up to 4 days each side, 365 days or less across the split
    change   per window: mean of the days after minus mean of the days before
    estimate regression of the change on a switch dummy, kept-rider windows weighted by the number of
             switches within one level of theirs (zero-weight windows dropped), clustered by horse
    by day   the same regression for each day e: that day minus the window's own average before
******************************************************************************/
use "$data/sheets_breeds.dta", clear
keep if !missing(imp, subm, ridermk) & mmx > 0 & hk != "" & rk != ""
replace status = "AA" if status == "JR"
count
display as text "Expect: 209652 sheets"
capture drop mov
gen double mov = movpct / 10
foreach o in mov imp subm ridermk {
    gen double gm_`o' = gaits - `o'
}
local O jpct mov gaits imp subm ridermk gm_mov gm_imp gm_subm gm_ridermk
capture drop ncj
bysort cj: gen ncj = _N
keep if ncj >= 3
foreach o of local O {
    bysort cj: egen double _cs_`o' = total(`o')                  // _cs_: s_imp, s_subm already exist (Part 0 sums)
    gen double r_`o' = `o' - (_cs_`o' - `o') / (ncj - 1)
    drop _cs_`o'
}
count
display as text "Expect: 195488 sheets in classes with 3+ sheets"

* ---- 5B show days, spells, windows
bysort hk lvl date rk: gen byte _t = _n == 1
by hk lvl date: egen nrk = total(_t)
keep if nrk == 1
by hk lvl date: egen nAA = total(status == "AA")
by hk lvl date: egen nOp = total(status == "Open")
gen dst = cond(nAA == 0 & nOp == 0, "", cond(nAA >= nOp, "AA", "Open"))
foreach o of local O {
    by hk lvl date: egen double d_`o' = mean(r_`o')
}
by hk lvl date: keep if _n == 1
keep hk rk lvl date dst d_*
count
display as text "Expect: 111209 horse show days with one rider"
sort hk lvl date
gen long spell = sum(rk != rk[_n - 1] | hk != hk[_n - 1] | lvl != lvl[_n - 1])
bysort spell (date): gen k = _n - 1
by spell: gen len = _N
by spell: egen sAA = total(dst == "AA")
by spell: egen sOp = total(dst == "Open")
gen sst = cond(sAA == 0 & sOp == 0, "", cond(sAA >= sOp, "AA", "Open"))
by spell: egen double d0 = min(date)
by spell: egen double d1 = max(date)
egen long hkid = group(hk)
quietly save "$data/part5_days.dta", replace
* one row per spell: does it start a switch with the next spell?
preserve
by spell: keep if _n == 1
keep spell hk lvl len sst d0 d1
sort spell
gen byte sw = hk == hk[_n + 1] & lvl == lvl[_n + 1] & len >= 2 & len[_n + 1] >= 2 & ///
              d0[_n + 1] - d1 <= 365 & sst != "" & sst[_n + 1] != ""
gen type = sst + "->" + sst[_n + 1] if sw
gen byte swin = sw[_n - 1] == 1                // this spell is the "after" side of a switch
gen typein = type[_n - 1] if swin
keep spell sw type swin typein
tempfile sp
quietly save `sp'
restore
merge m:1 spell using `sp', nogenerate
sort spell date
* before side of each switch: last up to 4 days; window id = the "before" spell
preserve
keep if sw & k >= len - 4
gen long wid = spell
gen e = k - len
tempfile wb
quietly save `wb'
restore
* after side: first up to 4 days; window id = the spell before
preserve
keep if swin & k < 4
gen long wid = spell - 1
gen e = k
replace type = typein
tempfile wa
quietly save `wa'
restore
* kept-rider windows: spells of 6+ days with status Open or AA, split in the middle
gen cut = floor(len / 2)
gen double dc = date if k == cut
gen double dp = date if k == cut - 1
by spell: egen double dcut = max(dc)
by spell: egen double dpre = max(dp)
keep if len >= 6 & inlist(sst, "Open", "AA") & k >= max(0, cut - 4) & k < cut + 4 & dcut - dpre <= 365
gen long wid = 10000000 + spell
gen e = k - cut
replace type = sst + "=" + sst
append using `wb'
append using `wa'
keep wid hk hkid lvl date e type d_*
tab type if e == -1
display as text "Expect windows: Open->AA 168, AA->Open 70, Open=Open 849, AA=AA 1958"
quietly save "$data/part5_windows.dta", replace

* ---- 5C-5E the regressions
tempfile p5post p5day
quietly postfile PP str8 tag str12 out double(b se) long(n nc nch) using `p5post', replace
quietly postfile PD str8 tag str12 out int e double(b se) using `p5day', replace
foreach pair in "off Open->AA Open=Open" "on AA->Open AA=AA" {
    tokenize `pair'
    local tag `1'
    local treat `2'
    local ctrl `3'
    use "$data/part5_windows.dta", clear
    keep if type == "`treat'" | type == "`ctrl'"
    gen byte tr = type == "`treat'"
    gen byte post = e >= 0
    * window weights: switches 1; kept-rider windows = number of switches within one level
    preserve
    keep if tr
    bysort wid: keep if _n == 1
    forvalues l = 1/5 {
        quietly count if lvl == `l'
        local nt`l' = r(N)
    }
    restore
    gen double w = 1 if tr
    forvalues l = 1/5 {
        local s = 0
        forvalues m = 1/5 {
            if abs(`m' - `l') <= 1 local s = `s' + `nt`m''
        }
        replace w = `s' if !tr & lvl == `l'
    }
    drop if w == 0
    * window's own average before the switch
    foreach o of local O {
        bysort wid: egen double pre_`o' = mean(cond(post, ., d_`o'))
        bysort wid: egen double pst_`o' = mean(cond(post, d_`o', .))
    }
    quietly save "$data/part5_`tag'_days.dta", replace
    bysort wid: keep if _n == 1
    quietly count if tr
    local n = r(N)
    quietly count if !tr
    local nc = r(N)
    egen byte _h = tag(hk) if !tr
    quietly count if _h == 1
    local nch = r(N)
    display as text "`treat': `n' switches; `nc' kept-rider windows on `nch' horses"
    foreach o of local O {
        gen double y_`o' = pst_`o' - pre_`o'
        quietly regress y_`o' tr [aw = w], vce(cluster hkid)
        post PP ("`tag'") ("`o'") (_b[tr]) (_se[tr]) (`n') (`nc') (`nch')
        display as text "`treat' `o': " %7.3f _b[tr] " (se " %5.3f _se[tr] ")"
    }
    * by day
    use "$data/part5_`tag'_days.dta", clear
    foreach o in jpct mov gaits imp subm ridermk {
        gen double z_`o' = d_`o' - pre_`o'
        forvalues e = -4/3 {
            quietly regress z_`o' tr [aw = w] if e == `e', vce(cluster hkid)
            post PD ("`tag'") ("`o'") (`e') (_b[tr]) (_se[tr])
        }
    }
}
postclose PP
postclose PD
use `p5post', clear
list, noobs sepby(tag)
display as text "Expect off (168 switches, 849 windows, 677 horses): final -2.921 (0.369), movements -0.293, gaits -0.110 (0.030), impulsion -0.238, submission -0.356, rider -0.392"
display as text "Expect off gaits minus: movements 0.182 (0.030), impulsion 0.127 (0.031), submission 0.246 (0.049), rider 0.282 (0.032)"
display as text "Expect on (70 switches, 1958 windows, 1461 horses): final 1.364 (0.651), movements 0.129, gaits 0.155 (0.048), impulsion 0.136, submission 0.176, rider 0.189"
display as text "Expect on gaits minus: movements 0.026 (0.044), impulsion 0.019 (0.044), submission -0.021 (0.079), rider -0.034 (0.050)"
quietly save "$data/part5_estimates.dta", replace

* ---- chart 1: by day, pro gets off (six panels)
use `p5day', clear
keep if tag == "off"
gen double lo = b - 1.96 * se
gen double hi = b + 1.96 * se
quietly save "$data/part5_by_day.dta", replace
local gl ""
foreach o in jpct mov gaits imp subm ridermk {
    local t = cond("`o'" == "jpct", "Final score (% points)", cond("`o'" == "mov", "Movements", cond("`o'" == "gaits", "Gaits", ///
              cond("`o'" == "imp", "Impulsion", cond("`o'" == "subm", "Submission", "Rider")))))
    local c = cond("`o'" == "gaits", "$GREEN", "$RUST")
    twoway (rcap lo hi e if e < 0 & out == "`o'", lcolor("$CTX")) (scatter b e if e < 0 & out == "`o'", mcolor("$CTX")) ///
           (rcap lo hi e if e >= 0 & out == "`o'", lcolor("`c'")) (scatter b e if e >= 0 & out == "`o'", mcolor("`c'")), ///
        yline(0, lcolor("$GREY")) xline(-0.5, lcolor("$GRID")) title("`t'", size(medium) color("$INK") pos(11)) ///
        xlabel(-4 "-4" -2 "-2" -1 "last" 0 "1st" 2 "3", labcolor("$GREY") noticks nogrid) ylabel(, angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
        xtitle("Show days before and after the switch", size(small) color("$GREY")) ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p5_`o', replace) nodraw
    local gl `gl' p5_`o'
}
graph combine `gl', rows(2) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":When an amateur or junior takes over, the horse scores about 3 points lower. The gaits mark moves least.}"', size(medium) color("$INK") pos(11) justification(left)) ///
    subtitle("Same horse, same level, vs its days with the Open rider and vs horses that kept their Open rider. Marks on the 0-10 scale.", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Lines = 95% range. Changes are measured from the average of the last four show days with the Open rider." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(13.6)
quietly graph export "$figs/part5_1_amateur_takes_over.png", replace width(1920)

* ---- chart 2: both ways, dots with 95% ranges
use "$data/part5_estimates.dta", clear
keep if inlist(out, "mov", "gaits", "imp", "subm", "ridermk")
gen y = cond(out == "mov", 5, cond(out == "gaits", 4, cond(out == "imp", 3, cond(out == "subm", 2, 1))))
gen double lo = b - 1.96 * se
gen double hi = b + 1.96 * se
gen lab = string(b, "%5.2f")
label define p5y 5 "Movements" 4 "Gaits" 3 "Impulsion" 2 "Submission" 1 "Rider"
label values y p5y
local gl ""
foreach t in off on {
    local c = cond("`t'" == "off", "$RUST", "$GREEN")
    local h = cond("`t'" == "off", "Pro gets off: an amateur or junior takes over", "Pro gets on: an Open rider takes over")
    twoway (rcap lo hi y if tag == "`t'" & out != "gaits", horizontal lcolor("`c'")) (scatter y b if tag == "`t'" & out != "gaits", mcolor("`c'") msize(large) mlabel(lab) mlabpos(12) mlabcolor("`c'")) ///
           (rcap lo hi y if tag == "`t'" & out == "gaits", horizontal lcolor("$GREY")) (scatter y b if tag == "`t'" & out == "gaits", mcolor("$GREY") msize(large) mlabel(lab) mlabpos(12) mlabcolor("$GREY")), ///
        xline(0, lcolor("$INK")) title("`h'", size(medium) color("$INK") pos(11)) ///
        ylabel(1(1)5, valuelabel angle(0) labcolor("$INK") noticks nogrid) xlabel(-0.6(0.2)0.6, format(%3.1f) labcolor("$GREY") noticks glcolor("$GRID")) xscale(range(-0.7 0.6)) ///
        xtitle("Change in mark (0-10)", size(small) color("$GREY")) ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p5w_`t', replace) nodraw
    local gl `gl' p5w_`t'
}
graph combine `gl', rows(2) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Same horse. Pro gets off: -3 points. Pro gets on: +1.4 points.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("First four show days with the new rider vs the last four before, vs horses that kept their rider", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Lines = 95% range." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(13.6)
quietly graph export "$figs/part5_2_both_ways.png", replace width(1920)

/******************************************************************************
  PART 6 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 6  IF ONLY ONE GAIT GETS 7s, YOU WANT IT TO BE THE TROT  (sections 6A-6G)
    6A  All 6s vs 7s on one gait: final score and collective marks   (charts 1, 2, A1)
    6B  Gaits and impulsion, gap vs all 6s with 95% ranges           (chart 3)
    6C  Same class and judge; share scoring 70%                      (text)
    6D  Build the FEI sheets (PSG, Intermediate, Grand Prix)
    6E  FEI: final score (all years), collective marks (before 2018) (chart 4)
    6F  FEI: counting changes, pirouettes and half-passes too        (text)
    6F2 FEI check: passage and piaffe counted as trot               (Sources)
    6G  Why 6s on all three gaits is not exactly 60%                 (text)
  6A also checks the gait averages without counter-canter movements (intro).
  "6s" = the average mark on that gait's plain movements is 5.75 to 6.25.
  "7s" = 6.75 to 7.25. Gait averages come from section 4G (gait_marks.dta).
  95% ranges are clustered by horse. Groups: 0 all 6s, 1 walk 7s, 2 trot 7s,
  3 canter 7s (the other two gaits 6s), 4 all 7s.
  The post counts 9,677 tests with all 6s and this file 9,676: the shared Part 0
  also drops a sheet left alone in its class. The all-6s average is 60.25% either
  way (60.3% in the post).
******************************************************************************/
global GOLD "224 180 106"

* mean and standard error clustered by horse
capture program drop cmean
program define cmean, rclass
    syntax varname [if], CLuster(varname)
    marksample touse
    tempvar u t f
    quietly summarize `varlist' if `touse', meanonly
    local n = r(N)
    local m = r(mean)
    quietly gen double `u' = cond(`touse', `varlist' - `m', 0)
    sort `cluster'
    quietly by `cluster': egen double `t' = total(`u')
    quietly by `cluster': gen byte `f' = _n == 1
    quietly replace `t' = `t'^2
    quietly summarize `t' if `f', meanonly
    return scalar se = sqrt(r(sum)) / `n'
    return scalar mean = `m'
    return scalar n = `n'
end
* group a sheet by its walk, trot and canter averages (arguments: the three averages, new variable)
capture program drop gaitgroup
program define gaitgroup
    args w t c out
    quietly {
        gen byte `out' = .
        replace `out' = 0 if inrange(`w', 5.75, 6.25) & inrange(`t', 5.75, 6.25) & inrange(`c', 5.75, 6.25)
        replace `out' = 1 if inrange(`w', 6.75, 7.25) & inrange(`t', 5.75, 6.25) & inrange(`c', 5.75, 6.25)
        replace `out' = 2 if inrange(`w', 5.75, 6.25) & inrange(`t', 6.75, 7.25) & inrange(`c', 5.75, 6.25)
        replace `out' = 3 if inrange(`w', 5.75, 6.25) & inrange(`t', 5.75, 6.25) & inrange(`c', 6.75, 7.25)
        replace `out' = 4 if inrange(`w', 6.75, 7.25) & inrange(`t', 6.75, 7.25) & inrange(`c', 6.75, 7.25)
    }
end
* one line-chart panel from a file of means (variables y g x m lo hi)
capture program drop gaitpanel
program define gaitpanel
    syntax, Y(string) NAME(string) HEAD(string) XLAB(string asis) YLAB(string asis) XMAX(real)
    local pl ""
    foreach g in 0 1 3 2 {
        local c = cond(`g' == 0, "$CTX", cond(`g' == 1, "$GOLD", cond(`g' == 2, "$GREEN", "$RUST")))
        local p = cond(`g' == 0, "dash", "solid")
        local pl `"`pl' (rarea lo hi x if y == "`y'" & g == `g', color("`c'%22") lwidth(none))"'
        local pl `"`pl' (connected m x if y == "`y'" & g == `g', lcolor("`c'") mcolor("`c'") lpattern(`p') lwidth(medthick))"'
    }
    sort y g x
    twoway `pl', subtitle("`head'", size(medium) color("$INK") pos(11) justification(left)) ///
        xlabel(`xlab', labcolor("$GREY") noticks nogrid) xscale(range(0.8 `xmax')) ///
        ylabel(`ylab', angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
        xtitle("Level", color("$GREY")) ytitle("") ///
        legend(order(8 "Trot 7s" 6 "Canter 7s" 4 "Walk 7s" 2 "All 6s") rows(1) region(color("$BG") lcolor("$BG"))) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(`name', replace) nodraw
end

/* ---- 6A all 6s vs 7s on one gait, Training to Fourth ---------------------------- */
use "$data/gait_marks.dta", clear
gaitgroup walk trot canter g
gen byte two7 = (inrange(walk, 5.75, 6.25) & inrange(trot, 6.75, 7.25) & inrange(canter, 6.75, 7.25)) | ///
                (inrange(walk, 6.75, 7.25) & inrange(trot, 5.75, 6.25) & inrange(canter, 6.75, 7.25)) | ///
                (inrange(walk, 6.75, 7.25) & inrange(trot, 6.75, 7.25) & inrange(canter, 5.75, 6.25))
quietly save "$data/part6_sheets.dta", replace
* check: leave counter-canter movements out of the gait averages
gaitgroup walk_nc trot_nc canter_nc gnc
quietly summarize jpct if gnc == 0, meanonly
local b0 = r(mean)
display as text "without counter-canter: all 6s " %4.1f `b0' "% (n " %6.0fc r(N) ")"
forvalues g = 1/3 {
    quietly summarize jpct if gnc == `g', meanonly
    display as text "   group `g' (1 walk, 2 trot, 3 canter): " %4.1f r(mean) - `b0' " points above all 6s (n " %6.0fc r(N) ")"
}
display as text "Expect: all 6s 60.2% (n 9,690); walk +1.8 (n 4,292), trot +3.4 (n 1,152), canter +2.6 (n 1,778)"
drop gnc
keep if !missing(g)
tab g
display as text "Expect: all 6s 9,676, walk 7s 4,294, trot 7s 1,163, canter 7s 1,775, all 7s 11,860"
tempfile p6a
quietly postfile P6A str8 y byte(g x) double(m se n) using `p6a', replace
forvalues g = 0/4 {
    foreach y in jpct avg4 gaits imp subm ridermk {
        cmean `y' if g == `g', cluster(hk)
        post P6A ("`y'") (`g') (0) (r(mean)) (r(se)) (r(n))
        forvalues l = 1/5 {
            cmean `y' if g == `g' & lvl == `l', cluster(hk)
            post P6A ("`y'") (`g') (`l') (r(mean)) (r(se)) (r(n))
        }
    }
}
postclose P6A
preserve
use `p6a', clear
gen double lo = m - 1.96 * se
gen double hi = m + 1.96 * se
quietly save "$data/part6_means.dta", replace
format m %6.2f
list g m se n if y == "jpct" & x == 0, noobs
display as text "Expect final score: all 6s 60.25, walk 62.00, trot 63.59, canter 62.88, all 7s 68.86"
foreach y in jpct avg4 {
    display as text "`y' by level (columns 1-5)"
    tabdisp g x if y == "`y'" & x > 0 & g < 4, cell(m)
}
display as text "Expect final score by level, trot:   65.26 64.59 63.33 63.17 62.49"
display as text "Expect final score by level, canter: 63.40 64.45 63.69 61.87 62.54"
display as text "Expect final score by level, walk:   62.65 62.31 61.21 60.82 61.40"
display as text "Expect collectives by level, trot:   6.60 6.61 6.53 6.53 6.49"
display as text "Expect collectives by level, canter: 6.47 6.56 6.56 6.40 6.46"
display as text "Expect collectives by level, walk:   6.35 6.33 6.29 6.28 6.36"
foreach y in gaits imp subm ridermk {
    display as text "`y', all levels"
    list g m if y == "`y'" & x == 0, noobs clean
}
display as text "Expect gaits      (6s, walk, trot, canter): 6.58 6.80 6.90 6.79"
display as text "Expect impulsion  (6s, walk, trot, canter): 6.06 6.20 6.52 6.37"
display as text "Expect submission (6s, walk, trot, canter): 5.85 5.96 6.14 6.16"
display as text "Expect rider      (6s, walk, trot, canter): 6.23 6.34 6.61 6.53"
* chart 1: points above a test with all 6s
keep if y == "jpct" & x == 0 & g < 4
quietly summarize m if g == 0, meanonly
local base = r(mean)
local bs = string(`base', "%5.2f")
gen double gain = m - `base'
drop if g == 0
gen byte px = cond(g == 2, 1, cond(g == 3, 2, 3))
gen lab = "+" + string(gain, "%3.1f")
forvalues i = 1/3 {
    quietly summarize m if px == `i', meanonly
    local s`i' = string(r(mean), "%4.1f")
}
twoway (bar gain px if px == 1, color("$GREEN") barwidth(0.62)) (bar gain px if px > 1, color("$CTX") barwidth(0.62)) ///
       (scatter gain px, msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK")), ///
    title(`"{fontface "Lora":If only one gait gets 7s, you want it to be the trot.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("How much higher the final score is than in a test with 6s on all three gaits (`bs'%)", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("The percent under each bar is the average final score." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xlabel(1 `" "7s on the trot" "`s1'%" "' 2 `" "7s on the canter" "`s2'%" "' 3 `" "7s on the walk" "`s3'%" "', labcolor("$INK") noticks nogrid) ///
    ylabel(0(1)4, angle(0) glcolor("$GRID") labcolor("$GREY") noticks) xtitle("") ytitle("Percentage points", color("$GREY")) legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part6_1_which_gait.png", replace width(2000)
* chart 2: by level
use "$data/part6_means.dta", clear
keep if x > 0 & g < 4
gaitpanel, y(jpct) name(p6_2a) head("Final score (%)") xlab(1 "Training" 2 "First" 3 "Second" 4 "Third" 5 "Fourth") ylab(60(2)66) xmax(5.2)
gaitpanel, y(avg4) name(p6_2b) head("Average collective mark") xlab(1 "Training" 2 "First" 3 "Second" 4 "Third" 5 "Fourth") ylab(6.2 "6.2" 6.4 "6.4" 6.6 "6.6") xmax(5.2)
graph combine p6_2a p6_2b, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":At every level, 7s on the walk go with the smallest boost.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("When all three gaits get 6s, and when one gait gets 7s and the other two 6s", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Bands are 95% confidence intervals." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part6_2_by_level.png", replace width(2000)
* appendix chart: each collective mark
local i 0
local gl ""
foreach y in gaits imp subm ridermk {
    local ++i
    local h : word `i' of Gaits Impulsion Submission Rider
    gaitpanel, y(`y') name(p6_a`i') head("`h'") xlab(1 "Trn" 2 "1st" 3 "2nd" 4 "3rd" 5 "4th") ylab(6 "6.0" 6.5 "6.5" 7 "7.0") xmax(5.2)
    local gl `gl' p6_a`i'
}
graph combine `gl', rows(2) ycommon graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Trot 7s stand out on impulsion. Canter catches up on submission.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Each collective mark when all three gaits get 6s, and when one gait gets 7s and the other two 6s", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Bands are 95% confidence intervals." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(12.8)
quietly graph export "$figs/part6_A1_each_mark.png", replace width(2000)
restore

/* ---- 6B gaits and impulsion: gap vs all 6s --------------------------------------- */
keep if g < 4
gen byte d_walk   = g == 1
gen byte d_trot   = g == 2
gen byte d_canter = g == 3
capture drop hkid
capture drop clsid
egen long hkid = group(hk)
egen long clsid = group(cls)
tempfile p6b
quietly postfile P6B str8 y byte x double(b se) using `p6b', replace
foreach y in gaits imp {
    quietly regress `y' d_walk d_trot d_canter, vce(cluster hkid)
    post P6B ("`y'") (1) (_b[d_trot]) (_se[d_trot])
    post P6B ("`y'") (2) (_b[d_canter]) (_se[d_canter])
    post P6B ("`y'") (3) (_b[d_walk]) (_se[d_walk])
    display as text "`y' vs all 6s: trot " %5.3f _b[d_trot] " (" %5.3f _se[d_trot] ")  canter " %5.3f _b[d_canter] " (" %5.3f _se[d_canter] ")  walk " %5.3f _b[d_walk] " (" %5.3f _se[d_walk] ")"
}
postclose P6B
display as text "Expect gaits:     trot 0.319  canter 0.210  walk 0.220"
display as text "Expect impulsion: trot 0.464  canter 0.310  walk 0.142"
preserve
use `p6b', clear
gen double lo = b - 1.96 * se
gen double hi = b + 1.96 * se
gen lab = "+" + string(b, "%4.2f")
foreach y in gaits imp {
    local h = cond("`y'" == "gaits", "Gaits mark", "Impulsion mark")
    twoway (bar b x if y == "`y'" & x == 1, color("$GREEN") barwidth(0.62)) (bar b x if y == "`y'" & x > 1, color("$CTX") barwidth(0.62)) ///
           (rcap lo hi x if y == "`y'", lcolor("$INK")) (scatter hi x if y == "`y'", msymbol(none) mlabel(lab) mlabpos(12) mlabcolor("$INK")), ///
        subtitle("`h'", size(medium) color("$INK") pos(11) justification(left)) ///
        xlabel(1 "Trot 7s" 2 "Canter 7s" 3 "Walk 7s", labcolor("$INK") noticks nogrid) ylabel(0(0.2)0.6, angle(0) format(%3.1f) glcolor("$GRID") labcolor("$GREY") noticks) ///
        xtitle("") ytitle("Difference in the mark", color("$GREY")) legend(off) graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p6_3`y', replace) nodraw
}
graph combine p6_3gaits p6_3imp, rows(1) ycommon graphregion(color("$BG")) ///
    title(`"{fontface "Lora":The trot goes with higher gaits and impulsion marks.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("How much higher the mark is when one gait gets 7s, compared with 6s on all three", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Lines are 95% confidence intervals." "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part6_3_gaits_and_impulsion.png", replace width(2000)
restore

/* ---- 6C same class and judge; share scoring 70% ----------------------------------- */
fereg jpct d_walk d_trot d_canter, absorb(cj) cluster(clsid)
display as text "final score vs all 6s, same class and judge: trot " %4.2f _b[_d_d_trot] "  canter " %4.2f _b[_d_d_canter] "  walk " %4.2f _b[_d_d_walk]
display as text "Expect: trot 3.82  canter 2.96  walk 1.58"
use "$data/part6_sheets.dta", clear
gen byte ok70 = jpct >= 70
quietly count if g == 4
local n4 = r(N)
quietly summarize ok70 if g == 4, meanonly
display as text "all 7s: " %6.0fc `n4' " sheets, 70% or more: " %4.1f 100 * r(mean) "%"
display as text "Expect: 11,860 sheets, 30.8%"
gen byte pr = cond(!two7, ., cond(inrange(walk, 5.75, 6.25), 1, cond(inrange(trot, 5.75, 6.25), 2, 3)))
label define prl 1 "trot + canter 7s" 2 "walk + canter 7s" 3 "walk + trot 7s"
label values pr prl
tabstat ok70, by(pr) statistics(n mean) format(%6.4f)
display as text "Expect: 7,125 sheets with 7s on two gaits; 70% or more: trot + canter 0.0421, walk + canter 0.0063, walk + trot 0.0109"

/* ---- 6D FEI sheets: PSG, Intermediate (I-1, I-2), Grand Prix ----------------------- */
tempfile fy facc
local first 1
forvalues y = 2013/2026 {
    display as text "reading FEI levels `y'"
    quietly import delimited using "$ss/result_source_a_movement_scores_all_levels_`y'.csv", ///
        clear varnames(1) encoding("utf-8") stringcols(_all) bindquote(strict) maxquotedrows(unlimited)
    gen long row = _n
    keep if inlist(level, "PSG", "Int", "GP")
    keep row year level show_id class_id ride_control_id horse movement coefficient judge?_name judge?_position judge?_score
    local js ""
    forvalues j = 1/7 {                                // which judge columns this year's file has (checked while the whole file is in memory)
        capture confirm variable judge`j'_score
        if _rc == 0 local js `js' `j'
    }
    quietly save `fy', replace
    foreach j of local js {
        use row year level show_id class_id ride_control_id horse movement coefficient judge`j'_name judge`j'_position judge`j'_score using `fy', clear
        rename (judge`j'_name judge`j'_position judge`j'_score) (judge pos mark_s)
        drop if mark_s == "" | ustrtrim(pos) == "" | ustrtrim(judge) == ""   // no seat or judge name: can't tell whose sheet it is
        if `first' == 0 append using `facc'
        quietly save `facc', replace
        local first 0
    }
}
use `facc', clear
gen cls   = "h" + year + "_" + show_id + "_" + class_id
gen sheet = cls + "_" + ride_control_id + "_" + pos
gen double coef = real(coefficient)
gen double mark = real(mark_s)
replace mark = . if !inrange(mark, 0, 10)
gen hk = ustrlower(ustrtrim(horse))
gen nm = ustrlower(ustrtrim(movement))
* name each line once: collective marks, errors, other marks, and which gait a movement is in
preserve
keep nm
bysort nm: keep if _n == 1
gen str8 col = ""
replace col = "gaits"   if ustrregexm(nm, "^(gaits|paces)")
replace col = "imp"     if col == "" & ustrregexm(nm, "^impulsion")
replace col = "subm"    if col == "" & ustrregexm(nm, "^submission")
replace col = "ridermk" if col == "" & ustrregexm(nm, "^rider")
replace col = "err"     if col == "" & ustrregexm(nm, "^errors?")
replace col = "oth"     if col == "" & ustrregexm(nm, "general impression|harmony|choreograph|music|degree of difficulty|technical|artistic")
gen byte fsline = ustrregexm(nm, "choreograph|music|degree of difficulty")
gen byte noname = nm == ""
gen byte can  = ustrregexm(nm, "canter|flying|change of lead|tempi")
gen byte wlk  = ustrregexm(nm, "walk") & !can
gen gait = cond(wlk, "walk", cond(can, "canter", cond(ustrregexm(nm, "trot"), "trot", "")))
gen byte tech = ustrregexm(nm, "shoulder|travers|renvers|half.?pass|haunches|pirou|flying|change of lead|tempi|zig|passage|piaffe")
gen byte skip = ustrregexm(nm, "halt|rein.?back|salute|transition")
gen byte plain = col == "" & !tech & !skip
gen byte use   = col == "" & !skip
* check: passage and piaffe counted as trot
gen gaitpp = cond(wlk, "walk", cond(can, "canter", cond(ustrregexm(nm, "trot|passage|piaffe"), "trot", "")))
gen byte techpp = ustrregexm(nm, "shoulder|travers|renvers|half.?pass|haunches|pirou|flying|change of lead|tempi|zig")
gen byte plainpp = col == "" & !techpp & !skip
gen byte pir = col == "" & !plain & ustrregexm(nm, "pirou")
gen byte chg = col == "" & !plain & !pir & ustrregexm(nm, "flying|change of lead|tempi|changes every")
gen byte pip = col == "" & !plain & !pir & !chg & ustrregexm(nm, "piaffe|passage")
keep nm col fsline noname gait plain use pir chg pip gaitpp plainpp
tempfile fnames
quietly save `fnames'
restore
merge m:1 nm using `fnames', nogenerate
* a movement that names no gait keeps the gait before it
gen byte ismv = col == ""
sort sheet ismv row
by sheet ismv: replace gait = gait[_n - 1] if ismv & gait == "" & _n > 1
replace gait = "trot" if ismv & gait == ""
by sheet ismv: replace gaitpp = gaitpp[_n - 1] if ismv & gaitpp == "" & _n > 1
replace gaitpp = "trot" if ismv & gaitpp == ""
drop if col == "err"
preserve
bysort sheet (row): keep if _n == 1
keep sheet level year cls judge hk
tempfile finfo
quietly save `finfo'
restore
gen double pts = mark * coef
gen byte miss = missing(mark)
gen byte nline = 1
foreach t in plain pir chg pip {
    gen double cf_`t' = coef * `t'
    gen double p_`t'  = pts * `t'
}
foreach b in gaits imp subm ridermk {
    gen byte n_`b' = col == "`b'" & !missing(mark)
    gen double s_`b' = cond(n_`b' == 1, mark, 0)
}
foreach v in walk trot canter {
    foreach k in plain use {
        gen byte n_`k'_`v' = `k' & gait == "`v'" & !missing(mark)
        gen double s_`k'_`v' = cond(n_`k'_`v' == 1, mark, 0)
    }
    gen byte n_pp_`v' = plainpp & gaitpp == "`v'" & !missing(mark)
    gen double s_pp_`v' = cond(n_pp_`v' == 1, mark, 0)
}
collapse (sum) pts coef nline nmiss=miss cf_* p_* n_* s_* (max) fsline noname, by(sheet)
merge 1:1 sheet using `finfo', nogenerate
gen double jpct = 10 * pts / coef
drop if nmiss > 0 | fsline | noname | nline < 18      // missing marks, freestyles, unnamed lines, partial sheets
keep if inrange(jpct, 30, 95)
egen long cj = group(cls judge), missing
egen byte tagh = tag(cj hk), missing
bysort cj: egen nh = total(tagh)
keep if nh >= 2
foreach b in gaits imp subm ridermk {
    gen double `b' = s_`b' / n_`b' if n_`b' > 0
}
gen byte old = !missing(gaits, imp, subm, ridermk)                              // all four collective marks
gen byte new = !missing(ridermk) & missing(gaits) & missing(imp) & missing(subm)   // rider mark only
keep if old | new
egen double avg4 = rowmean(gaits imp subm ridermk) if old
destring year, replace
gen byte lv = cond(level == "PSG", 1, cond(level == "Int", 2, 3))
foreach v in walk trot canter {
    foreach k in plain use {
        gen double `v'_`k' = s_`k'_`v' / n_`k'_`v' if n_`k'_`v' > 0
    }
    gen double `v'_pp = s_pp_`v' / n_pp_`v' if n_pp_`v' > 0
}
quietly save "$data/part6_fei_sheets.dta", replace

/* ---- 6E FEI: final score (all years) and collective marks (before 2018) ------------- */
drop if missing(walk_plain, trot_plain, canter_plain)
quietly count
local ns = r(N)
egen byte th = tag(hk)
quietly count if th
display as text "FEI sheets " %7.0fc `ns' ", horses " %6.0fc r(N)
display as text "Expect: 19,082 sheets, 2,695 horses"
gaitgroup walk_plain trot_plain canter_plain g
tab g lv
display as text "Expect: all 6s 739, walk 7s 240, trot 7s 157, canter 7s 462"
quietly count if g < 4 & old & year <= 2017
display as text "sheets before 2018 with all four collective marks: " r(N) "   Expect: 746"
tempfile p6e
quietly postfile P6E str8 y byte(g x) double(m se n) using `p6e', replace
forvalues g = 0/3 {
    cmean jpct if g == `g', cluster(hk)
    post P6E ("jpct") (`g') (0) (r(mean)) (r(se)) (r(n))
    cmean avg4 if g == `g' & old & year <= 2017, cluster(hk)
    post P6E ("avg4") (`g') (0) (r(mean)) (r(se)) (r(n))
    forvalues l = 1/3 {
        cmean jpct if g == `g' & lv == `l', cluster(hk)
        post P6E ("jpct") (`g') (`l') (r(mean)) (r(se)) (r(n))
        cmean avg4 if g == `g' & lv == `l' & old & year <= 2017, cluster(hk)
        post P6E ("avg4") (`g') (`l') (r(mean)) (r(se)) (r(n))
    }
}
postclose P6E
quietly save "$data/part6_fei_groups.dta", replace
use `p6e', clear
gen double lo = m - 1.96 * se
gen double hi = m + 1.96 * se
quietly save "$data/part6_fei_means.dta", replace
foreach y in jpct avg4 {
    display as text "FEI `y': column 0 = all three levels, 1 = PSG, 2 = Intermediate, 3 = Grand Prix"
    tabdisp g x if y == "`y'", cell(m) format(%6.2f)
}
display as text "Expect final score, all / PSG / Int / GP"
display as text "   all 6s   58.89 58.84 59.52 58.08"
display as text "   walk 7s  60.58 60.44 61.44 59.45"
display as text "   trot 7s  63.09 63.23 63.62 62.30"
display as text "   canter   61.69 61.66 61.86 61.57"
display as text "Expect average collective mark before 2018, all / PSG / Int / GP"
display as text "   all 6s   6.06 6.03 6.13 6.06"
display as text "   walk 7s  6.25 6.17 6.32 6.46"
display as text "   trot 7s  6.46 6.39 6.52 6.52"
display as text "   canter   6.38 6.37 6.39 6.40"
keep if x > 0
gaitpanel, y(jpct) name(p6_4a) head("Final score (%), all years") xlab(1 "PSG" 2 "Intermediate" 3 "Grand Prix") ylab(58(2)64) xmax(3.2)
gaitpanel, y(avg4) name(p6_4b) head("Average collective mark, before 2018") xlab(1 "PSG" 2 "Intermediate" 3 "Grand Prix") ylab(6 "6.0" 6.2 "6.2" 6.4 "6.4" 6.6 "6.6") xmax(3.2)
graph combine p6_4a p6_4b, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":At every FEI level, 7s on the trot go with the biggest boost.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("When all three gaits get 6s, and when one gait gets 7s and the other two 6s", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("FEI tests had all four collective marks only before 2018. Bands are 95% confidence intervals." "Source: publicly available score sheets from select recognized US shows, 2013-2025.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part6_4_fei.png", replace width(2000)

/* ---- 6F FEI: every movement in the gait (changes, pirouettes, half-passes too) ------- */
use "$data/part6_fei_sheets.dta", clear
drop if missing(walk_use, trot_use, canter_use)
keep if old
gaitgroup walk_use trot_use canter_use g
quietly summarize jpct if g == 0, meanonly
local b0 = r(mean)
forvalues g = 1/3 {
    quietly summarize jpct if g == `g', meanonly
    local d`g' = r(mean) - `b0'
}
display as text "older FEI tests, all movements, points above all 6s: trot " %3.1f `d2' "  canter " %3.1f `d3' "  walk " %3.1f `d1'
display as text "Expect: trot 3.8  canter 3.6  walk 1.5"

/* ---- 6F2 FEI check: passage and piaffe counted as trot (both formats, all years) ----- */
use "$data/part6_fei_sheets.dta", clear
drop if missing(walk_pp, trot_pp, canter_pp)
display as text "FEI sheets with passage and piaffe as trot: " %7.0fc _N "   Expect: 19,082"
gaitgroup walk_pp trot_pp canter_pp g
quietly summarize jpct if g == 0, meanonly
local b0 = r(mean)
display as text "all 6s " %5.2f `b0' "% (n " r(N) ")"
forvalues g = 1/3 {
    quietly summarize jpct if g == `g', meanonly
    display as text "   group `g' (1 walk, 2 trot, 3 canter): " %5.2f r(mean) - `b0' " points above all 6s (n " r(N) ")"
}
display as text "Expect: all 6s 59.21% (n 726); walk +1.73 (n 257), trot +4.66 (n 108), canter +2.42 (n 571)"

/* ---- 6G why 6s on all three gaits is not exactly 60% --------------------------------- */
use "$data/part6_fei_groups.dta", clear
keep if g == 0
gen double sh = cf_plain / coef
quietly summarize sh, meanonly
display as text "FEI, all 6s: plain gait movements are " %4.1f 100 * r(mean) "% of the points.  Expect: 28.6%"
foreach t in chg pir pip {
    quietly summarize p_`t', meanonly
    local a = r(sum)
    quietly summarize cf_`t', meanonly
    local avg_`t' = `a' / r(sum)
}
display as text "average mark: flying changes " %4.2f `avg_chg' ", pirouettes " %4.2f `avg_pir' ", piaffe and passage " %4.2f `avg_pip'
display as text "Expect: 5.63, 5.52, 5.64"
use "$data/part6_sheets.dta", clear
keep if g == 0
gen double sh = 10 * cf_plain / mx
quietly summarize sh, meanonly
display as text "Training-Fourth, all 6s: plain gait movements are " %4.1f 100 * r(mean) "% of the points.  Expect: 51.3%"

/******************************************************************************
  PART 7 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 7  YOU CAN IMPROVE THE CANTER, BUT NOT THE WALK  (sections 7A-7H)
    7A  Sheets, first days, and the drift in marks from year to year
    7B  Same horse and rider: walk, trot and canter marks            (chart 1)
    7C  Same horse and rider: final score and collective marks       (chart 2)
    7D  Pros, amateurs and juniors                                   (charts 3, 4)
    7E  Same level only; same horse with any rider                   (text)
    7F  Who comes back after the first year                          (text)
    7G  Moving up the levels                                         (text)
    7H  Do the best riders improve a horse more?                     (charts 3, 4)
  Gait averages = plain gait movements only, from section 4G (gait_marks_all.dta).
  Drift: judges' marks move a little from year to year. It is measured on horses
  in their first year (same level and judge), base year 2019, and taken out first.
  Years together = whole years since the pair's first show date (4 = four or more).
  Started at Training or First = the LOWEST level on the first show date.
  Marks are compared within the pair, holding level x judge fixed. Ranges are
  clustered by horse (by rider in 7H). This part repeats a long averaging loop many
  times: allow 20 to 40 minutes.
******************************************************************************/
* take group averages out of a list of variables, one group variable after the other, until nothing moves
capture program drop partial7
program define partial7
    syntax varlist(numeric), Absorb(varlist)
    capture drop _d_*
    quietly {
        foreach v of local varlist {
            gen double _d_`v' = `v'
        }
        forvalues it = 1/100 {
            local ch 0
            foreach f of local absorb {
                sort `f'
                foreach v of local varlist {
                    by `f': gen double _m7 = sum(_d_`v')
                    by `f': replace _m7 = _m7[_N] / _N
                    replace _d_`v' = _d_`v' - _m7
                    summarize _m7, meanonly
                    local ch = max(`ch', abs(r(min)), abs(r(max)))
                    drop _m7
                }
            }
            if `ch' < 1e-8 continue, break
        }
    }
end
* change by year since the start (data in memory = the sample). Posts one row per outcome and year.
capture program drop years7
program define years7
    syntax varlist(numeric), SPEC(string) TIME(varname) Absorb(varlist) HANDLE(string)
    capture drop y1 y2 y3 y4
    forvalues j = 1/3 {
        gen byte y`j' = floor(`time') == `j'
    }
    gen byte y4 = `time' >= 4
    partial7 `varlist' y1 y2 y3 y4, absorb(`absorb')
    foreach v of local varlist {
        quietly regress _d_`v' _d_y1 _d_y2 _d_y3 _d_y4, noconstant vce(cluster hid)
        forvalues j = 1/4 {
            post `handle' ("`spec'") ("`v'") (`j') (_b[_d_y`j']) (_se[_d_y`j'])
        }
        display as text %-10s "`v'" "  1 yr " %6.3f _b[_d_y1] "  2 yrs " %6.3f _b[_d_y2] "  3 yrs " %6.3f _b[_d_y3] "  4+ yrs " %6.3f _b[_d_y4] "  (se " %5.3f _se[_d_y4] ")"
    }
    drop _d_* y1 y2 y3 y4
end
* one regression for all riders, separate years for each rider group (grp7: 3, 2, 1; 0 = everyone else), clustered by rider
capture program drop group7
program define group7
    syntax namelist, SPEC(string) N3(string) N2(string) N1(string) HANDLE(string)
    local xs ""
    foreach g in 3 2 1 0 {
        gen byte g`g'1 = grp7 == `g' & floor(tp) == 1
        gen byte g`g'2 = grp7 == `g' & floor(tp) == 2
        gen byte g`g'3 = grp7 == `g' & tp >= 3
        local xs `xs' g`g'1 g`g'2 g`g'3
    }
    local ys ""
    foreach y of local namelist {
        local ys `ys' `y'_a
    }
    partial7 `ys' `xs', absorb(pid lj)
    local dx ""
    foreach x of local xs {
        local dx `dx' _d_`x'
    }
    foreach y of local namelist {
        quietly regress _d_`y'_a `dx', noconstant vce(cluster rid)
        foreach g in 3 2 1 {
            display as text "`y', `n`g'': 1 yr " %6.3f _b[_d_g`g'1] "  2 yrs " %6.3f _b[_d_g`g'2] "  3+ yrs " %6.3f _b[_d_g`g'3] "  (se " %5.3f _se[_d_g`g'3] ")"
            post `handle' ("`spec'") ("`y'") (`g'3) (_b[_d_g`g'3]) (_se[_d_g`g'3])
        }
        foreach g in 2 1 {
            quietly lincom _d_g33 - _d_g`g'3
            display as text "`y', 3+ yrs, `n3' minus `n`g'': " %6.3f r(estimate) "  (se " %5.3f r(se) ")"
        }
    }
    drop _d_* `xs'
end
* the same for the final score only, with the last year open-ended (top)
capture program drop score7
program define score7
    syntax varname, TOP(integer) Absorb(varlist) CLuster(varname)
    local xs ""
    local last = `top' - 1
    forvalues j = 1/`last' {
        gen byte y`j' = floor(`varlist') == `j'
        local xs `xs' y`j'
    }
    gen byte y`top' = `varlist' >= `top'
    local xs `xs' y`top'
    partial7 jpct_a `xs', absorb(`absorb')
    local dx ""
    foreach x of local xs {
        local dx `dx' _d_`x'
    }
    quietly regress _d_jpct_a `dx', noconstant vce(cluster `cluster')
    foreach x of local xs {
        display as text "    final score, `x': " %6.3f _b[_d_`x'] "  (se " %5.3f _se[_d_`x'] ")"
    }
    drop _d_* `xs'
end
* sheets, horses, and horses seen j or more years later
capture program drop count7
program define count7
    args time
    quietly count
    local n = r(N)
    tempvar t
    quietly egen byte `t' = tag(hid)
    quietly count if `t'
    local h = r(N)
    drop `t'
    forvalues j = 1/4 {
        quietly egen byte `t' = tag(hid) if `time' >= `j'
        quietly count if `t' == 1
        local h`j' = r(N)
        drop `t'
    }
    display as text "sheets " %9.0fc `n' "  horses " %7.0fc `h' "  seen 1+ years later " %6.0fc `h1' ", 2+ " %6.0fc `h2' ", 3+ " %6.0fc `h3' ", 4+ " %6.0fc `h4'
end

/* ---- 7A sheets, first days, drift ------------------------------------------------ */
use "$data/gait_marks_all.dta", clear
quietly merge 1:1 sheet using "$data/sheets_breeds.dta", keep(master match) keepusing(status) nogenerate
drop if missing(date)
count
display as text "Expect: 197,711 sheets with a walk, trot and canter average"
gen int yr = year(date)
egen long hid = group(hk)
egen long pid = group(hk rk)                       // missing if the horse or rider name is blank
egen long lj  = group(lvl judge), missing
egen long jid = group(judge), missing
bysort hid (date lvl): gen byte l0 = lvl[1]        // lowest level on the horse's first day
by hid: gen double t = (date - date[1]) / 365.25
* drift by calendar year: horses in their first year, same level and judge, base year 2019
quietly count if yr == 2019 & t < 1
assert r(N) > 200
quietly levelsof yr if yr != 2019, local(yrs)
local cy ""
foreach y of local yrs {
    quietly count if yr == `y' & t < 1
    assert r(N) > 200
    gen byte c`y' = yr == `y'
    local cy `cy' c`y'
}
foreach set in "walk trot canter" "gaits imp subm ridermk avg4 jpct" {
    preserve
    quietly keep if t < 1
    foreach v of local set {
        quietly drop if missing(`v')
    }
    partial7 `set' `cy', absorb(lj)
    local dcy ""
    foreach y of local yrs {
        local dcy `dcy' _d_c`y'
    }
    foreach v of local set {
        quietly regress _d_`v' `dcy', noconstant
        foreach y of local yrs {
            assert _se[_d_c`y'] > 0                // every year but 2019 must be estimated
            local dr_`v'_`y' = _b[_d_c`y']
        }
    }
    restore
    foreach v of local set {
        gen double `v'_a = `v'
        foreach y of local yrs {
            quietly replace `v'_a = `v' - `dr_`v'_`y'' if yr == `y'
        }
    }
}
drop c20*
foreach v in walk trot canter {
    display as text "drift vs 2019, `v': 2013 " %6.3f `dr_`v'_2013' "  2026 " %6.3f `dr_`v'_2026'
}
display as text "Expect walk:   -0.049  -0.027"
display as text "Expect trot:   -0.127  -0.026"
display as text "Expect canter: -0.023  -0.011"
bysort pid (date lvl): gen byte p0 = lvl[1] if !missing(pid)
by pid: gen double tp = (date - date[1]) / 365.25 if !missing(pid)
quietly compress
quietly save "$data/part7_sheets.dta", replace
tempfile p7
quietly postfile P7 str2 spec str12 y byte yr double(b se) using `p7', replace

/* ---- 7B same horse and rider: the three gaits (chart 1) ----------------------------- */
use "$data/part7_sheets.dta", clear
keep if !missing(pid) & p0 <= 2
count7 tp
display as text "Expect: sheets 150,134, horses 14,565, 1+ 5,015, 2+ 3,149, 3+ 1,931, 4+ 1,182"
years7 walk_a trot_a canter_a, spec(m) time(tp) absorb(pid lj) handle(P7)
display as text "Expect walk:   0.009  -0.009  -0.017  -0.034  (se 0.012)"
display as text "Expect trot:   0.028  0.052  0.074  0.065  (se 0.011)"
display as text "Expect canter: 0.080  0.099  0.127  0.143  (se 0.014)"

/* ---- 7C same horse and rider: final score and collective marks (chart 2) ------------- */
use "$data/part7_sheets.dta", clear
keep if !missing(pid) & p0 <= 2 & !missing(gaits, imp, subm, ridermk)
count7 tp
display as text "Expect: sheets 148,786, horses 14,550, 1+ 5,009, 2+ 3,144, 3+ 1,925, 4+ 1,180"
years7 jpct_a avg4_a gaits_a imp_a subm_a ridermk_a, spec(k) time(tp) absorb(pid lj) handle(P7)
display as text "Expect final score: 0.371  0.477  0.595  0.492  (se 0.092)"
display as text "Expect average:     0.021  0.022  0.029  0.015  (se 0.009)"
display as text "Expect gaits:       -0.010  -0.030  -0.033  -0.054  (se 0.008)"
display as text "Expect impulsion:   0.011  0.001  0.010  -0.022  (se 0.010)"
display as text "Expect submission:  0.054  0.082  0.094  0.102  (se 0.014)"
display as text "Expect rider:       0.030  0.034  0.043  0.034  (se 0.010)"

/* ---- 7D pros, amateurs and juniors (charts 3 and 4) ------------------------------------
   A pair is Open, AA or JR if every sheet with a known status says so. One regression for all. */
use "$data/part7_sheets.dta", clear
keep if !missing(pid) & p0 <= 2
gen byte st = cond(status == "Open", 3, cond(status == "AA", 2, cond(status == "JR", 1, .)))
bysort pid: egen byte smin = min(st)
by pid: egen byte smax = max(st)
gen byte grp7 = cond(smin == smax & !missing(smin), smin, 0)
egen long rid = group(rk)
quietly save "$data/part7_types.dta", replace
foreach g in 3 2 1 {
    quietly egen byte h1 = tag(hid) if grp7 == `g'
    quietly count if h1 == 1
    local a = r(N)
    quietly egen byte h3 = tag(hid) if grp7 == `g' & tp >= 3
    quietly count if h3 == 1
    display as text cond(`g' == 3, "pros", cond(`g' == 2, "amateurs", "juniors")) ": horses " %6.0fc `a' ", 3+ years " %5.0fc r(N)
    drop h1 h3
}
display as text "Expect: pros 3,785 and 396, amateurs 2,897 and 610, juniors 1,110 and 107"
group7 walk trot canter, spec(r) n3(pros) n2(amateurs) n1(juniors) handle(P7)
display as text "Expect walk, pros: 0.012  -0.026  -0.059  (se 0.019)"
display as text "Expect walk, amateurs: 0.001  -0.023  -0.035  (se 0.015)"
display as text "Expect walk, juniors: 0.032  0.022  0.015  (se 0.031)"
display as text "Expect trot, pros: 0.025  0.052  0.058  (se 0.018)"
display as text "Expect trot, amateurs: 0.027  0.036  0.069  (se 0.014)"
display as text "Expect trot, juniors: 0.067  0.131  0.147  (se 0.030)"
display as text "Expect canter, pros: 0.095  0.126  0.138  (se 0.022)"
display as text "Expect canter, amateurs: 0.049  0.048  0.103  (se 0.017)"
display as text "Expect canter, juniors: 0.138  0.230  0.268  (se 0.038)"
use "$data/part7_types.dta", clear
keep if !missing(gaits, imp, subm, ridermk)
group7 jpct, spec(rs) n3(pros) n2(amateurs) n1(juniors) handle(P7)
display as text "Expect final score, pros: 0.465  0.590  0.533  (se 0.141)"
display as text "Expect final score, amateurs: 0.259  0.190  0.468  (se 0.117)"
display as text "Expect final score, juniors: 0.727  1.303  1.305  (se 0.243)"
display as text "Expect final score, pros minus amateurs 0.064 (se 0.174), pros minus juniors -0.772 (se 0.277)"

/* ---- 7E the pair at the same level only; the same horse with any rider ---------------- */
use "$data/part7_sheets.dta", clear
keep if !missing(pid)
egen long plid = group(pid lvl)
bysort plid (date): gen double tpl = (date - date[1]) / 365.25
count7 tpl
display as text "Expect: sheets 197,707, horses 20,009, 1+ 4,365, 2+ 1,904, 3+ 865, 4+ 431"
years7 walk_a trot_a canter_a, spec(l) time(tpl) absorb(plid jid) handle(P7)
display as text "Expect same level, walk:   -0.004  -0.001  -0.016  -0.026"
display as text "Expect same level, trot:   0.039  0.064  0.082  0.074"
display as text "Expect same level, canter: 0.075  0.096  0.123  0.115"
use "$data/part7_sheets.dta", clear
keep if l0 <= 2
count7 t
display as text "Expect: sheets 149,077, horses 13,876, 1+ 5,869, 2+ 4,250, 3+ 3,071, 4+ 2,202"
years7 walk_a trot_a canter_a, spec(h) time(t) absorb(hid lj) handle(P7)
display as text "Expect any rider, walk:   -0.013  -0.036  -0.070  -0.099"
display as text "Expect any rider, trot:   -0.009  -0.024  -0.022  -0.051"
display as text "Expect any rider, canter: 0.030  0.027  0.017  0.005"

/* ---- 7F who comes back after the first year ------------------------------------------- */
use "$data/part7_sheets.dta", clear
bysort hid: egen double tmax = max(t)
keep if t < 1 & l0 <= 2
collapse (mean) walk trot canter (count) n = lvl (min) y0 = yr (first) tmax, by(hid)
keep if n >= 2 & y0 <= 2024
gen byte back = 100 * (tmax >= 1)
count
display as text "Expect: 10,437 horses with 2+ sheets in a first year that began by 2024"
foreach v in walk trot canter {
    quietly summarize back if `v' < 5.5, meanonly
    local lo = r(mean)
    quietly summarize back if `v' >= 7 & !missing(`v'), meanonly
    display as text "back a year or more later, first-year `v' below 5.5: " %4.1f `lo' "%   7 or higher: " %4.1f r(mean) "%"
}
display as text "Expect walk 30.7 and 56.0, trot 32.3 and 57.8, canter 35.3 and 55.8"

/* ---- 7G moving up the levels: how many pairs, and the final score NOT adjusted for level -- */
use "$data/part7_sheets.dta", clear
keep if !missing(pid) & p0 <= 2 & tp >= 4
collapse (max) mlvl = lvl (first) p0, by(pid)
gen byte up = 100 * (mlvl > p0)
quietly summarize up, meanonly
display as text "pairs seen four or more years: " %6.0fc r(N) ", moved up: " %4.1f r(mean) "%.  Expect: 1,214, 95.5%"
use "$data/part7_sheets.dta", clear
keep if !missing(pid) & p0 <= 2 & !missing(gaits, imp, subm, ridermk)
score7 tp, top(4) absorb(pid jid) cluster(hid)
display as text "Expect, not adjusted for level: -1.156  -1.938  -2.444  -3.129  (se 0.090)"

/* ---- 7H do the best riders improve a horse more? -------------------------------------------
   Riders are ranked by their OTHER horses: final score against the average sheet at the same
   level and judge, averaged per horse (3+ sheets), then over three or more other horses. ---- */
use "$data/part7_sheets.dta", clear
egen long rid = group(rk)
bysort lj: egen double ljm = mean(jpct)
gen double r = jpct - ljm
drop ljm
quietly save "$data/part7_riders.dta", replace
keep if !missing(pid)
collapse (mean) own = r (count) nown = r (first) rid, by(pid)
keep if nown >= 3
bysort rid: egen double tot = total(own)
by rid: gen long nh = _N
tempfile own7 rid7
preserve
keep pid own
quietly save `own7'
restore
by rid: keep if _n == 1
keep rid tot nh
quietly save `rid7'
use "$data/part7_riders.dta", clear
keep if !missing(pid) & p0 <= 2 & !missing(gaits, imp, subm, ridermk)
merge m:1 pid using `own7', keep(master match) nogenerate
merge m:1 rid using `rid7', keep(master match) nogenerate
replace nh = 0 if missing(nh)
gen long nother = nh - !missing(own)
keep if nother >= 3
gen double qual = (tot - cond(missing(own), 0, own)) / nother
bysort rid: egen double rq = mean(qual)
by rid: gen byte r1 = _n == 1
qlin rq if r1, p(0.25)
local lo = r(q)
qlin rq if r1, p(0.75)
local hi = r(q)
gen byte grp7 = cond(rq >= `hi', 3, cond(rq <= `lo', 1, 2))
quietly count if r1
local nr = r(N)
quietly egen byte h1 = tag(hid)
quietly count if h1
display as text "riders " %5.0fc `nr' ", horses " %6.0fc r(N) ", cut points " %5.2f `lo' " and " %5.2f `hi'
display as text "Expect: riders 907, horses 3,470, cut points -0.50 and 3.32"
gen double moved = lvl - p0
foreach g in 3 2 1 {
    quietly summarize r if grp7 == `g' & tp < 1, meanonly
    local a = r(mean)
    quietly summarize moved if grp7 == `g' & tp >= 3, meanonly
    display as text cond(`g' == 3, "best quarter", cond(`g' == 2, "middle half", "bottom quarter")) ": first year vs average " %5.2f `a' ", levels moved up by year 3+ " %4.2f r(mean)
}
display as text "Expect: best 5.32 and 3.03, middle 1.96 and 2.54, bottom -1.88 and 1.89"
* change over the years, one regression for everybody: the same level x judge yardstick for all riders
keep sheet grp7
tempfile grp
quietly save `grp'
use "$data/part7_sheets.dta", clear
keep if !missing(pid) & p0 <= 2 & !missing(gaits, imp, subm, ridermk)
merge 1:1 sheet using `grp', keep(master match) nogenerate
replace grp7 = 0 if missing(grp7)                  // 0 = rider not ranked (fewer than three other horses)
egen long rid = group(rk)
group7 jpct canter trot walk, spec(g) n3(best) n2(middle) n1(bottom) handle(P7)
display as text "Expect final score, best: 0.667  1.054  1.154  (se 0.229)"
display as text "Expect final score, middle: 0.452  0.800  0.569  (se 0.158)"
display as text "Expect final score, bottom: 0.371  0.435  0.554  (se 0.340)"
display as text "Expect canter, best: 0.104  0.162  0.157  (se 0.037)"
display as text "Expect canter, middle: 0.090  0.113  0.145  (se 0.025)"
display as text "Expect canter, bottom: 0.102  0.136  0.153  (se 0.059)"
display as text "Expect final score, best minus middle 0.585 (se 0.270), best minus bottom 0.600 (se 0.406)"
display as text "Expect canter, best minus middle 0.012 (se 0.043), best minus bottom 0.004 (se 0.069)"
display as text "Expect trot, best: 0.052  0.132  0.130  (se 0.029)"
display as text "Expect trot, middle: 0.034  0.064  0.076  (se 0.021)"
display as text "Expect trot, bottom: 0.032  0.047  0.083  (se 0.039)"
display as text "Expect walk, best: 0.017  -0.028  -0.070  (se 0.036)"
display as text "Expect walk, middle: 0.021  0.037  -0.020  (se 0.022)"
display as text "Expect walk, bottom: 0.027  -0.014  -0.023  (se 0.034)"
* does it repeat? change of each horse (later years minus first year), two horses of the same rider
use "$data/part7_sheets.dta", clear
keep if !missing(pid) & p0 <= 2 & !missing(gaits, imp, subm, ridermk)
egen long rid = group(rk)
bysort lj: egen double ljm = mean(jpct_a)
gen double e = jpct_a - ljm
gen byte later = tp >= 1
collapse (mean) e (count) n = lvl (first) rid, by(pid later)
reshape wide e n, i(pid rid) j(later)
keep if n0 >= 3 & n1 >= 3 & !missing(n0, n1)
gen double d = e1 - e0
quietly summarize d, meanonly
quietly replace d = d - r(mean)
bysort rid: keep if _N >= 2
quietly summarize d
local v = r(Var)
local nh = r(N)
gen double d2 = d^2
collapse (sum) d d2 (count) n = d2, by(rid)
gen double cross = (d^2 - d2) / 2
gen double pairs = n * (n - 1) / 2
quietly summarize cross, meanonly
local c = r(sum)
quietly summarize pairs, meanonly
display as text "riders " _N ", horses " `nh' ", correlation between two horses of one rider " %5.2f (`c' / r(sum)) / `v'
display as text "Expect: riders 449, horses 1,067, correlation 0.05"

postclose P7

/* ---- charts -------------------------------------------------------------------- */
use `p7', clear
quietly replace y = subinstr(y, "_a", "", 1)
quietly save "$data/part7_years.dta", replace
keep if inlist(spec, "m", "k")
quietly expand 2 if yr == 1, gen(z)                // the starting point: zero in the first year
quietly replace b  = 0 if z
quietly replace se = 0 if z
quietly replace yr = 0 if z
gen double lo = b - 1.96 * se
gen double hi = b + 1.96 * se
sort spec y yr
foreach v in walk trot canter gaits imp subm ridermk jpct {
    quietly summarize b if y == "`v'" & yr == 4, meanonly
    local f = cond("`v'" == "jpct", "%3.1f", "%4.2f")
    local e_`v' = r(mean)
    local s_`v' = cond(r(mean) >= 0, "+", "-") + string(abs(r(mean)), "`f'")
}
twoway (rarea lo hi yr if y == "canter", color("$RUST%22") lwidth(none)) (connected b yr if y == "canter", lcolor("$RUST") mcolor("$RUST") lwidth(medthick)) ///
       (rarea lo hi yr if y == "trot", color("$GREEN%22") lwidth(none)) (connected b yr if y == "trot", lcolor("$GREEN") mcolor("$GREEN") lwidth(medthick)) ///
       (rarea lo hi yr if y == "walk", color("$GOLD%30") lwidth(none)) (connected b yr if y == "walk", lcolor("$GOLD") mcolor("$GOLD") lwidth(medthick)), ///
    title(`"{fontface "Lora":You can improve the canter, but not the walk.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Change in average marks on each gait, same horse and rider, since their first year together", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Adjusted for level, judge and year. Bands are 95% confidence intervals." "Source: publicly available score sheets from select recognized US shows, 2013-2026.", size(vsmall) color("$GREY") pos(7)) ///
    text(`e_canter' 4.08 "Canter `s_canter'", placement(e) color("$RUST") size(small)) text(`e_trot' 4.08 "Trot `s_trot'", placement(e) color("$GREEN") size(small)) ///
    text(`e_walk' 4.08 "Walk `s_walk'", placement(e) color("$INK") size(small)) ///
    yline(0, lcolor("$INK") lwidth(thin)) xscale(range(0 4.8)) xlabel(0 "0" 1 "1" 2 "2" 3 "3" 4 "4+", labcolor("$GREY") noticks nogrid) ///
    ylabel(-0.1 "-0.1" 0 "0" 0.1 "+0.1" 0.2 "+0.2", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
    xtitle("Years since their first year together", color("$GREY")) ytitle("Change in average mark", color("$GREY")) legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part7_1_make_the_canter.png", replace width(2000)
twoway (rarea lo hi yr if y == "jpct", color("$INK%22") lwidth(none)) (connected b yr if y == "jpct", lcolor("$INK") mcolor("$INK") lwidth(medthick)), ///
    subtitle("Final score", size(medium) color("$INK") pos(11) justification(left)) text(`e_jpct' 4.08 "`s_jpct'", placement(e) color("$INK") size(medsmall)) ///
    yline(0, lcolor("$INK") lwidth(thin)) xscale(range(0 4.8)) xlabel(0 "0" 1 "1" 2 "2" 3 "3" 4 "4+", labcolor("$GREY") noticks nogrid) ///
    ylabel(-0.5 "-0.5" 0 "0" 0.5 "+0.5" 1 "+1.0", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
    xtitle("Years since their first year together", color("$GREY")) ytitle("Change in percentage points", color("$GREY")) legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p7_2a, replace) nodraw
twoway (rarea lo hi yr if y == "subm", color("$GREEN%22") lwidth(none)) (connected b yr if y == "subm", lcolor("$GREEN") mcolor("$GREEN") lwidth(medthick)) ///
       (rarea lo hi yr if y == "ridermk", color("$CTX%22") lwidth(none)) (connected b yr if y == "ridermk", lcolor("$CTX") mcolor("$CTX") lwidth(medthick)) ///
       (rarea lo hi yr if y == "imp", color("$CTX%22") lwidth(none)) (connected b yr if y == "imp", lcolor("$CTX") mcolor("$CTX") lwidth(medthick)) ///
       (rarea lo hi yr if y == "gaits", color("$RUST%22") lwidth(none)) (connected b yr if y == "gaits", lcolor("$RUST") mcolor("$RUST") lwidth(medthick)), ///
    subtitle("Collective marks", size(medium) color("$INK") pos(11) justification(left)) ///
    text(`e_subm' 4.08 "Submission `s_subm'", placement(e) color("$GREEN") size(medsmall)) text(`e_ridermk' 4.08 "Rider `s_ridermk'", placement(e) color("$GREY") size(medsmall)) ///
    text(`e_imp' 4.08 "Impulsion `s_imp'", placement(e) color("$GREY") size(medsmall)) text(`e_gaits' 4.08 "Gaits `s_gaits'", placement(e) color("$RUST") size(medsmall)) ///
    yline(0, lcolor("$INK") lwidth(thin)) xscale(range(0 6)) xlabel(0 "0" 1 "1" 2 "2" 3 "3" 4 "4+", labcolor("$GREY") noticks nogrid) ///
    ylabel(-0.1 "-0.1" 0 "0" 0.1 "+0.1" 0.2 "+0.2", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
    xtitle("Years since their first year together", color("$GREY")) ytitle("Change in the mark", color("$GREY")) legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p7_2b, replace) nodraw
graph combine p7_2a p7_2b, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":The submission mark goes up. The gaits mark doesn't.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Change in the final score and collective marks, same horse and rider, since their first year", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Adjusted for level, judge and year. Bands are 95% confidence intervals." "Source: publicly available score sheets from select recognized US shows, 2013-2026.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part7_2_final_score_and_collectives.png", replace width(2000)
* chart 4 in the post: final score by rider
foreach k in g rs {
    use "$data/part7_years.dta", clear
    keep if spec == "`k'" & y == "jpct"
    gen byte row = cond("`k'" == "g", floor(yr / 10), cond(yr == 13, 3, cond(yr == 33, 2, 1)))
    gen double lo = b - 1.96 * se
    gen double hi = b + 1.96 * se
    gen lab = cond(b >= 0, "+", "-") + string(abs(b), "%3.1f")
    local yl = cond("`k'" == "g", `"3 "Best quarter" 2 "Middle half" 1 "Bottom quarter""', `"3 "Juniors" 2 "Pros" 1 "Amateurs""')
    local hd = cond("`k'" == "g", "By how the rider scores on other horses", "By rider type")
    twoway (rspike lo hi row if row == 3, horizontal lcolor("$GREEN") lwidth(thick)) (rspike lo hi row if row < 3, horizontal lcolor("$CTX") lwidth(thick)) ///
           (scatter row b if row == 3, mcolor("$GREEN") msize(large) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(medsmall)) ///
           (scatter row b if row < 3, mcolor("$CTX") msize(large) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(medsmall)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) xline(0, lcolor("$INK") lwidth(thin)) ///
        xlabel(0 "0" 0.5 "+0.5" 1 "+1.0" 1.5 "+1.5" 2 "+2.0", grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(-0.3 2)) ///
        ylabel(`yl', angle(0) labcolor("$GREY") noticks nogrid) yscale(range(0.5 3.6)) ///
        xtitle("Change in percentage points", color("$GREY")) ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p7_3`k', replace) nodraw
}
graph combine p7_3g p7_3rs, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Scores go up the most with juniors and the best riders.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Change in the final score after three or more years, same horse and rider", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Adjusted for level, judge and year. Lines are 95% confidence intervals. Best to bottom: ranked by the rider's scores on their other horses." "Source: publicly available score sheets from select recognized US shows, 2013-2026.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part7_3_by_rider.png", replace width(2000)
* chart 3 in the post: canter, trot and walk by rider
foreach g in canter trot walk {
    use "$data/part7_years.dta", clear
    keep if y == "`g'" & inlist(spec, "g", "r") & inlist(yr, 13, 23, 33)
    gen double row = cond(spec == "g", 3.6 + floor(yr / 10), cond(yr == 13, 3, cond(yr == 33, 2, 1)))
    gen double lo = b - 1.96 * se
    gen double hi = b + 1.96 * se
    gen lab = cond(b >= 0, "+", "-") + string(abs(b), "%4.2f")
    local c = cond("`g'" == "canter", "$RUST", cond("`g'" == "trot", "$GREEN", "$GOLD"))
    local hd = cond("`g'" == "canter", "Canter", cond("`g'" == "trot", "Trot", "Walk"))
    twoway (rspike lo hi row, horizontal lcolor("`c'") lwidth(thick)) ///
           (scatter row b, mcolor("`c'") msize(large) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(medsmall)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) xline(0, lcolor("$INK") lwidth(thin)) ///
        xlabel(-0.1 "-0.1" 0 "0" 0.1 "+0.1" 0.2 "+0.2" 0.3 "+0.3", grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(-0.16 0.37)) ///
        ylabel(6.6 "Best quarter" 5.6 "Middle half" 4.6 "Bottom quarter" 3 "Juniors" 2 "Pros" 1 "Amateurs", angle(0) labcolor("$GREY") noticks nogrid) yscale(range(0.5 7.2)) ///
        xtitle("Change in average mark", color("$GREY")) ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p7_4`g', replace) nodraw
}
graph combine p7_4canter p7_4trot p7_4walk, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":The canter improves the most with every kind of rider.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Change in average marks on each gait after three or more years, same horse and rider", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Adjusted for level, judge and year. Lines are 95% confidence intervals. Best to bottom: ranked by the rider's scores on their other horses." "Source: publicly available score sheets from select recognized US shows, 2013-2026.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part7_4_by_rider_and_gait.png", replace width(2000)

/******************************************************************************
  PART 8 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 8  THE FEI DROPPED THE GAITS MARK. DID BETTER MOVERS LOSE GROUND?  (sections 8A-8G)
    8A  Read the PSG to Grand Prix sheets: US shows and European shows
    8B  How rare are the 8, 9 and 10 movers?                         (text)
    8C  Better and plainer movers with similar movement marks        (text)
    8D  Event study: better minus plainer movers, by year            (chart 2, cover)
    8E  Before and after 2018, each group against its class          (chart 3)
    8F  The same question, checked in other ways                     (chart 4)
    8G  The tests from before 2018, scored four ways                 (chart 1)
  EXTRA RAW DATA: the international results folder dressage_judging_data ($intl):
    1_main_analysis/                rides, classes, shows (.dta)
    2_source_detail/source_europe_show_files/source_rides, source_judge_scores (.dta)
    3_test_sheets_movement_marks/source/source_movement_marks, source_movement_names (.dta)
  In 2018 the FEI tests went from four collective marks to one (no gaits mark).
  Freestyles are found by the class NAME, never by the level column: in the international
  data "Grand Prix for Kur" is the regular test (the level column calls it a freestyle),
  and some Kur to Music classes carry a test level. Rule: the name says Kur, Freestyle,
  To Music or Musical, and the word "for" does not come before it. A ride with a Choreography
  line on its sheet is a freestyle too, whatever its class is called.
  Better mover = gaits mark (against the class, before 2018) above what the horse's movement
  marks predict (one line fitted across the horses), top half. Plainer mover = bottom half.
  Scores are compared with the average of the class. Same horses before (2013-2017) and
  after (2018-2021).
******************************************************************************/
capture confirm file "$intl/1_main_analysis/rides.dta"
if _rc {
    display as error "International data not found. Set global intl to the dressage_judging_data folder."
    exit 601
}
global P8BAND "235 227 214"
* isfs = freestyle, ispara = para class, from the class name
capture program drop p8class
program define p8class
    args v
    tempvar nm bef
    quietly gen `nm' = ustrlower(`v')
    quietly gen byte isfs = ustrregexm(`nm', "^(.*?)(k[uü]r\b|freestyle|to music|musical)")
    quietly gen `bef' = ustrregexs(1) if ustrregexm(`nm', "^(.*?)(k[uü]r\b|freestyle|to music|musical)")
    quietly replace isfs = 0 if ustrregexm(`bef', "\bfor\b")
    quietly gen byte ispara = ustrregexm(`nm', "\bgrade\s*(i{1,3}|iv|v|[1-5])\b|\bpara\b")
end
* resampling: percentile of a column (linear between neighbors), and the before/after table of 8E
capture mata: mata drop p8pct() p8stat() p8boot()
mata:
real scalar p8pct(real colvector x, real scalar p)
{
    real colvector s
    real scalar h, lo, hi
    s  = sort(x, 1)
    h  = (rows(s) - 1) * p + 1
    lo = floor(h)
    hi = min((lo + 1, rows(s)))
    return(s[lo] + (h - lo) * (s[hi] - s[lo]))
}
real rowvector p8stat(real matrix a, real matrix b)
{
    real rowvector ma, mb
    ma = mean(a)
    mb = mean(b)
    return((ma, mb, (ma[2] - ma[1]) - (mb[2] - mb[1])))
}
real matrix p8boot(string scalar pre, string scalar aft, string scalar grp, real scalar reps)
{
    real matrix a, b, B, R
    real rowvector e
    real scalar i, na, nb
    a  = select(st_data(., (pre, aft)), st_data(., grp) :== 1)
    b  = select(st_data(., (pre, aft)), st_data(., grp) :== 0)
    na = rows(a)
    nb = rows(b)
    e  = p8stat(a, b)
    B  = J(reps, 5, .)
    for (i = 1; i <= reps; i++) {
        B[i, .] = p8stat(a[runiformint(na, 1, 1, na), .], b[runiformint(nb, 1, 1, nb), .])
    }
    R = J(5, 3, .)
    for (i = 1; i <= 5; i++) {
        R[i, .] = (e[i], p8pct(B[., i], 0.025), p8pct(B[., i], 0.975))
    }
    return(R)
}
end

/* ---- 8A read the sheets -------------------------------------------------------------
   US: the result_source_a files again, this time PSG, Intermediate and Grand Prix. ------ */
tempfile p8yr p8acc
local first 1
forvalues y = 2013/2026 {
    display as text "reading FEI levels, `y'"
    quietly import delimited using "$ss/result_source_a_movement_scores_all_levels_`y'.csv", ///
        clear varnames(1) encoding("utf-8") stringcols(_all) bindquote(strict) maxquotedrows(unlimited)
    gen long k = _n                                    // order of the lines on the sheet
    quietly keep if inlist(level, "PSG", "Int", "GP")
    gen int yr = `y'
    keep yr k show_id class_id class_name ride_control_id horse ride_total_pct movement coefficient judge?_position judge?_score
    local js ""
    forvalues j = 1/7 {                                // which judge columns this year's file has (checked before any is read)
        capture confirm variable judge`j'_score
        if _rc == 0 local js `js' `j'
    }
    quietly save `p8yr', replace
    foreach j of local js {
        quietly use yr k show_id class_id class_name ride_control_id horse ride_total_pct movement coefficient ///
            judge`j'_position judge`j'_score using `p8yr', clear
        rename (judge`j'_position judge`j'_score) (pos mark_s)
        quietly drop if ustrtrim(mark_s) == ""
        if `first' == 0 quietly append using `p8acc'
        quietly save `p8acc', replace
        local first 0
    }
}
quietly use `p8acc', clear
p8class class_name
quietly drop if isfs | ispara
gen cls   = "h" + string(yr) + "_" + show_id + "_" + class_id
gen ride  = cls + "_" + ride_control_id
gen sheet = ride + "_" + pos if ustrtrim(pos) != ""    // no judge seat: can't tell whose sheet it is
gen hk    = ustrregexra(ustrupper(horse), "[^A-Z0-9]", "")
gen byte ch = ustrregexm(ustrlower(movement), "choreog")
bysort ride: egen byte fs = max(ch)
quietly drop if fs == 1                                // a freestyle whose class name does not say so
drop ch fs
gen double mark  = real(mark_s)
gen double coef  = real(coefficient)
gen double score = real(subinstr(ride_total_pct, "%", "", .))
drop isfs ispara class_name show_id class_id ride_control_id mark_s coefficient ride_total_pct
preserve
bysort ride (k): keep if _n == 1
keep ride cls hk yr score
quietly compress
quietly save "$data/fei_us_rides.dta", replace
restore
quietly drop if sheet == ""
keep sheet ride cls pos horse hk yr k movement coef mark
quietly compress
quietly save "$data/fei_us_marks.dta", replace

* Europe: judges' sheets from national and international shows (PSG to Grand Prix, Young Riders, Juniors)
use "$intl/3_test_sheets_movement_marks/source/source_movement_names.dta", clear
tempfile p8nam p8erd p8cls p8shw
quietly save `p8nam'
use eq_ride_id date section_id test level para horse_id score result_id using "$intl/2_source_detail/source_europe_show_files/source_rides.dta", clear
quietly keep if para == 0 & inlist(level, "grand_prix", "gp_special", "psg", "inter_i", "inter_ii", "inter_a_b", "junior", "young_rider", "gp_16_25")
quietly drop if ustrregexm(ustrlower(test), "k[uü]r|freestyle|music|musik")
gen int yr = real(substr(date, 1, 4))
keep eq_ride_id section_id test horse_id yr score result_id
gen double ride = eq_ride_id
quietly save "$data/fei_eu_tests.dta", replace         // one row per ride: test, class, horse, final score
drop ride score result_id
quietly save `p8erd'
use "$intl/3_test_sheets_movement_marks/source/source_movement_marks.dta", clear
quietly keep if inrange(mark, 0, 10)
quietly merge m:1 eq_ride_id using `p8erd', keep(match) nogenerate
quietly merge m:1 test movement_no using `p8nam', keep(master match) nogenerate
drop test
quietly compress
quietly save "$data/fei_eu_marks.dta", replace

* Europe and the other international shows: every final score, for the same horses
use class_num class_name level using "$intl/1_main_analysis/classes.dta", clear
quietly save `p8cls'
use page_id year using "$intl/1_main_analysis/shows.dta", clear          // this file starts in 2013
quietly save `p8shw'
use result_id page_id class_num score horse_id using "$intl/1_main_analysis/rides.dta", clear
quietly merge m:1 class_num using `p8cls', keep(match) nogenerate
quietly merge m:1 page_id using `p8shw', keep(match) nogenerate
quietly drop if level == "" | ustrregexm(level, "para|young_horse|pony|children")
p8class class_name
quietly keep if !isfs & !ispara & inrange(year, 2013, 2021)
rename (class_num horse_id year) (cls hk yr)
keep result_id cls hk yr score
quietly compress
quietly save "$data/fei_eu_rides.dta", replace

* one row per judge's sheet through 2017: the gaits mark and the average movement mark
foreach d in us eu {
    use "$data/fei_`d'_marks.dta", clear
    if "`d'" == "eu" {
        gen sheet = string(eq_ride_id, "%12.0f") + "_" + position
        rename (section_id horse_id) (cls hk)
    }
    quietly keep if yr <= 2017 & inrange(mark, 0, 10)
    gen mv = ustrlower(movement)
    gen double paces = mark if ustrregexm(mv, "^(paces|gaits|allures)")
    gen double mov   = mark if !ustrregexm(mv, "^(paces|gaits|impulsion|submission|rider|general impression|harmony|allures)")
    collapse (mean) paces mov (first) cls hk yr, by(sheet)
    quietly save "$data/fei_`d'_sheets17.dta", replace
}

/* ---- 8B how rare are the 8, 9 and 10 movers? ------------------------------------------ */
use paces using "$data/fei_us_sheets17.dta", clear
quietly append using "$data/fei_eu_sheets17.dta", keep(paces)
quietly keep if paces >= 1 & !missing(paces)
quietly count
local n = r(N)
foreach c in 8 9 10 {
    quietly count if paces >= `c'
    local n`c' = r(N)
}
display as text "sheets with a gaits mark, 2013-2017: " %6.0fc `n' ".  At 8 or higher: " `n8' " (" %3.1f 100 * `n8' / `n' "%), 9 or higher: " `n9' ", 10: " `n10'
display as text "Expect: 13,565 sheets, 463 (3.4%), 3, 0"

/* ---- 8C better and plainer movers ------------------------------------------------------ */
tempfile p8hs p8es p8ba
quietly postfile P8E str2 place int yr double(b se) using `p8es', replace
quietly postfile P8B str2 place byte(better post) double(b lo hi) using `p8ba', replace
set seed 2018
local allh 0
local all8 0
foreach d in us eu {
    display as text _newline cond("`d'" == "us", "US SHOWS", "EUROPEAN SHOWS")
    use "$data/fei_`d'_sheets17.dta", clear
    quietly drop if missing(paces, mov) | hk == ""
    foreach v in paces mov {
        bysort cls: egen double m_`v' = mean(`v')
        gen double `v'_r = `v' - m_`v'
    }
    collapse (mean) paces paces_r mov_r, by(hk)
    quietly save `p8hs', replace
    use "$data/fei_`d'_rides.dta", clear
    quietly keep if inrange(score, 50, 90) & inrange(yr, 2013, 2021)
    bysort cls: egen double mcls = mean(score)
    gen double rel = score - mcls
    quietly drop if hk == ""
    quietly merge m:1 hk using `p8hs', keep(match) nogenerate
    gen byte post = yr >= 2018
    bysort hk: egen byte p0 = min(post)
    by hk: egen byte p1 = max(post)
    quietly keep if p0 == 0 & p1 == 1                  // showed on both sides of 2018
    egen long hid = group(hk)
    bysort hid (yr): gen byte one = _n == 1
    quietly regress paces_r mov_r if one
    quietly predict double sur, residuals
    qlin sur if one, p(0.5)
    gen byte better = sur >= r(q)
    quietly count if one
    local nh_`d' = r(N)
    local allh = `allh' + r(N)
    quietly count if one & paces >= 8
    local all8 = `all8' + r(N)
    quietly count if one & better
    display as text "horses " `nh_`d'' " (better movers " r(N) "), rides " %6.0fc _N
    if "`d'" == "us" display as text "Expect: 560 horses (280), 5,327 rides"
    if "`d'" == "eu" display as text "Expect: 314 horses (157), 8,669 rides"
    foreach g in 1 0 {
        quietly summarize paces if one & better == `g', meanonly
        local a = r(mean)
        quietly summarize mov_r if one & better == `g', meanonly
        display as text cond(`g', "better", "plainer") " movers: average gaits mark " %4.2f `a' ", movement marks vs the class " %5.2f r(mean)
    }
    if "`d'" == "us" display as text "Expect: better 7.05 and +0.01, plainer 6.74 and +0.04"
    if "`d'" == "eu" display as text "Expect: better 7.13 and +0.02, plainer 6.81 and +0.01"

    /* -- 8D event study: horse fixed effects, 2017 is the base year, clustered by horse -- */
    local xs ""
    local ys ""
    forvalues y = 2013/2021 {
        quietly count if yr == `y' & better
        assert r(N) > 0
        if `y' != 2017 {
            gen byte y`y' = yr == `y'
            gen byte b`y' = better * y`y'
            local ys `ys' y`y'
            local xs `xs' y`y' b`y'
        }
    }
    capture confirm variable b2017
    assert _rc != 0                                    // the base year is left out by hand
    quietly xtset hid
    quietly xtreg rel `xs', fe vce(cluster hid)
    forvalues y = 2013/2021 {
        if `y' == 2017 {
            post P8E ("`d'") (`y') (0) (0)
        }
        else {
            assert _se[b`y'] > 0 & _se[y`y'] > 0       // no other year may drop out
            post P8E ("`d'") (`y') (_b[b`y']) (_se[b`y'])
            display as text "    better minus plainer, `y' vs 2017: " %5.2f _b[b`y'] "  (se " %4.2f _se[b`y'] ")"
        }
    }
    if "`d'" == "us" {
        display as text "Expect: -0.47 (1.17), +0.02 (0.98), -0.47 (0.60), -0.39 (0.40),"
        display as text "        +0.25 (0.28), +0.09 (0.34), +0.95 (0.47), +0.82 (0.57)"
    }
    if "`d'" == "eu" {
        display as text "Expect: +0.35 (0.46), -0.00 (0.40), +0.15 (0.30), -0.41 (0.31),"
        display as text "        +0.20 (0.26), +0.14 (0.30), +0.15 (0.44), +0.52 (0.45)"
    }
    gen byte bpost = better * post
    quietly xtreg rel bpost `ys', fe vce(cluster hid)
    display as text "after vs before 2018: " %5.2f _b[bpost] "  (se " %4.2f _se[bpost] ", 95% " %5.2f _b[bpost] - 1.96 * _se[bpost] " to " %5.2f _b[bpost] + 1.96 * _se[bpost] ")"
    if "`d'" == "us" display as text "Expect: +0.53 (se 0.28, 95% -0.02 to +1.08)"
    if "`d'" == "eu" display as text "Expect: +0.26 (se 0.20, 95% -0.14 to +0.66)"

    /* -- 8E before and after: every horse counts once; ranges by resampling horses ------- */
    collapse (mean) rel (first) better, by(hid post)
    quietly reshape wide rel, i(hid better) j(post)
    mata: st_matrix("P8R", p8boot("rel0", "rel1", "better", 2000))
    post P8B ("`d'") (1) (0) (P8R[1,1]) (P8R[1,2]) (P8R[1,3])
    post P8B ("`d'") (1) (1) (P8R[2,1]) (P8R[2,2]) (P8R[2,3])
    post P8B ("`d'") (0) (0) (P8R[3,1]) (P8R[3,2]) (P8R[3,3])
    post P8B ("`d'") (0) (1) (P8R[4,1]) (P8R[4,2]) (P8R[4,3])
    display as text "score vs class, before and after: better " %5.2f P8R[1,1] " to " %5.2f P8R[2,1] ", plainer " %5.2f P8R[3,1] " to " %5.2f P8R[4,1]
    display as text "change in the gap: " %5.2f P8R[5,1] "  (95% " %5.2f P8R[5,2] " to " %5.2f P8R[5,3] ")"
    if "`d'" == "us" {
        display as text "Expect: better +0.30 to -0.40, plainer +0.36 to -0.57"
        display as text "Expect: +0.24 (95% about -0.28 to +0.75; the range moves a little with the random draws)"
    }
    if "`d'" == "eu" {
        display as text "Expect: better +0.36 to +0.28, plainer +0.29 to -0.15"
        display as text "Expect: +0.36 (95% about -0.05 to +0.77; the range moves a little with the random draws)"
    }
}
postclose P8E
postclose P8B
display as text _newline "horses followed: " `allh' ", averaging 8 or higher on gaits: " `all8' ".  Expect: 874 and 6"

/* ---- charts ------------------------------------------------------------------------------ */
use `p8es', clear
gen double lo = b - 1.96 * se
gen double hi = b + 1.96 * se
sort place yr
quietly save "$data/part8_event_study.dta", replace
foreach d in us eu {
    use "$data/part8_event_study.dta", clear
    quietly keep if place == "`d'"
    quietly gen double sx = cond(_n == 1, 2017.5, cond(_n == 2, 2021.5, .))
    quietly gen double s1 = -3 if _n <= 2
    quietly gen double s2 = 3.4 if _n <= 2
    local hd = cond("`d'" == "us", "US shows (`nh_us' horses)", "European shows (`nh_eu' horses)")
    local yt = cond("`d'" == "us", "Points vs 2017", " ")
    twoway (rarea s1 s2 sx, color("$P8BAND") lwidth(none)) (rspike lo hi yr, lcolor("$GREEN%60") lwidth(medthick)) ///
           (connected b yr, lcolor("$GREEN") mcolor("$GREEN") lwidth(medthick) msize(medlarge)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) yline(0, lcolor("$INK") lwidth(thin)) ///
        text(3.1 2017.6 "No gaits mark", placement(e) color("$GREY") size(small)) ///
        text(3.1 2012.7 "Better movers further ahead", placement(e) color("$GREEN") size(small)) ///
        text(-2.8 2012.7 "Better movers fall back", placement(e) color("$RUST") size(small)) ///
        xscale(range(2012.6 2021.5)) xlabel(2013(2)2021, labcolor("$GREY") noticks nogrid) yscale(range(-3 3.4)) ///
        ylabel(-2 "-2" -1 "-1" 0 "0" 1 "+1" 2 "+2", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
        xtitle("Show year", color("$GREY")) ytitle("`yt'", color("$GREY")) legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p8_1`d', replace) nodraw
}
graph combine p8_1us p8_1eu, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":No sign that better movers fell behind}"' `"{fontface "Lora":after the gaits mark was dropped.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Gap in final score between better and plainer movers with similar movement marks, vs 2017", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Same horses throughout, PSG to Grand Prix. Horse fixed effects; vertical lines are 95% confidence intervals, clustered by horse." "Source: publicly available score sheets and results from select US shows and European shows, 2013-2021.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part8_2_event_study.png", replace width(2000)

use `p8ba', clear
gen double x  = post + cond(better, -0.03, 0.03)
sort place post better
by place post: gen double gap = b - b[3 - _n]          // distance to the other group, to keep the labels apart
gen double ly = b + sign(gap) * max(0, 0.2 - abs(gap)) / 2
gen double lx = cond(post, 1.06, -0.06)
gen lab = cond(b >= 0, "+", "-") + string(abs(b), "%3.1f")
sort place better post
quietly save "$data/part8_before_after.dta", replace
foreach d in us eu {
    use "$data/part8_before_after.dta", clear
    quietly keep if place == "`d'"
    local hd = cond("`d'" == "us", "US shows (`nh_us' horses)", "European shows (`nh_eu' horses)")
    local yt = cond("`d'" == "us", "Final score vs class average (points)", " ")
    twoway (rspike lo hi x if better, lcolor("$GREEN%60") lwidth(medthick)) (rspike lo hi x if !better, lcolor("$RUST%60") lwidth(medthick)) ///
           (connected b x if better, lcolor("$GREEN") mcolor("$GREEN") lwidth(thick) msize(large)) ///
           (connected b x if !better, lcolor("$RUST") mcolor("$RUST") lwidth(thick) msize(large)) ///
           (scatter ly lx if better & !post, msymbol(none) mlabel(lab) mlabpos(9) mlabcolor("$GREEN") mlabsize(medium)) ///
           (scatter ly lx if better & post, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$GREEN") mlabsize(medium)) ///
           (scatter ly lx if !better & !post, msymbol(none) mlabel(lab) mlabpos(9) mlabcolor("$RUST") mlabsize(medium)) ///
           (scatter ly lx if !better & post, msymbol(none) mlabel(lab) mlabpos(3) mlabcolor("$RUST") mlabsize(medium)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) yline(0, lcolor("$INK") lwidth(thin)) ///
        xscale(range(-0.4 1.4)) xlabel(0 `""Before" "(with the gaits mark)""' 1 `""After" "(without it)""', labcolor("$GREY") noticks nogrid) ///
        yscale(range(-1.2 1.2)) ylabel(-1 "-1" -0.5 "-0.5" 0 "0" 0.5 "+0.5" 1 "+1", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
        xtitle("") ytitle("`yt'", color("$GREY")) legend(order(3 "Better movers" 4 "Plainer movers") rows(1) pos(6) region(lstyle(none) color("$BG")) color("$GREY")) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p8_2`d', replace) nodraw
}
graph combine p8_2us p8_2eu, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Better movers kept pace with plainer movers}"' `"{fontface "Lora":after the gaits mark was gone.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Horses with similar movement marks before 2018, split by their gaits mark", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("PSG to Grand Prix. Each horse counts once and showed before (2013-17) and after (2018-21). Lines are 95% confidence intervals." "Source: publicly available score sheets and results from select US shows and European shows, 2013-2021.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part8_3_before_after.png", replace width(2000)

/* ---- 8F the same question, checked in other ways ------------------------------------------
   Groups picked on 2013-2016 only, with 2017 (never used to pick them) as the only "before" year;
   the gaits mark as a scale instead of two groups (per 0.3 of a mark, about the distance between the groups);
   the movement marks alone as the outcome (average mark x 10, no collective mark in it);
   and only rides scored on a new one-mark sheet after 2018. -------------------------------- */
* p8prep: rides in memory (cls hk yr + outcome) -> better, sur3, post for horses seen on both sides of 2018
capture program drop p8prep
program define p8prep
    args yv horses first
    bysort cls: egen double mcls = mean(`yv')
    gen double rel = `yv' - mcls
    quietly drop if hk == "" | yr < `first' | yr > 2021
    quietly merge m:1 hk using "`horses'", keep(match) nogenerate
    gen byte post = yr >= 2018
    bysort hk: egen byte p0 = min(post)
    by hk: egen byte p1 = max(post)
    quietly keep if p0 == 0 & p1 == 1
    egen long hid = group(hk)
    bysort hid (yr): gen byte one = _n == 1
    quietly regress paces_r mov_r if one
    quietly predict double sur, residuals
    qlin sur if one, p(0.5)
    gen byte better = sur >= r(q)
    gen double sur3 = sur / 0.3
end
* p8dd: after vs before 2018, horse and year fixed effects, errors clustered by horse
capture program drop p8dd
program define p8dd
    args x place spec
    capture drop xpost
    gen double xpost = `x' * post
    local ys ""
    quietly levelsof yr, local(all)
    foreach y of local all {
        if `y' != 2017 {                               // 2017 is left out by hand
            capture drop d`y'
            gen byte d`y' = yr == `y'
            local ys `ys' d`y'
        }
    }
    quietly xtset hid
    quietly xtreg rel xpost `ys', fe vce(cluster hid)
    assert _se[xpost] > 0
    foreach y of varlist `ys' {
        assert _se[`y'] > 0                            // no other year may drop out
    }
    display as text "`spec': " %5.2f _b[xpost] "  (95% " %5.2f _b[xpost] - 1.96 * _se[xpost] " to " %5.2f _b[xpost] + 1.96 * _se[xpost] "), horses " e(N_g) ", rides " %6.0fc e(N)
    post P8K ("`place'") ("`spec'") (_b[xpost]) (_se[xpost]) (e(N_g))
end
tempfile p8hf p8h16 p8k p8rd p8ok
quietly postfile P8K str2 place str40 spec double(b se horses) using `p8k', replace
foreach d in us eu {
    display as text _newline cond("`d'" == "us", "US SHOWS", "EUROPEAN SHOWS")
    * horses: gaits and movement marks against the class, sheets through 2017 and through 2016
    foreach last in 2017 2016 {
        use "$data/fei_`d'_sheets17.dta", clear
        quietly keep if yr <= `last'
        quietly drop if missing(paces, mov) | hk == ""
        foreach v in paces mov {
            bysort cls: egen double m_`v' = mean(`v')
            gen double `v'_r = `v' - m_`v'
        }
        collapse (mean) paces_r mov_r, by(hk)
        if `last' == 2017 quietly save `p8hf', replace
        if `last' == 2016 quietly save `p8h16', replace
    }
    * every ride with a sheet: the movement marks alone, and whether it is an old four-mark sheet
    * (European one-mark sheets keep the old line names for deductions, 0 to 3, so a real mark is 4 or more)
    use "$data/fei_`d'_marks.dta", clear
    if "`d'" == "eu" {
        gen sheet = string(eq_ride_id, "%12.0f") + "_" + position
        rename eq_ride_id ride
        gen byte tech = section != "artistic"
    }
    else {
        gen byte tech = 1
    }
    quietly keep if inrange(mark, 0, 10) & yr <= 2021
    gen mv = ustrlower(ustrtrim(movement))
    gen byte coll = ustrregexm(mv, "^(paces|gaits|impulsion|submission|rider|general impression|harmony|allures)")
    gen double vm = mark if tech & !coll & !ustrregexm(mv, "error|deduct|penalt|total")
    gen byte old4 = ustrregexm(mv, "^(impulsion|submission)") & mark >= 4
    collapse (mean) vm (max) old4 (first) ride yr, by(sheet)
    collapse (mean) vm (max) old4 (first) yr, by(ride)
    gen double mov10 = 10 * vm
    if "`d'" == "us" {
        quietly merge 1:1 ride using "$data/fei_us_rides.dta", keep(match) nogenerate
    }
    else {
        quietly merge 1:1 ride using "$data/fei_eu_tests.dta", keep(match) nogenerate
        rename (section_id horse_id) (cls hk)
    }
    quietly save `p8rd', replace
    quietly keep if yr <= 2017 | old4 == 0
    if "`d'" == "us" {
        keep ride
    }
    else {
        quietly keep if yr >= 2018 & !missing(result_id)
        keep result_id
        quietly duplicates drop
    }
    quietly save `p8ok', replace

    use "$data/fei_`d'_rides.dta", clear
    quietly keep if inrange(score, 50, 90)
    p8prep score "`p8hf'" 2013
    p8dd better `d' "Main result"
    p8dd sur3 `d' "Gaits mark as a scale"
    if "`d'" == "eu" {                                 // after 2018 only results whose new sheet we can see
        quietly merge m:1 result_id using `p8ok', keep(master match)
        quietly keep if yr <= 2017 | _merge == 3
        drop _merge p0 p1
        bysort hk: egen byte p0 = min(post)
        by hk: egen byte p1 = max(post)
        quietly keep if p0 == 0 & p1 == 1
        p8dd better `d' "New score sheets only"
    }
    use "$data/fei_`d'_rides.dta", clear
    quietly keep if inrange(score, 50, 90)
    p8prep score "`p8h16'" 2017
    p8dd better `d' "Groups picked on 2013-16"
    if "`d'" == "us" {
        use "$data/fei_us_rides.dta", clear
        quietly merge 1:1 ride using `p8ok', keep(match) nogenerate
        quietly keep if inrange(score, 50, 90)
        p8prep score "`p8hf'" 2013
        p8dd better `d' "New score sheets only"
    }
    use `p8rd', clear
    quietly keep if inrange(score, 50, 90) & inrange(mov10, 40, 95)
    p8prep mov10 "`p8hf'" 2013
    p8dd better `d' "Movement marks only"
    if "`d'" == "us" {
        display as text "Expect: main +0.53 (-0.02 to +1.08), 560 horses; scale +0.23 (-0.18 to +0.64), 560 horses;"
        display as text "        groups picked on 2013-16 -0.28 (-1.09 to +0.53), 162 horses; new sheets only +0.54 (-0.01 to +1.10), 558 horses; movement marks only +0.55 (+0.02 to +1.09), 560 horses"
    }
    if "`d'" == "eu" {
        display as text "Expect: main +0.26 (-0.14 to +0.66), 314 horses; scale +0.05 (-0.29 to +0.39), 314 horses;"
        display as text "        new sheets only +0.50 (-0.24 to +1.23), 133 horses; groups picked on 2013-16 +0.21 (-0.88 to +1.31), 58 horses; movement marks only +0.79 (+0.08 to +1.51), 157 horses"
    }
}
postclose P8K
use `p8k', clear
gen double lo = b - 1.96 * se
gen double hi = b + 1.96 * se
quietly save "$data/part8_checks.dta", replace

/* ---- 8G the tests from before 2018, scored four ways ----------------------------------------
   original = all four collective marks;  A = everything except gaits;  B = the rider mark only
   (what the FEI did in 2018);  C = no collective marks. The movement marks and the error deductions
   stay as the judges gave them. Only sheets with the standard set: gaits x1, impulsion x1,
   submission x2, rider x2. The rebuilt score has to equal the published one.
   US: the coefficients are on the sheets. Europe: they are not, so they are solved from the
   judges' own percentages, test by test (always 1 or 2); what is left over is the error deduction. ---- */
* p8solve: marks mk* and judge_pct in memory -> pts, mx, ded. `base' is a mark whose coefficient is `mult'.
capture program drop p8solve
program define p8solve, rclass
    args base mult
    unab xs : mk*
    gen byte fit = 1
    forvalues i = 1/8 {                                // sheets with an error deduction drop out of the fit
        quietly regress judge_pct `xs' if fit, noconstant
        quietly predict double eres, residuals
        quietly replace eres = abs(eres)
        quietly summarize eres, detail
        quietly replace fit = eres <= max(0.01, 2.5 * r(p50))
        drop eres
    }
    gen double pts = 0
    local tot 0
    local good 1
    local cs ""
    foreach x of local xs {
        local c = round(`mult' * _b[`x'] / _b[`base'])
        if !inlist(`c', 1, 2) local good 0
        quietly replace pts = pts + `c' * `x'
        local tot = `tot' + `c'
        local cs `cs' `c'
    }
    gen double mx  = 10 * `tot'
    gen double ded = round(100 * pts / mx - judge_pct, 0.01)
    drop fit
    return local coefs "`cs'"
    return scalar good = `good'
end
* p8cf: rides in memory (cls, full = complete class on one test) -> what changes from `old' to `new'
capture mata: mata drop p8bmean()
mata:
real rowvector p8bmean(string scalar v, string scalar touse, real scalar reps)
{
    real colvector x, B
    real scalar i, n
    x = st_data(., v, touse)
    n = rows(x)
    B = J(reps, 1, .)
    for (i = 1; i <= reps; i++) {
        B[i] = mean(x[runiformint(n, 1, 1, n)])
    }
    return((100 * mean(x), 100 * p8pct(B, 0.025), 100 * p8pct(B, 0.975), sum(x), n))
}
end
capture program drop p8cf
program define p8cf, rclass
    args old new
    preserve
    gen double chg = `new' - `old'
    gen double achg = abs(chg)
    quietly summarize achg, meanonly
    return scalar abs = r(mean)
    quietly summarize chg, meanonly
    return scalar mean = r(mean)
    foreach t in 60 63 70 {
        gen byte c`t' = (`old' >= `t') != (`new' >= `t')
        quietly summarize c`t', meanonly
        return scalar c`t' = 100 * r(mean)
    }
    quietly keep if full
    bysort cls: egen rko = rank(`old'), field          // 1 = the best score; ties share the better place
    bysort cls: egen rkn = rank(`new'), field
    gen byte stay = rko == 1 & rkn == 1
    gen byte dtop = (rko <= 3) != (rkn <= 3)
    gen byte dord = rko != rkn & (rko <= 3 | rkn <= 3)
    collapse (max) stay dtop dord (count) nh = rko, by(cls)
    gen byte newwin = 1 - stay                         // no horse that won before still wins
    gen byte b2 = nh >= 2
    gen byte b4 = nh >= 4
    tempname W T
    mata: st_matrix("`W'", p8bmean("newwin", "b2", 2000))
    mata: st_matrix("`T'", p8bmean("dtop", "b4", 2000))
    quietly summarize dord if b4, meanonly
    return scalar ord = 100 * r(mean)
    foreach k in win top {
        local M = cond("`k'" == "win", "`W'", "`T'")
        return scalar `k'    = `M'[1, 1]
        return scalar `k'_lo = `M'[1, 2]
        return scalar `k'_hi = `M'[1, 3]
        return scalar `k'_n  = `M'[1, 4]
        return scalar `k'_c  = `M'[1, 5]
    }
    restore
end

* US: one row per judge's sheet
use "$data/fei_us_marks.dta", clear
quietly keep if yr <= 2017 & !missing(mark)
gen m = ustrlower(ustrtrim(movement))
quietly duplicates tag sheet k, gen(dup)               // two judges listed on the same seat: can't tell them apart
bysort sheet: egen byte anydup = max(dup)
quietly drop if anydup > 0
gen double e  = -coef * mark if coef < 0               // error lines carry a negative coefficient
gen double p  = coef * mark if !(coef < 0)
gen double cp = coef if !(coef < 0)
gen byte  ln  = !(coef < 0)
gen c = ""
quietly replace c = "pac" if ustrregexm(m, "^(paces|gaits)\b")
quietly replace c = "imp" if ustrregexm(m, "^impulsion\b")
quietly replace c = "sub" if ustrregexm(m, "^submission\b")
quietly replace c = "rid" if ustrregexm(m, "^rider")
quietly replace c = "oth" if ustrregexm(m, "^(harmony|general impression)")
quietly replace c = "" if ln == 0
foreach x in pac imp sub rid {
    local w = cond(inlist("`x'", "pac", "imp"), 1, 2)
    gen double `x' = mark if c == "`x'"
    gen byte n`x' = c == "`x'"
    gen byte w`x' = c == "`x'" & coef != `w'
}
gen byte noth = c == "oth"
collapse (sum) pts = p cs = cp e nl = ln npac nimp nsub nrid noth wpac wimp wsub wrid (mean) pac imp sub rid (first) ride horse yr, by(sheet)
gen double mx  = 10 * cs
gen double ded = 100 * e / mx
gen byte ok = npac == 1 & nimp == 1 & nsub == 1 & nrid == 1 & noth == 0 & wpac + wimp + wsub + wrid == 0
gen test = string(mx) + "/" + string(nl)
keep sheet ride horse yr pts mx ded ok test pac imp sub rid
quietly merge m:1 ride using "$data/fei_us_rides.dta", keep(match) keepusing(cls score) nogenerate
quietly save "$data/part8_fourways_us_sheets.dta", replace

* Europe: solve the coefficients test by test
use eq_ride_id position judge_pct using "$intl/2_source_detail/source_europe_show_files/source_judge_scores.dta", clear
quietly drop if missing(judge_pct)
quietly save "$data/fei_eu_judges.dta", replace
use "$data/fei_eu_marks.dta", clear
quietly keep if yr <= 2017 & inlist(section, "technical", "artistic")
quietly merge m:1 eq_ride_id using "$data/fei_eu_tests.dta", keep(match) keepusing(test) nogenerate
egen long tid = group(test)
gen byte art = section == "artistic"
keep eq_ride_id position movement_no mark tid art
tempfile p8eu p8one p8all
quietly save `p8eu'
quietly summarize tid, meanonly
local nt = r(max)
local first 1
forvalues t = 1/`nt' {
    quietly use if tid == `t' using `p8eu', clear
    quietly levelsof movement_no if art, local(al)
    if `: word count `al'' != 4 continue               // four collective marks, the last lines of the sheet
    drop art
    rename mark mk
    quietly reshape wide mk, i(eq_ride_id position) j(movement_no)
    egen int nomk = rowmiss(mk*)
    quietly drop if nomk > 0
    drop nomk
    if _N < 50 continue                                // too few sheets to solve the coefficients
    quietly merge 1:1 eq_ride_id position using "$data/fei_eu_judges.dta", keep(match) nogenerate
    tokenize `al'
    p8solve mk`1' 1
    local cs "`r(coefs)'"
    if r(good) == 0 continue
    local n : word count `cs'
    if "`: word `=`n'-3' of `cs'' `: word `=`n'-2' of `cs'' `: word `=`n'-1' of `cs'' `: word `n' of `cs''" != "1 1 2 2" continue
    rename (mk`1' mk`2' mk`3' mk`4') (pac imp sub rid)
    gen byte ok = min(pac, imp, sub, rid) >= 4
    gen byte dedok = 0
    foreach x in 0 0.5 1 2 4 {
        quietly replace dedok = 1 if abs(abs(ded) - `x') < 0.001
    }
    quietly replace ok = 0 if dedok == 0
    keep eq_ride_id position tid pts mx ded ok pac imp sub rid
    if `first' == 0 quietly append using `p8all'
    quietly save `p8all', replace
    local first 0
}
use "$data/fei_eu_judges.dta", clear
collapse (count) nj = judge_pct, by(eq_ride_id)
quietly save `p8one'
use `p8all', clear
quietly merge m:1 eq_ride_id using `p8one', keep(match) nogenerate
bysort eq_ride_id: gen int ns = _N
quietly keep if ns == nj                               // every judge of the ride is in
rename eq_ride_id ride
quietly merge m:1 ride using "$data/fei_eu_tests.dta", keep(match) keepusing(section_id score yr) nogenerate
rename section_id cls
gen test = string(tid)
quietly save "$data/part8_fourways_eu_sheets.dta", replace

tempfile p8w p8n
quietly postfile P8W str2 place str1 ver double(win win_lo win_hi top top_lo top_hi) using `p8w', replace
set seed 2017
foreach d in us eu {
    display as text _newline cond("`d'" == "us", "US SHOWS", "EUROPEAN SHOWS")
    * all scored rides in each class: a class counts only when every one of them is in
    if "`d'" == "us" {
        use "$data/fei_us_rides.dta", clear
    }
    else {
        use "$data/fei_eu_tests.dta", clear
        rename section_id cls
    }
    quietly keep if yr <= 2017 & !missing(score)
    collapse (count) nall = score, by(cls)
    quietly save `p8n', replace
    use "$data/part8_fourways_`d'_sheets.dta", clear
    gen double old = 100 * pts / mx - ded
    gen double vA  = 100 * (pts - pac) / (mx - 10) - ded
    gen double vB  = 100 * (pts - pac - imp - 2 * sub) / (mx - 40) - ded
    gen double vC  = 100 * (pts - pac - imp - 2 * sub - 2 * rid) / (mx - 60) - ded
    bysort ride (test): gen byte onet = test[1] == test[_N]
    if "`d'" == "us" {
        gen hk = ustrlower(ustrtrim(ustrregexra(horse, "\s+", " ")))
    }
    else {
        gen hk = ""
    }
    collapse (mean) old vA vB vC pac (min) ok onet (first) cls score test hk (count) nsh = pts, by(ride)
    quietly keep if ok & onet & !missing(score)
    quietly count if abs(old - score) > 0.002
    display as text "rebuilt score differs from the published one (left out): " r(N)
    quietly drop if abs(old - score) > 0.002
    foreach v in old vA vB vC {
        quietly replace `v' = round(`v', 0.001)
    }
    quietly summarize nsh, meanonly
    display as text "rides " %6.0fc _N ", judges' sheets " %6.0fc r(sum)
    if "`d'" == "us" display as text "Expect: 4,715 and 8,164"
    if "`d'" == "eu" display as text "Expect: 958 and 4,182"
    quietly merge m:1 cls using `p8n', keep(match) nogenerate
    bysort cls: gen int nin = _N
    bysort cls (test): gen byte full = nin == nall & test[1] == test[_N]
    quietly save "$data/part8_fourways_`d'.dta", replace
    foreach v in A B C {
        p8cf old v`v'
        display as text "`v': average change " %5.3f r(abs) " points;  crosses 60% " %3.1f r(c60) ", 63% " %3.1f r(c63) ", 70% " %3.1f r(c70) " in 100 rides"
        display as text "   new winner " %3.1f r(win) " in 100 (95% " %3.1f r(win_lo) " to " %3.1f r(win_hi) "; " r(win_n) " of " r(win_c) " classes);  different top three " %3.1f r(top) " (" %3.1f r(top_lo) " to " %3.1f r(top_hi) "; " r(top_n) " of " r(top_c) "), new order " %3.1f r(ord)
        post P8W ("`d'") ("`v'") (r(win)) (r(win_lo)) (r(win_hi)) (r(top)) (r(top_lo)) (r(top_hi))
        if "`d'" == "us" {
            if "`v'" == "A" display as text "Expect: 0.150; 1.2, 1.6, 0.2; new winner 0.6 (4 of 690), top three 4.3 (17 of 399), order 11.3"
            if "`v'" == "B" display as text "Expect: 0.166; 1.3, 1.1, 0.4; new winner 1.9 (13 of 690), top three 7.5 (30 of 399), order 18.8"
            if "`v'" == "C" display as text "Expect: 0.314; 2.2, 2.7, 0.8; new winner 2.6 (18 of 690), top three 9.0 (36 of 399), order 24.8"
        }
        else {
            if "`v'" == "A" display as text "Expect: 0.073; 0.2, 0.2, 0.5; new winner 0.0 (0 of 54), top three 7.5 (4 of 53), order 9.4"
            if "`v'" == "B" display as text "Expect: 0.092; 0.0, 0.7, 0.6; new winner 0.0 (0 of 54), top three 7.5 (4 of 53), order 11.3"
            if "`v'" == "C" display as text "Expect: 0.228; 0.4, 1.0, 2.3; new winner 3.7 (2 of 54), top three 9.4 (5 of 53), order 17.0"
        }
    }
    foreach v in old vA vB vC {
        quietly summarize `v'
        display as text "`v': average score " %6.2f r(mean) ", standard deviation " %5.2f r(sd)
    }
    if "`d'" == "us" display as text "Expect: old 62.73 and 4.65; A 62.59 and 4.70; B 62.72 and 4.65; C 62.50 and 4.63"
    if "`d'" == "eu" display as text "Expect: old 66.63 and 3.32; A 66.57 and 3.33; B 66.65 and 3.27; C 66.43 and 3.25"

    /* -- how much the gap between better and plainer movers moves by arithmetic alone -- */
    quietly use "$data/part8_fourways_`d'.dta", clear
    if "`d'" == "us" {
        drop hk
        quietly merge 1:1 ride using "$data/fei_us_rides.dta", keep(match) keepusing(hk) nogenerate
    }
    else {
        drop hk
        quietly merge 1:1 ride using "$data/fei_eu_tests.dta", keep(match) keepusing(horse_id) nogenerate
        rename horse_id hk
    }
    quietly save `p8rd', replace
    use "$data/fei_`d'_sheets17.dta", clear
    quietly drop if missing(paces, mov) | hk == ""
    foreach v in paces mov {
        bysort cls: egen double m_`v' = mean(`v')
        gen double `v'_r = `v' - m_`v'
    }
    collapse (mean) paces_r mov_r, by(hk)
    quietly save `p8hf', replace
    use "$data/fei_`d'_rides.dta", clear
    quietly keep if inrange(score, 50, 90)
    p8prep score "`p8hf'" 2013
    quietly keep if one
    keep hk better
    quietly save `p8ok', replace
    use `p8rd', clear
    quietly merge m:1 hk using `p8ok', keep(match) nogenerate
    foreach v in A B C {
        gen double g`v' = v`v' - old
    }
    collapse (mean) pac gA gB gC (first) better, by(hk)
    foreach v in pac gA gB gC {
        quietly summarize `v' if better, meanonly
        local x = r(mean)
        quietly summarize `v' if !better, meanonly
        local g_`v' = `x' - r(mean)
    }
    display as text "better minus plainer movers: gaits mark " %5.2f `g_pac' ";  score change without gaits " %6.3f `g_gA' ", rider only " %6.3f `g_gB' ", no collectives " %6.3f `g_gC'
    if "`d'" == "us" display as text "Expect: 0.31; -0.076, -0.045, -0.033"
    if "`d'" == "eu" display as text "Expect: 0.29; -0.064, -0.031, -0.026"
}
postclose P8W

/* -- warmbloods minus every other breed in the same class (US; needs the breed list by horse name from P0) -- */
capture confirm file "$data/breed_names.dta"
if _rc {
    display as text "breed_names.dta not found (it is saved in section P0): breed gap skipped"
}
else {
    use "$data/part8_fourways_us.dta", clear
    quietly merge m:1 hk using "$data/breed_names.dta", keep(match) nogenerate
    quietly keep if fine_n != ""
    gen byte wb = fine_n == "Warmblood"
    egen long cid = group(cls)
    quietly xtset cid
    foreach v in old vA vB vC {
        quietly xtreg `v' wb, fe
        display as text "warmbloods minus other breeds, `v': " %5.2f _b[wb]
    }
    display as text "Expect: about 1.15, 1.12, 1.09, 1.11"
}
use `p8w', clear
quietly save "$data/part8_fourways_results.dta", replace

* chart: new winners and new top threes, US
gen byte y = cond(ver == "A", 3, cond(ver == "B", 2, 1))
quietly keep if place == "us"
foreach k in win top {
    gen lab`k' = string(`k', "%3.1f")
    local hd = cond("`k'" == "win", "The class has a new winner", "A different horse in the top three")
    local yl = cond("`k'" == "win", `"3 "No gaits mark" 2 "Rider mark only" 1 "No collective marks""', `"3 " " 2 " " 1 " ""')
    twoway (rspike `k'_lo `k'_hi y, horizontal lcolor("$GREEN%60") lwidth(medthick)) ///
           (scatter y `k', mcolor("$GREEN") msize(large) mlabel(lab`k') mlabpos(12) mlabgap(2) mlabcolor("$GREEN") mlabsize(medium)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) ///
        xscale(range(0 15)) xlabel(0(5)15, glcolor("$GRID") labcolor("$GREY") noticks) yscale(range(0.5 3.6)) ///
        ylabel(`yl', angle(0) nogrid labcolor("$INK") noticks) xtitle("Out of 100 classes", color("$GREY")) ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p8_3`k', replace) nodraw
}
graph combine p8_3win p8_3top, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Take the gaits mark off the old tests}"' `"{fontface "Lora":and almost every winner stays the same.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Tests from before 2018, scored again without some of the four collective marks", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Movement marks and error deductions stay as the judges gave them. Lines are 95% confidence intervals." "Source: publicly available score sheets from select US shows, PSG to Grand Prix, 2013-2017.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part8_1_scored_four_ways.png", replace width(2000)

* chart: the checks of 8F
use "$data/part8_checks.dta", clear
gen byte y = .
local i 5
foreach s in "Main result" "Groups picked on 2013-16" "Gaits mark as a scale" "Movement marks only" "New score sheets only" {
    quietly replace y = `i' if spec == "`s'"
    local --i
}
assert !missing(y)
quietly gen lab = cond(b >= 0, "+", "-") + string(abs(b), "%3.1f")
foreach d in us eu {
    local hd = cond("`d'" == "us", "US shows", "European shows")
    local yl = cond("`d'" == "us", `"5 "Main result" 4 "Groups picked on 2013-16" 3 "Gaits mark as a scale" 2 "Movement marks only" 1 "New score sheets only""', `"5 " " 4 " " 3 " " 2 " " 1 " ""')
    twoway (rspike lo hi y if place == "`d'", horizontal lcolor("$GREEN%60") lwidth(medthick)) ///
           (scatter y b if place == "`d'", mcolor("$GREEN") msize(large) mlabel(lab) mlabpos(12) mlabgap(2) mlabcolor("$GREEN") mlabsize(medium)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) xline(0, lcolor("$INK") lwidth(thin)) ///
        xscale(range(-1.5 1.7)) xlabel(-1 "-1" 0 "0" 1 "+1", glcolor("$GRID") labcolor("$GREY") noticks) yscale(range(0.5 5.6)) ///
        ylabel(`yl', angle(0) nogrid labcolor("$INK") noticks) xtitle("Points, better vs plainer movers", color("$GREY")) ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p8_4`d', replace) nodraw
}
graph combine p8_4us p8_4eu, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Five ways to check, and no clear loss}"' `"{fontface "Lora":for the better movers.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("How much better movers gained or lost on plainer movers after 2018 (points on the final score)", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("The scale is per 0.3 of a mark. Movement marks = average mark times 10. Horse and year fixed effects, 95% intervals clustered by horse." "Source: publicly available score sheets and results from select US shows and European shows, 2013-2021.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part8_4_checks.png", replace width(2000)

/******************************************************************************
  PART 9 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 9  THE FEI IS DROPPING ITS LAST COLLECTIVE MARK. WHAT WILL WE LOSE?  (sections 9A-9F)
    9A  One row per judge's sheet: the collective mark and the average movement mark
    9B  Two horses, same class, same judge: does the better collective mark go
        with the better movement marks?                              (chart 1, cover)
    9C  Two judges, same two horses: same order, a tie, or reversed? (text, 2026)
    9D  How closely the mark goes with the movements, Europe         (sources)
    9E  How far apart the judges' final scores are, tests and freestyles (chart 2)
    9F  The 2026 tests scored without the harmony mark               (Part 13, chart 4)
  Starts from the files section 8A saves (fei_us_marks, fei_eu_marks) and the international
  data in $intl (1_main_analysis: judge_scores_all_sources, rides, classes, shows).
  Uses the programs p8class and p8pct from Part 8.
  The mark: the rider mark through 2020 (to 2017 as one of four marks), general impression
  2021-2025, harmony 2026. Sheets that carry any other set of collective marks (shows still
  using an old test) are left out.
******************************************************************************/
* share of pairs in the same order (sum of s / sum of n), with a 95% range from resampling classes
capture mata: mata drop p9boot()
mata:
real rowvector p9boot(string scalar s, string scalar n, string scalar touse, real scalar reps)
{
    real matrix d
    real colvector B, i
    real scalar r, m
    d = st_data(., (s, n), touse)
    m = rows(d)
    B = J(reps, 1, .)
    for (r = 1; r <= reps; r++) {
        i = runiformint(m, 1, 1, m)
        B[r] = 100 * sum(d[i, 1]) / sum(d[i, 2])
    }
    return((100 * sum(d[., 1]) / sum(d[., 2]), p8pct(B, 0.025), p8pct(B, 0.975), m))
}
end
* judges in agreement: v = +1, 0 or -1 for each judge; keys = the pair of horses (and the movement)
capture program drop p9agree
program define p9agree, rclass
    args v keys
    preserve
    gen byte p = `v' > 0
    gen byte z = `v' == 0
    gen byte m = `v' < 0
    collapse (sum) p z m, by(`keys')
    gen double same = p * (p - 1) + m * (m - 1)        // every judge who picks a horse, against every other judge
    gen double tie  = (p + m) * z
    gen double rev  = 2 * p * m
    collapse (sum) same tie rev
    local t = same[1] + tie[1] + rev[1]
    return scalar same = 100 * same[1] / `t'
    return scalar tie  = 100 * tie[1] / `t'
    return scalar rev  = 100 * rev[1] / `t'
    restore
end

/* ---- 9A one row per judge's sheet ------------------------------------------------------- */
* US
use "$data/fei_us_marks.dta", clear
gen m = ustrlower(ustrtrim(movement))
drop movement
quietly drop if m == "" | ustrregexm(m, "error|deduct|penalt|total") | !inrange(mark, 0, 10)
quietly duplicates tag sheet k, gen(dup)               // two judges listed on the same seat: can't tell them apart
bysort sheet: egen byte anydup = max(dup)
quietly drop if anydup > 0
drop dup anydup
gen c = ""
quietly replace c = "pac" if ustrregexm(m, "^(paces|gaits)\b")
quietly replace c = "imp" if ustrregexm(m, "^impulsion\b")
quietly replace c = "sub" if ustrregexm(m, "^submission\b")
quietly replace c = "rid" if ustrregexm(m, "^rider")
quietly replace c = "gen" if ustrregexm(m, "^general impression")
quietly replace c = "har" if ustrregexm(m, "^harmony")
* 2026: the FIRST movement (entry and halt) is mislabelled "Harmony". The real mark is the last such line.
bysort sheet c: egen long lastk = max(k)
quietly replace c = "" if inlist(c, "rid", "gen", "har") & k < lastk
quietly replace c = "oth" if c == "har" & (ustrregexm(m, "presentation|rider and horse") | coef == 4)
foreach x in pac imp sub rid gen har oth {
    gen byte is`x' = c == "`x'"
    bysort sheet: egen byte has`x' = max(is`x')
    drop is`x'
}
gen byte ok = .
quietly replace ok = haspac & hasimp & hassub & hasrid & !hasgen & !hashar if yr <= 2017
quietly replace ok = hasrid & !hasgen & !hashar & !haspac & !hasimp & !hassub if inrange(yr, 2018, 2020)
quietly replace ok = hasgen & !hasrid & !hashar & !haspac & !hasimp & !hassub if inrange(yr, 2021, 2025)
quietly replace ok = hashar & !hasrid & !hasgen & !haspac & !hasimp & !hassub if yr >= 2026
quietly keep if ok & !hasoth
drop has* ok lastk
gen want = cond(yr <= 2020, "rid", cond(yr <= 2025, "gen", "har"))
gen double boxm  = mark if c == want
gen double techm = mark if c == ""
* the same class can hold more than one test: the test = the list of movements on the sheet
egen long mc = group(m)
gen sig = ""
bysort sheet (k): replace sig = cond(_n == 1, "", sig[_n - 1]) + cond(c == "", string(mc) + ",", "")
by sheet: replace sig = sig[_N]
by sheet: gen int j = sum(c == "")
preserve
quietly keep if yr == 2026 & c == ""
keep sheet j mark
tempfile p9mv
quietly save `p9mv'
restore
collapse (mean) box = boxm tech = techm (count) nmov = techm (first) cls ride pos horse yr sig, by(sheet)
quietly keep if nmov >= 15 & !missing(box, tech)
egen long gid = group(cls sig)
egen long cid = group(cls)
egen long rid = group(ride)
gen h = ustrlower(horse)
bysort gid (rid): gen byte two = rid[1] != rid[_N]
quietly keep if two
quietly count
display as text "US: judges' sheets " %6.0fc r(N) ".  Expect: 37,431"
keep sheet gid cid rid pos h yr box tech
quietly compress
quietly save "$data/part9_us.dta", replace
quietly merge 1:m sheet using `p9mv', keep(match) nogenerate
keep gid rid pos h j mark
quietly compress
quietly save "$data/part9_us_moves26.dta", replace

* Europe. On one-mark sheets the mark is the first line of the artistic block; the lines after it are deductions (0-3).
use "$data/fei_eu_marks.dta", clear
quietly keep if inrange(yr, 2013, 2026) & inlist(section, "technical", "artistic")
gen byte art = section == "artistic"
bysort eq_ride_id position art (movement_no): gen int aj = _n if art
forvalues i = 1/4 {
    gen double a`i' = mark if aj == `i'
}
gen byte isr = art & ustrregexm(ustrlower(movement), "^rider")
bysort eq_ride_id position isr (movement_no): gen double rb = mark if isr & _n == 1
gen double techm = mark if !art
preserve
quietly keep if yr == 2026 & !art
keep eq_ride_id position movement_no mark
rename (eq_ride_id position movement_no) (rid pos j)
quietly save `p9mv', replace
restore
collapse (mean) a1 a2 a3 a4 rb tech = techm (first) section_id yr, by(eq_ride_id position)
gen double box = .
quietly replace box = rb if yr <= 2017 & min(a1, a2, a3, a4) >= 4 & !missing(a1, a2, a3, a4)
quietly replace box = a1 if yr >= 2018 & a1 >= 4 & !missing(a1) & (missing(a2) | a2 <= 3) & (missing(a3) | a3 <= 3) & (missing(a4) | a4 <= 3)
quietly keep if !missing(box, tech)
quietly count
display as text "Europe: judges' sheets " %6.0fc r(N) ".  Expect: 39,119"
rename (eq_ride_id position section_id) (rid pos gid)
gen long cid = gid
gen h = ""
keep gid cid rid pos h yr box tech
quietly compress
quietly save "$data/part9_eu.dta", replace
quietly keep if yr == 2026
quietly merge 1:m rid pos using `p9mv', keep(match) nogenerate
keep gid rid pos h j mark
quietly compress
quietly save "$data/part9_eu_moves26.dta", replace

/* ---- 9B and 9C pairs of horses in the same class -------------------------------------------- */
tempfile p9two p9pr p9out
quietly postfile P9 str2 place str4 kind int val double(b lo hi classes pairs) using `p9out', replace
set seed 2026
foreach d in us eu {
    display as text _newline cond("`d'" == "us", "US SHOWS", "EUROPEAN SHOWS")
    use "$data/part9_`d'.dta", clear
    keep gid pos rid h box tech
    rename (rid h box tech) (rid2 h2 box2 tech2)
    quietly save `p9two', replace
    use "$data/part9_`d'.dta", clear
    joinby gid pos using `p9two'                       // same class, same test, same judge
    quietly keep if rid < rid2 & (h != h2 | h == "")   // each pair once; never a horse against itself
    gen byte sb = cond(abs(box - box2) < 5e-7, 0, sign(box - box2))
    gen byte st = cond(abs(tech - tech2) < 5e-7, 0, sign(tech - tech2))
    quietly count
    local all = r(N)
    quietly count if sb == 0
    display as text "pairs with the same collective mark: " %3.0f 100 * r(N) / `all' " in 100 (left out)"
    if "`d'" == "us" display as text "Expect: 31"
    if "`d'" == "eu" display as text "Expect: 32"
    keep if !missing(sb, st)
    quietly save `p9pr', replace

    /* -- 9C two judges, the same two horses, 2026: harmony, then one typical movement ----- */
    quietly keep if yr == 2026
    p9agree sb "gid rid rid2"
    display as text "harmony, the other judge picks the same horse / ties them / picks the other: " %3.0f r(same) " / " %3.0f r(tie) " / " %3.0f r(rev)
    if "`d'" == "us" display as text "Expect: 71 / 24 / 6"
    if "`d'" == "eu" display as text "Expect: 67 / 27 / 6"
    use "$data/part9_`d'_moves26.dta", clear
    rename (rid h mark) (rid2 h2 mark2)
    quietly save `p9two', replace
    use "$data/part9_`d'_moves26.dta", clear
    joinby gid pos j using `p9two'
    quietly keep if rid < rid2 & (h != h2 | h == "")
    gen byte sm = cond(abs(mark - mark2) < 5e-7, 0, sign(mark - mark2))
    p9agree sm "gid rid rid2 j"
    display as text "one typical movement, same / tie / the other: " %3.0f r(same) " / " %3.0f r(tie) " / " %3.0f r(rev)
    if "`d'" == "us" display as text "Expect: 63 / 25 / 12"
    if "`d'" == "eu" display as text "Expect: 61 / 27 / 11"

    /* -- 9B out of 100 pairs with different marks: same order as the movement marks -------- */
    use `p9pr', clear
    gen byte n = sb != 0 & st != 0
    gen byte s = n & sb == st
    collapse (sum) s n, by(cid yr)
    quietly summarize n, meanonly
    display as text "pairs of horses the judge separated: " %8.0fc r(sum)
    if "`d'" == "us" display as text "Expect: 110,034"
    if "`d'" == "eu" display as text "Expect: 250,947"
    gen byte era = cond(yr <= 2017, 1, cond(yr <= 2020, 2, cond(yr <= 2025, 3, 4)))
    gen byte use1 = .
    forvalues e = 1/4 {
        quietly replace use1 = era == `e'
        quietly summarize n if use1, meanonly
        local np = r(sum)
        mata: st_matrix("P9R", p9boot("s", "n", "use1", 1000))
        post P9 ("`d'") ("era") (`e') (P9R[1,1]) (P9R[1,2]) (P9R[1,3]) (P9R[1,4]) (`np')
        display as text "    " cond(`e' == 1, "rider mark, one of four (to 2017)", cond(`e' == 2, "rider mark (2018-20)", cond(`e' == 3, "general impression (2021-25)", "harmony (2026)"))) ": " %5.1f P9R[1,1] "  (95% " %5.1f P9R[1,2] " to " %5.1f P9R[1,3] "), classes " P9R[1,4]
    }
    if "`d'" == "us" {
        display as text "Expect: 91.8 (90.9 to 92.6), 93.6 (93.0 to 94.1), 94.9 (94.5 to 95.3), 95.3 (94.7 to 95.9)"
        display as text "Expect classes: 758, 870, 2,238, 607.  Ranges move a little with the random draws."
    }
    if "`d'" == "eu" {
        display as text "Expect: 94.5 (93.2 to 95.1), 94.3 (93.9 to 94.7), 95.7 (95.4 to 96.0), 96.0 (95.5 to 96.5)"
        display as text "Expect classes: 75, 118, 467, 103.  Ranges move a little with the random draws."
    }
    forvalues y = 2013/2026 {
        quietly replace use1 = yr == `y'
        quietly summarize n if use1, meanonly
        local np = r(sum)
        assert `np' > 0
        mata: st_matrix("P9R", p9boot("s", "n", "use1", 1000))
        post P9 ("`d'") ("year") (`y') (P9R[1,1]) (P9R[1,2]) (P9R[1,3]) (P9R[1,4]) (`np')
        display as text "    `y': " %5.1f P9R[1,1] "  (95% " %5.1f P9R[1,2] " to " %5.1f P9R[1,3] ")"
    }
    if "`d'" == "us" {
        display as text "Expect 2013-2019: 91.8  92.1  90.1  91.6  92.4  93.2  94.2"
        display as text "Expect 2020-2026: 93.2  95.3  94.2  95.5  95.1  94.5  95.3"
    }
    if "`d'" == "eu" {
        display as text "Expect 2013-2019: 91.8  93.8  90.9  92.1  94.8  93.9  94.9"
        display as text "Expect 2020-2026: 94.4  95.7  95.1  95.9  96.1  96.5  96.0"
    }
}
postclose P9

/* ---- 9D how closely the mark goes with the movements, within a class (Europe) ---------------- */
use "$data/part9_eu.dta", clear
foreach v in box tech {
    bysort gid: egen double m_`v' = mean(`v')
    gen double d_`v' = `v' - m_`v'
}
local r ""
foreach e in "2013, 2017" "2018, 2020" "2021, 2025" "2026, 2026" {
    quietly correlate d_box d_tech if inrange(yr, `e')
    local r `r' `: display %4.2f r(rho)'
}
display as text "correlation with the movement marks: rider (one of four), rider, general impression, harmony: `r'"
display as text "Expect: 0.80 0.81 0.85 0.87"

/* ---- 9E how far apart the judges are on the final score ------------------------------------------
   Standard deviation of the judges' final percentages on the same ride; international shows, three
   or more judges. Freestyles are the comparison: they have their own artistic marks. --------------- */
use class_num class_name level using "$intl/1_main_analysis/classes.dta", clear
tempfile p9cls p9shw p9rid
quietly save `p9cls'
use page_id year using "$intl/1_main_analysis/shows.dta", clear
quietly save `p9shw'
use result_id page_id class_num score using "$intl/1_main_analysis/rides.dta", clear
quietly save `p9rid'
use result_id quality panel_sd n_judges using "$intl/1_main_analysis/judge_scores_all_sources.dta", clear
quietly keep if quality == "ok"
bysort result_id: keep if _n == 1                      // the same number on every judge's row of a ride
quietly merge 1:1 result_id using `p9rid', keep(match) nogenerate
quietly merge m:1 class_num using `p9cls', keep(match) nogenerate
quietly merge m:1 page_id using `p9shw', keep(match) nogenerate
quietly keep if n_judges >= 3 & !missing(n_judges) & inrange(score, 55, 90) & inrange(year, 2013, 2026)
quietly keep if inlist(level, "grand_prix", "gp_special", "psg", "inter_i", "inter_ii", "junior", "young_rider") | ///
    inlist(level, "gp_16_25", "gp_freestyle", "small_tour_freestyle")
p8class class_name
quietly drop if ispara
quietly count
local n = r(N)
quietly count if panel_sd > 10 & !missing(panel_sd)
display as text "rides " %7.0fc `n' ", dropped because one judge's score is mis-recorded (gap above 10 points): " r(N) ".  Expect: 55,514 and 4"
quietly keep if panel_sd <= 10
gen byte test = !isfs                                  // by the class name, not the level column
quietly save "$data/part9_judges_gap.dta", replace
foreach t in 1 0 {
    local r ""
    forvalues y = 2013/2026 {
        quietly summarize panel_sd if test == `t' & year == `y', meanonly
        local r `r' `: display %4.2f r(mean)'
    }
    display as text cond(`t', "tests, ", "freestyles, ") "2013 to 2026: `r'"
    if `t' == 1 display as text "Expect: 1.48 1.46 1.43 1.41 1.43 1.41 1.40 1.35 1.39 1.37 1.33 1.34 1.35 1.27"
    if `t' == 0 display as text "Expect: 1.78 1.51 1.64 1.62 1.59 1.57 1.62 1.48 1.55 1.58 1.47 1.47 1.46 1.47"
}
* did the gap change when the mark changed? tests against freestyles at the same show (2020 skipped: 2021 is compared with 2019)
foreach c in "2017 2018" "2019 2021" "2025 2026" {
    tokenize `c'
    use "$data/part9_judges_gap.dta", clear
    quietly keep if inlist(year, `1', `2')
    bysort page_id: egen byte t0 = min(test)
    by page_id: egen byte t1 = max(test)
    quietly keep if t0 == 0 & t1 == 1                  // shows that had both
    gen byte x = test & year == `2'
    quietly xtset page_id
    quietly xtreg panel_sd test x, fe vce(cluster page_id)
    assert _se[x] > 0 & _se[test] > 0
    display as text "`2' vs `1': " %6.3f _b[x] "  (se " %5.3f _se[x] ", 95% " %5.2f _b[x] - 1.96 * _se[x] " to " %5.2f _b[x] + 1.96 * _se[x] "), shows " e(N_g) ", rides " %6.0fc e(N)
    if `2' == 2018 display as text "Expect: +0.025 (se 0.049, 95% -0.07 to +0.12), 103 shows, 5,595 rides"
    if `2' == 2021 display as text "Expect: +0.052 (se 0.048, 95% -0.04 to +0.15), 102 shows, 6,686 rides"
    if `2' == 2026 display as text "Expect: -0.094 (se 0.042, 95% -0.18 to -0.01), 118 shows, 7,635 rides"
}

/* ---- charts -------------------------------------------------------------------------------------- */
use `p9out', clear
rename val year
sort place kind year
quietly save "$data/part9_pairs.dta", replace
foreach d in us eu {
    use "$data/part9_pairs.dta", clear
    quietly keep if place == "`d'" & kind == "year" & year >= 2014 & classes >= 5
    gen lab = string(b, "%2.0f") if inlist(year, 2014, 2020, 2026)
    gen double ly = lo - 4
    local hd = cond("`d'" == "us", "US shows", "European shows")
    local yt = cond("`d'" == "us", "Out of 100 pairs", " ")
    twoway (rspike lo hi year, lcolor("$RUST%60") lwidth(medthick)) (connected b year, lcolor("$RUST") mcolor("$RUST") lwidth(medthick) msize(medlarge)) ///
           (scatter ly year, msymbol(none) mlabel(lab) mlabpos(0) mlabcolor("$RUST") mlabsize(medium)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) yline(50, lcolor("$INK") lwidth(thin)) ///
        xline(2017.5 2020.5 2025.5, lcolor("$GREY") lpattern(dash) lwidth(thin)) ///
        text(112 2013.6 "Four marks", placement(e) color("$GREY") size(small)) text(112 2017.6 "Rider", placement(e) color("$GREY") size(small)) ///
        text(112 2020.6 "General" "impression", placement(e) justification(left) color("$GREY") size(small)) text(112 2025.6 "Harmony", placement(e) color("$GREY") size(small)) ///
        text(53 2013.6 "Coin flip", placement(e) color("$GREY") size(small)) ///
        xscale(range(2013.4 2029)) xlabel(2014(4)2026, labcolor("$GREY") noticks nogrid) yscale(range(45 117)) ///
        ylabel(50(10)100, angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
        xtitle("Show year", color("$GREY")) ytitle("`yt'", color("$GREY")) legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p9_1`d', replace) nodraw
}
graph combine p9_1us p9_1eu, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":The FEI kept changing the collective mark.}"' `"{fontface "Lora":It kept following the movements.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Of 100 pairs, how often the horse with the better collective mark had better movement marks", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Two horses, same class, same judge, different collective marks. PSG to Grand Prix (Europe also Young Riders and Juniors)." "Vertical lines are 95% confidence intervals. Source: publicly available score sheets from select US and European shows, 2014-2026.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part9_1_mark_follows_movements.png", replace width(2000)

use "$data/part9_judges_gap.dta", clear
collapse (mean) b = panel_sd (sd) sd = panel_sd (count) n = panel_sd, by(test year)
quietly drop if year == 2020
gen double lo = b - 1.96 * sd / sqrt(n)
gen double hi = b + 1.96 * sd / sqrt(n)
gen double x = year + cond(test, -0.05, 0.05)
sort test year
foreach t in 1 0 {
    quietly summarize b if test == `t' & year == 2026, meanonly
    local e`t' = r(mean)
}
twoway (rspike lo hi x if test, lcolor("$RUST%60") lwidth(medthick)) (rspike lo hi x if !test, lcolor("$CTX%60") lwidth(medthick)) ///
       (connected b x if test, lcolor("$RUST") mcolor("$RUST") lwidth(medthick) msize(medlarge)) ///
       (connected b x if !test, lcolor("$CTX") mcolor("$CTX") lwidth(medthick) msize(medlarge)), ///
    title(`"{fontface "Lora":Judges have been getting closer on the tests}"' `"{fontface "Lora":for years, new name or not.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Average gap between judges on the same ride (standard deviation of their final %)", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("International shows, rides with three or more judges, PSG to Grand Prix, Young Riders and Juniors. 2020 left out (few shows)." "Vertical lines are 95% confidence intervals. Source: publicly available international results, 2013-2026.", size(vsmall) color("$GREY") pos(7)) ///
    text(`e1' 2026.3 "Tests", placement(e) color("$RUST") size(medsmall)) text(`e0' 2026.3 "Freestyles", placement(e) color("$GREY") size(medsmall)) ///
    xline(2017.5 2020.5 2025.5, lcolor("$GREY") lpattern(dash) lwidth(thin)) ///
    text(1.96 2017.6 "Rider only", placement(e) color("$GREY") size(small)) text(1.96 2020.6 "General impression", placement(e) color("$GREY") size(small)) ///
    text(1.96 2025.6 "Harmony", placement(e) color("$GREY") size(small)) ///
    xscale(range(2012.5 2028)) xlabel(2013(2)2025, labcolor("$GREY") noticks nogrid) yscale(range(1.2 2)) ///
    ylabel(1.2 "1.2" 1.4 "1.4" 1.6 "1.6" 1.8 "1.8", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
    xtitle("Show year", color("$GREY")) ytitle("Judges' gap (points)", color("$GREY")) legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part9_2_judges_gap.png", replace width(2000)

/* ---- 9F the 2026 tests scored under the 2027 rule: no harmony mark -----------------------------
   Without harmony = (points - 2 x harmony) out of (maximum - 20), minus the same error deduction.
   The movement marks and the error deductions stay as the judges gave them, and the rebuilt score
   has to equal the published one. Winners: classes with 2 or more rides. Top threes: 4 or more.
   A class counts only when every scored ride in it is here and everybody rode the same test.
   Uses the programs p8solve and p8cf from section 8G. ------------------------------------------- */
* US: harmony is the last line of the sheet (coefficient 2)
use "$data/fei_us_marks.dta", clear
quietly keep if yr == 2026 & !missing(mark)
gen m = ustrlower(ustrtrim(movement))
gen double e = -coef * mark if coef < 0 & ustrregexm(m, "error|deduct|penalt|total")
gen byte ln  = coef > 0 & !missing(coef)
quietly duplicates tag sheet k, gen(dup)
bysort sheet: egen byte anydup = max(dup)
quietly drop if anydup > 0
gen double p  = coef * mark if ln
gen double cp = coef if ln
gen long kl = k if ln
bysort sheet: egen long lastk = max(kl)
gen double har = mark if ln & k == lastk & ustrregexm(m, "^harmony") & coef == 2
collapse (sum) pts = p cs = cp e nl = ln (mean) har (first) ride, by(sheet)
gen double mx  = 10 * cs
gen double ded = 100 * e / mx
gen test = string(mx) + "/" + string(nl)
quietly merge m:1 ride using "$data/fei_us_rides.dta", keep(match) keepusing(cls score) nogenerate
keep ride cls score pts mx ded har test
quietly save "$data/part9_noharmony_us_sheets.dta", replace

* Europe: the mark is the first line of the artistic block, the lines after it are deductions
use "$data/fei_eu_marks.dta", clear
quietly keep if yr == 2026 & inlist(section, "technical", "artistic")
quietly merge m:1 eq_ride_id using "$data/fei_eu_tests.dta", keep(match) keepusing(test) nogenerate
egen long tid = group(test)
bysort tid: egen int a1 = min(cond(section == "artistic", movement_no, .))
quietly drop if section == "artistic" & movement_no > a1
keep eq_ride_id position movement_no mark tid a1
tempfile p9eu p9one p9all p9n
quietly save `p9eu'
quietly summarize tid, meanonly
local nt = r(max)
local first 1
forvalues t = 1/`nt' {
    quietly use if tid == `t' using `p9eu', clear
    if missing(a1[1]) continue
    local h = a1[1]
    drop a1
    rename mark mk
    quietly reshape wide mk, i(eq_ride_id position) j(movement_no)
    if _N < 60 continue                                // too few sheets to solve the coefficients
    egen int nomk = rowmiss(mk*)
    quietly drop if nomk > 0
    drop nomk
    quietly merge 1:1 eq_ride_id position using "$data/fei_eu_judges.dta", keep(match) nogenerate
    p8solve mk`h' 2
    assert r(good) == 1
    assert abs(ded) < 0.001 | abs(abs(ded) - 0.5) < 0.001 | abs(abs(ded) - 1) < 0.001 | abs(abs(ded) - 2) < 0.001
    rename mk`h' har
    keep eq_ride_id position tid pts mx ded har
    if `first' == 0 quietly append using `p9all'
    quietly save `p9all', replace
    local first 0
}
use "$data/fei_eu_judges.dta", clear
collapse (count) nj = judge_pct, by(eq_ride_id)
quietly save `p9one'
use `p9all', clear
quietly merge m:1 eq_ride_id using `p9one', keep(match) nogenerate
bysort eq_ride_id: gen int ns = _N
quietly keep if ns == nj                               // every judge of the ride is in
rename eq_ride_id ride
quietly merge m:1 ride using "$data/fei_eu_tests.dta", keep(match) keepusing(section_id score) nogenerate
rename section_id cls
gen test = string(tid)
keep ride cls score pts mx ded har test
quietly save "$data/part9_noharmony_eu_sheets.dta", replace

set seed 2027
quietly postfile P9H str2 place byte row double(b lo hi) using `p9out', replace
foreach d in us eu {
    display as text _newline cond("`d'" == "us", "US SHOWS", "EUROPEAN SHOWS")
    if "`d'" == "us" {
        use "$data/fei_us_rides.dta", clear
    }
    else {
        use "$data/fei_eu_tests.dta", clear
        rename section_id cls
    }
    quietly keep if yr == 2026 & !missing(score)
    collapse (count) nall = score, by(cls)
    quietly save `p9n', replace
    use "$data/part9_noharmony_`d'_sheets.dta", clear
    gen double old = 100 * pts / mx - ded
    gen double new = 100 * (pts - 2 * har) / (mx - 20) - ded
    gen byte hh = !missing(har)
    bysort ride (test): gen byte onet = test[1] == test[_N]
    collapse (mean) old new (min) hh onet (first) cls score test (count) nsh = pts, by(ride)
    quietly keep if hh & onet & !missing(score)
    quietly count if abs(old - score) > 0.002
    display as text "rebuilt score differs from the published one (left out): " r(N)
    quietly drop if abs(old - score) > 0.002
    quietly replace old = round(old, 0.001)
    quietly replace new = round(new, 0.001)
    quietly summarize nsh, meanonly
    display as text "rides " %6.0fc _N ", judges' sheets " %6.0fc r(sum)
    if "`d'" == "us" display as text "Expect: 3,180 and 4,453"
    if "`d'" == "eu" display as text "Expect: 1,180 and 4,374"
    quietly merge m:1 cls using `p9n', keep(match) nogenerate
    bysort cls: gen int nin = _N
    bysort cls (test): gen byte full = nin == nall & test[1] == test[_N]
    quietly save "$data/part9_noharmony_`d'.dta", replace
    p8cf old new
    display as text "average change " %5.3f r(abs) " points (with its sign " %6.3f r(mean) ");  crosses 60% " %3.1f r(c60) ", 63% " %3.1f r(c63) ", 70% " %3.1f r(c70) " in 100 rides"
    display as text "new winner " %3.1f r(win) " in 100 (" r(win_n) " of " r(win_c) " classes);  different top three " %3.1f r(top) " (" r(top_n) " of " r(top_c) "), new order " %3.1f r(ord)
    if "`d'" == "us" display as text "Expect: 0.138 (-0.063); 0.8, 1.2, 0.3"
    if "`d'" == "us" display as text "Expect: new winner 0.5 (3 of 599), top three 4.1 (12 of 293), order 10.9"
    if "`d'" == "eu" display as text "Expect: 0.109 (-0.084); 0.1, 0.6, 0.3"
    if "`d'" == "eu" display as text "Expect: new winner 1.0 (1 of 103), top three 3.5 (3 of 86), order 9.3"
    post P9H ("`d'") (5) (r(win)) (r(win_lo)) (r(win_hi))
    post P9H ("`d'") (4) (r(top)) (r(top_lo)) (r(top_hi))
    * the lines at 60, 63 and 70%: ranges by resampling whole classes
    local rw 3
    foreach t in 60 63 70 {
        use "$data/part9_noharmony_`d'.dta", clear
        gen byte c = (old >= `t') != (new >= `t')
        collapse (sum) c (count) n = old, by(cls)
        gen byte all = 1
        mata: st_matrix("P9C", p9boot("c", "n", "all", 2000))
        post P9H ("`d'") (`rw') (P9C[1, 1]) (P9C[1, 2]) (P9C[1, 3])
        local --rw
    }
}
postclose P9H
use `p9out', clear
gen lab = string(b, "%3.1f")
quietly save "$data/part9_noharmony_results.dta", replace
foreach d in us eu {
    local hd = cond("`d'" == "us", "US shows", "European shows")
    local yl = cond("`d'" == "us", `"5 "New winner" 4 "Different horse in top three" 3 "Ride crosses 60%" 2 "Ride crosses 63%" 1 "Ride crosses 70%""', `"5 " " 4 " " 3 " " 2 " " 1 " ""')
    twoway (rspike lo hi row if place == "`d'", horizontal lcolor("$RUST%60") lwidth(medthick)) ///
           (scatter row b if place == "`d'", mcolor("$RUST") msize(large) mlabel(lab) mlabpos(12) mlabgap(2) mlabcolor("$RUST") mlabsize(medium)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) ///
        xscale(range(0 10)) xlabel(0 5 10, glcolor("$GRID") labcolor("$GREY") noticks) yscale(range(0.5 5.6)) ///
        ylabel(`yl', angle(0) nogrid labcolor("$INK") noticks) xtitle("Out of 100 classes or rides", color("$GREY")) ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p9_3`d', replace) nodraw
}
graph combine p9_3us p9_3eu, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Take harmony off the 2026 tests and}"' `"{fontface "Lora":almost every result stays the same.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Every 2026 test scored again under the 2027 rule, with no collective mark", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("New winner: classes with at least 2 horses. Top three: classes with at least 4. Lines are 95% confidence intervals." "Source: publicly available score sheets from select US shows and European shows, 2026.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part13_4_fei_without_harmony.png", replace width(2000)

/******************************************************************************
  PART 10 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 10  DO TWO JUDGES AGREE ON THE COLLECTIVE MARKS?  (sections 10A-10D)
    10A  How far apart the horses are vs how far apart two judges are     (chart 1, left)
    10B  Do both judges put the same horse on top?                        (chart 1, right)
    10C  Are some judges more generous?                                   (text)
    10D  Same ride: judge at C vs the side, and r / R / FEI vs S judges    (chart 2)
  Sample: Part 0 sheets with all four collective marks (Training-Fourth), on
  rides with two or more judges. No judge is named: judges are only counted.
  10A: each mark minus the class average. Judges = standard deviation between
  judges on the same ride. Horses = what is left of the standard deviation in
  the class once the judges' part is taken out.
  95% ranges in 10A come from drawing rides at random with replacement (200
  draws), so their third decimal can differ from the Python run.
  Judge ratings are as printed on the score sheets (Part 0 saves them); a judge
  with more than one rating in a year gets the highest one.
******************************************************************************/
global GOLD "224 180 106"
use "$data/sheets_part1.dta", clear
keep if !missing(gaits, imp, subm, ridermk) & mmx > 0
keep sheet cls judge year ride gaits imp subm ridermk movpct
gen double mov = movpct / 10
bysort ride: gen nj = _N
keep if nj >= 2
egen long rid  = group(ride)
egen long clid = group(cls)
egen long jid  = group(judge), missing
count
summarize rid, meanonly
display as text "rides: " %8.0fc r(max)
summarize jid, meanonly
display as text "judges: " %8.0fc r(max)
display as text "Expect: 47,308 sheets, 22,002 rides, 240 judges"
gen byte is7 = gaits == 7
summarize is7, meanonly
local p7 = trim(string(100 * r(mean), "%2.0f"))
display as text "share of gaits marks that are a 7: " %5.1f 100 * r(mean) "%.  Expect: 54.4%"
drop is7
quietly save "$data/part10_sheets.dta", replace

* ---- 10A horses vs judges
capture program drop p10sd
program define p10sd, rclass
    * one row per ride: n = judges, x_ = sum, q_ = sum of squares, w_ = squares around the ride's own average
    args b
    tempname N R w q s v
    summarize n, meanonly
    scalar `N' = r(sum)
    scalar `R' = r(N)
    summarize w_`b', meanonly
    scalar `w' = r(sum) / (`N' - `R')
    summarize q_`b', meanonly
    scalar `q' = r(sum)
    summarize x_`b', meanonly
    scalar `s' = r(sum)
    scalar `v' = (`q' - `s' * `s' / `N') / (`N' - 1)
    return scalar horse = sqrt(max(`v' - `w', 0))
    return scalar judge = sqrt(`w')
end
foreach b in gaits imp subm ridermk mov {
    bysort clid: egen double _cm = mean(`b')
    gen double x_`b' = `b' - _cm
    gen double q_`b' = x_`b' * x_`b'
    drop _cm
}
collapse (count) n = x_gaits (sum) x_* q_*, by(rid)
foreach b in gaits imp subm ridermk mov {
    gen double w_`b' = q_`b' - x_`b' * x_`b' / n
}
tempfile p10rides p10draw p10post
quietly save `p10rides'
quietly postfile P10D str8 b double(horse judge) using `p10draw', replace
set seed 11
forvalues r = 1/200 {
    quietly use `p10rides', clear
    bsample
    foreach b in gaits imp subm ridermk mov {
        p10sd `b'
        post P10D ("`b'") (r(horse)) (r(judge))
    }
}
postclose P10D
quietly postfile P10A str8 b double(horse hlo hhi judge jlo jhi) using `p10post', replace
foreach b in gaits imp subm ridermk mov {
    quietly use `p10rides', clear
    p10sd `b'
    local h = r(horse)
    local j = r(judge)
    quietly use `p10draw', clear
    quietly keep if b == "`b'"
    quietly _pctile horse, percentiles(2.5 97.5)
    local hl = r(r1)
    local hh = r(r2)
    quietly _pctile judge, percentiles(2.5 97.5)
    post P10A ("`b'") (`h') (`hl') (`hh') (`j') (r(r1)) (r(r2))
    display as text "`b': horses " %5.3f `h' "  judges " %5.3f `j'
}
postclose P10A
display as text "Expect: gaits 0.257 and 0.322; impulsion 0.315 and 0.342; submission 0.425 and 0.381; rider 0.300 and 0.296; movements 0.326 and 0.201"
use `p10post', clear
list, noobs
quietly save "$data/part10_spread.dta", replace

* ---- 10B same horse on top: classes with exactly two judges and 3+ rides, both judges scored every ride,
*      and each judge gave a single horse the top mark
use "$data/part10_sheets.dta", clear
egen byte _tj = tag(clid jid)
egen byte _tr = tag(clid rid)
bysort clid: egen njc = total(_tj)
bysort clid: egen nr  = total(_tr)
keep if njc == 2 & nr >= 3
egen byte _tjr = tag(clid jid rid)
bysort clid jid: egen njr = total(_tjr)
keep if njr == nr
quietly save "$data/part10_twojudge.dta", replace
tempfile p10top
quietly postfile P10B str8 b long classes double(same luck) using `p10top', replace
foreach b in gaits imp subm ridermk mov {
    use "$data/part10_twojudge.dta", clear
    bysort clid jid: egen double _mx = max(`b')
    quietly keep if `b' == _mx
    quietly bysort clid jid: keep if _N == 1             // a single top horse for this judge
    quietly bysort clid: keep if _N == 2                 // ... and for the other judge
    sort clid jid
    quietly by clid: gen byte same = rid[1] == rid[2]
    quietly by clid: keep if _n == 1
    gen double luck = 1 / nr
    summarize luck, meanonly
    local l = r(mean)
    summarize same, meanonly
    post P10B ("`b'") (r(N)) (r(mean)) (`l')
    display as text "`b': " %6.0fc r(N) " classes, same top horse " %5.1f 100 * r(mean) "%, pure chance " %5.1f 100 * `l' "%"
}
postclose P10B
display as text "Expect gaits:      411 classes, 69.1%, chance 17.3%"
display as text "Expect impulsion:  459 classes, 75.4%, chance 19.4%"
display as text "Expect submission: 531 classes, 66.3%, chance 19.8%"
display as text "Expect rider:      814 classes, 65.1%, chance 18.5%"
display as text "Expect movements:  1,726 classes, 60.2%, chance 17.1%"
use `p10top', clear
quietly save "$data/part10_same_top.dta", replace

* chart 1: two panels
use "$data/part10_spread.dta", clear
gen y = cond(b == "gaits", 5, cond(b == "imp", 4, cond(b == "ridermk", 3, cond(b == "subm", 2, 1))))
gen lh = trim(string(horse, "%4.2f"))
gen lj = trim(string(judge, "%4.2f"))
gen byte left = horse <= judge
twoway (rspike horse judge y, horizontal lcolor("$CTX")) ///
       (rspike hlo hhi y, horizontal lcolor("$GREEN") lwidth(thick)) (rspike jlo jhi y, horizontal lcolor("$RUST") lwidth(thick)) ///
       (scatter y horse if left,  mcolor("$GREEN") msize(large) mlabel(lh) mlabpos(9) mlabcolor("$GREEN")) ///
       (scatter y horse if !left, mcolor("$GREEN") msize(large) mlabel(lh) mlabpos(3) mlabcolor("$GREEN")) ///
       (scatter y judge if left,  mcolor("$RUST")  msize(large) mlabel(lj) mlabpos(3) mlabcolor("$RUST")) ///
       (scatter y judge if !left, mcolor("$RUST")  msize(large) mlabel(lj) mlabpos(9) mlabcolor("$RUST")), ///
    subtitle("Horses in the class vs two judges on one ride", size(medium) color("$INK") pos(11) justification(left)) ///
    ylabel(5 "Gaits" 4 "Impulsion" 3 "Rider" 2 "Submission" 1 "Movements (avg)", angle(0) labcolor("$INK") noticks nogrid) yscale(range(0.5 5.5)) ///
    xlabel(0.2(0.1)0.5, format(%3.1f) grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(0.12 0.5)) ///
    xtitle("How far apart (marks)", color("$GREY")) ytitle("") ///
    legend(order(4 "How far apart the horses are" 6 "How far apart two judges are") rows(2) region(color("$BG") lcolor("$BG"))) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p10_1a, replace) nodraw
use "$data/part10_same_top.dta", clear
gen y = cond(b == "gaits", 5, cond(b == "imp", 4, cond(b == "ridermk", 3, cond(b == "subm", 2, 1))))
gen double pct = 100 * same
gen double lo = pct - 196 * sqrt(same * (1 - same) / classes)
gen double hi = pct + 196 * sqrt(same * (1 - same) / classes)
gen double lk = 100 * luck
gen lab = trim(string(pct, "%2.0f")) + "%"
twoway (rspike lo hi y, horizontal lcolor("$INK") lwidth(thick)) (scatter y lk, msymbol(|) msize(huge) mcolor("$GREY")) ///
       (scatter y pct, mcolor("$INK") msize(large) mlabel(lab) mlabpos(12) mlabcolor("$INK")), ///
    subtitle("Same horse on top?", size(medium) color("$INK") pos(11) justification(left)) ///
    ylabel(5 " " 4 " " 3 " " 2 " " 1 " ", noticks nogrid) yscale(range(0.5 5.5)) ///
    xlabel(0 "0%" 50 "50%" 100 "100%", grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(0 100)) ///
    xtitle("Same top horse from both judges", color("$GREY")) ytitle("") ///
    legend(order(3 "Both judges" 2 "Pure chance") rows(2) region(color("$BG") lcolor("$BG"))) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p10_1b, replace) nodraw
graph combine p10_1a p10_1b, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":On gaits, two judges differ more than the horses do, but they agree on the top mover.}"', size(medium) color("$INK") pos(11) justification(left)) ///
    subtitle("Collective marks in classes with two or more judges", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Left: standard deviation, in marks. `p7'% of gaits marks are a 7. The movements row averages many marks, which narrows the judges' gap." ///
            "Right: classes with exactly two judges and 3+ horses where each judge gave one horse the top mark. Lines are 95% confidence intervals." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(9.6)
quietly graph export "$figs/part10_1_judges_vs_horses.png", replace width(2000)

* ---- 10C are some judges more generous? each judge vs the other judges on the same rides (judges with 300+ sheets)
use "$data/part10_sheets.dta", clear
foreach b in gaits imp subm ridermk {
    bysort rid: egen double _rm = mean(`b')
    gen double v_`b' = (`b' - _rm) * nj / (nj - 1)        // this judge minus the average of the others
    drop _rm
}
collapse (mean) v_* (count) n = v_gaits, by(jid)
keep if n >= 300
count
display as text "Expect: 54 judges"
foreach b in gaits imp subm ridermk {
    quietly summarize v_`b'
    display as text "`b': judges' own averages differ by (standard deviation) " %5.3f r(sd)
}
display as text "Expect: gaits 0.102, impulsion 0.112, submission 0.090, rider 0.102"

* ---- 10D same ride, two judges: C vs the side, then each rating vs an S judge
use "$data/part10_sheets.dta", clear
keep if nj == 2
gen pos = substr(sheet, strrpos(sheet, "_") + 1, .)
merge m:1 judge year using "$data/judge_year_ratings.dta", keep(master match) nogenerate
quietly save "$data/part10_pairs.dta", replace
tempfile p10gap
quietly postfile P10G str4 who str8 b double(est se) long rides using `p10gap', replace
foreach w in C r R FEI {
    use "$data/part10_pairs.dta", clear
    if "`w'" == "C" {
        gen byte one = pos == "C"
        gen byte oth = pos != "C"
    }
    else {
        gen byte one = jrate == "`w'"
        gen byte oth = jrate == "S"
    }
    bysort rid: egen n1 = total(one)
    bysort rid: egen n0 = total(oth)
    quietly keep if n1 == 1 & n0 == 1 & (one == 1 | oth == 1)
    sort rid one
    foreach b in gaits imp subm ridermk mov {
        quietly by rid: gen double d_`b' = `b'[2] - `b'[1] if _n == 1
        quietly summarize d_`b'
        post P10G ("`w'") ("`b'") (r(mean)) (r(sd) / sqrt(r(N))) (r(N))
        display as text "`w' `b': " %6.3f r(mean) " (se " %5.3f r(sd) / sqrt(r(N)) ", " %6.0fc r(N) " rides)"
    }
}
postclose P10G
display as text "Expect C minus side (18,701 rides): gaits 0.008, impulsion -0.011, submission -0.003, rider 0.018, movements 0.002"
display as text "Expect r minus S (1,068 rides): gaits -0.068, impulsion -0.028, submission 0.073, rider 0.011, movements 0.019"
display as text "Expect R minus S (3,796 rides): gaits -0.111, impulsion -0.042, submission -0.016, rider -0.087, movements -0.048"
display as text "Expect FEI minus S (1,670 rides): gaits -0.010, impulsion 0.039, submission -0.011, rider -0.003, movements 0.019"
use `p10gap', clear
quietly save "$data/part10_seat_rating.dta", replace
* chart 2: four panels
gen y = cond(b == "gaits", 5, cond(b == "imp", 4, cond(b == "ridermk", 3, cond(b == "subm", 2, 1))))
gen double lo = est - 1.96 * se
gen double hi = est + 1.96 * se
gen lab = cond(abs(est) < 0.005, "0.00", cond(est > 0, "+", "-") + trim(string(abs(est), "%4.2f")))
gen byte c = cond((lo < 0 & hi > 0) | abs(est) < 0.02, 0, cond(est > 0, 1, -1))      // grey = no clear difference
local gl ""
foreach w in C r R FEI {
    local hd = cond("`w'" == "C", "Judge at C vs the side", "`w' judge vs S judge")
    local yl = cond("`w'" == "C", `"5 "Gaits" 4 "Impulsion" 3 "Rider" 2 "Submission" 1 "Movements""', `"5 " " 4 " " 3 " " 2 " " 1 " ""')
    twoway (rspike lo hi y if who == "`w'" & c == 0, horizontal lcolor("$CTX") lwidth(thick)) (rspike lo hi y if who == "`w'" & c == 1, horizontal lcolor("$GREEN") lwidth(thick)) ///
           (rspike lo hi y if who == "`w'" & c == -1, horizontal lcolor("$RUST") lwidth(thick)) ///
           (scatter y est if who == "`w'" & c == 0, mcolor("$CTX") msize(large) mlabel(lab) mlabpos(12) mlabcolor("$GREY")) ///
           (scatter y est if who == "`w'" & c == 1, mcolor("$GREEN") msize(large) mlabel(lab) mlabpos(12) mlabcolor("$GREEN")) ///
           (scatter y est if who == "`w'" & c == -1, mcolor("$RUST") msize(large) mlabel(lab) mlabpos(12) mlabcolor("$RUST")), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) xline(0, lcolor("$INK") lwidth(thin)) ///
        ylabel(`yl', angle(0) labcolor("$INK") noticks nogrid) yscale(range(0.5 5.7)) ///
        xlabel(-0.1 "-0.1" 0 "0" 0.1 "+0.1", grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(-0.2 0.15)) ///
        xtitle("Difference in marks", color("$GREY")) ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p10_2`w', replace) nodraw
    local gl `gl' p10_2`w'
}
graph combine `gl', rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Where the judge sits makes no difference. R judges give a little less on gaits and rider.}"', size(medium) color("$INK") pos(11) justification(left)) ///
    subtitle("Same ride, two judges: the difference between them in each box (marks)", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Lines are 95% confidence intervals. Grey = no clear difference (the interval includes zero, or the gap is under 0.02 of a mark)." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part10_2_where_they_sit_and_rating.png", replace width(2000)

/******************************************************************************
  PART 11 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 11  WHAT DOES IT ALL MEAN FOR THE 63%?  (sections 11A-11D)
    11A  Share of sheets at 60%+ and 63%+ by the mark in each box          (chart 1)
    11B  Same horse and rider, same level: days just over vs just under     (chart 2)
    11C  How many points of the sheet a 60-62.99% sheet is short of 63%;
         a full mark off every collective box, Training and Third          (text)
    11D  Share of sheets at 60%+ and 63%+ by the horse's usual gaits mark   (chart 3)
  Sample: Part 0 sheets with all four collective marks (Training-Fourth) whose
  box points add up as gaits x1, impulsion x2, submission x2 and two rider
  lines x1 each (this leaves out tests with a harmony line).
  Each judge's sheet counts on its own. The MER itself is not modeled.
  95% ranges in 11B come from drawing horse-and-rider pairs at random with
  replacement (500 draws).
******************************************************************************/
global GOLD "224 180 106"
use "$data/sheets_part1.dta", clear
keep if !missing(gaits, imp, subm, ridermk) & mmx > 0
keep if abs(pts - mpts - (gaits + 2 * imp + 2 * subm + 2 * ridermk)) < 0.6
keep sheet src cls lvl hk rk show_id gaits imp subm ridermk pts mx mpts jpct
count
display as text "Expect: 199,585 sheets"
gen byte m60 = jpct >= 60
gen byte m63 = jpct >= 63
gen byte is7 = gaits == 7
foreach v in m60 m63 is7 {
    summarize `v', meanonly
    display as text "`v': " %5.1f 100 * r(mean) "% of sheets"
}
display as text "Expect: 60%+ 78.9%, 63%+ 56.5%, a 7 on gaits 51.3%"
drop is7
quietly save "$data/part11_sheets.dta", replace

* ---- 11A by the mark in each box (rounded to the nearest quarter; only the rider average is ever between halves)
tempfile p11a
quietly postfile P11A str8 b double mark long n double(s60 s63) using `p11a', replace
foreach b in gaits imp subm ridermk {
    gen double _m = round(4 * `b') / 4
    foreach v in 6 6.5 7 7.5 {
        summarize m60 if _m == `v', meanonly
        local s60 = 100 * r(mean)
        summarize m63 if _m == `v', meanonly
        post P11A ("`b'") (`v') (r(N)) (`s60') (100 * r(mean))
        display as text "`b' `v': 60%+ " %5.1f `s60' "  63%+ " %5.1f 100 * r(mean) "  (" %7.0fc r(N) " sheets)"
    }
    drop _m
}
postclose P11A
display as text "Expect gaits 60%+/63%+:      6 35.8/11.0, 6.5 67.1/33.1, 7 87.3/65.9, 7.5 97.2/90.7"
display as text "Expect impulsion 60%+/63%+:  6 60.6/20.7, 6.5 92.7/68.1, 7 99.1/94.4, 7.5 99.8/99.1"
display as text "Expect submission 60%+/63%+: 6 83.2/40.0, 6.5 98.4/86.0, 7 99.8/98.5, 7.5 100.0/99.8"
display as text "Expect rider 60%+/63%+:      6 40.5/8.9, 6.5 86.4/50.2, 7 99.2/95.1, 7.5 99.8/98.9"
use `p11a', clear
quietly save "$data/part11_by_mark.dta", replace
gen y = 4 - 2 * (mark - 6)                            // 6 on top, 7.5 at the bottom
gen l60 = trim(string(s60, "%3.0f")) + "%"
gen l63 = trim(string(s63, "%3.0f")) + "%"
summarize s60 if b == "gaits" & mark == 6, meanonly
local t60 = trim(string(r(mean), "%2.0f"))
summarize s63 if b == "gaits" & mark == 6, meanonly
local t63 = trim(string(r(mean), "%2.0f"))
local gl ""
foreach b in gaits imp ridermk subm {
    local hd = cond("`b'" == "gaits", "Gaits", cond("`b'" == "imp", "Impulsion", cond("`b'" == "ridermk", "Rider", "Submission")))
    twoway (rspike s63 s60 y if b == "`b'", horizontal lcolor("$GRID") lwidth(vthick)) ///
           (scatter y s60 if b == "`b'", mcolor("$GOLD") msize(large) mlabel(l60) mlabpos(3) mlabcolor("$INK")) ///
           (scatter y s63 if b == "`b'", mcolor("$GREEN") msize(large) mlabel(l63) mlabpos(9) mlabcolor("$GREEN")), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) ///
        ylabel(4 "6" 3 "6.5" 2 "7" 1 "7.5", angle(0) labcolor("$INK") noticks nogrid) yscale(range(0.5 4.5)) ///
        xlabel(0 "0%" 25 "25%" 50 "50%" 75 "75%" 100 "100%", grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(-6 114)) ///
        xtitle("Share of judges' sheets", color("$GREY")) ytitle("Mark in that box", color("$GREY")) ///
        legend(order(3 "Reached 63% or more" 2 "Reached 60% or more") rows(1) region(color("$BG") lcolor("$BG"))) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p11_1`b', replace) nodraw
    local gl `gl' p11_1`b'
}
graph combine `gl', rows(2) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":With a 6 on gaits, `t60'% of tests reach 60%. `t63'% reach 63%.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of judges' sheets that reached each score, by the mark in each collective box", size(small) color("$GREY") pos(11) justification(left)) ///
    caption("Rider = the two rider lines averaged, rounded to the nearest quarter. The boxes partly sum up the test, so they rise with the score." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(11)
quietly graph export "$figs/part11_1_odds_of_60_and_63.png", replace width(2000)

* ---- 11B same horse and rider at the same level: 2+ sheets just under the bar and 2+ just over it
use "$data/part11_sheets.dta", clear
egen long pl = group(hk rk lvl), missing
gen double pp_mov   = 100 * mpts / mx                 // each part's points of the final %
gen double pp_gaits = 100 * gaits / mx
gen double pp_imp   = 100 * 2 * imp / mx
gen double pp_subm  = 100 * 2 * subm / mx
gen double pp_rider = 100 * 2 * ridermk / mx
quietly save "$data/part11_pairs_base.dta", replace
tempfile p11b
quietly postfile P11B int bar str8 part double(est lo hi share) long(pairs sheets) using `p11b', replace
foreach bar in 63 60 {
    use "$data/part11_pairs_base.dta", clear
    keep if inrange(jpct, `bar' - 3, `bar' - 0.001) | inrange(jpct, `bar', `bar' + 2.999)
    gen byte made = jpct >= `bar'
    gen byte under = 1 - made
    bysort pl: egen n1 = total(made)
    bysort pl: egen n0 = total(under)
    quietly keep if n1 >= 2 & n0 >= 2
    quietly count
    local ns = r(N)
    collapse (mean) pp_* jpct gaits imp subm ridermk, by(pl made)
    foreach v of varlist pp_* jpct gaits imp subm ridermk {
        quietly bysort pl (made): gen double d_`v' = `v'[2] - `v'[1]
    }
    quietly bysort pl: keep if _n == 1
    quietly count
    local np = r(N)
    display as text "bar `bar'%: " %6.0fc `np' " pairs, " %7.0fc `ns' " sheets"
    foreach v in gaits imp subm ridermk {
        summarize d_`v', meanonly
        display as text "   mark change `v' " %6.3f r(mean)
    }
    keep pl d_pp_* d_jpct
    tempfile p11d`bar' p11bs`bar'
    quietly save `p11d`bar''
    quietly postfile P11S str8 part double m using `p11bs`bar'', replace
    set seed 3
    forvalues r = 1/500 {
        quietly use `p11d`bar'', clear
        bsample
        foreach p in pp_mov pp_gaits pp_imp pp_subm pp_rider jpct {
            summarize d_`p', meanonly
            post P11S ("`p'") (r(mean))
        }
    }
    postclose P11S
    quietly use `p11d`bar'', clear
    summarize d_jpct, meanonly
    local tot = r(mean)
    foreach p in pp_mov pp_gaits pp_imp pp_subm pp_rider jpct {
        quietly use `p11d`bar'', clear
        summarize d_`p', meanonly
        local e = r(mean)
        quietly use `p11bs`bar'', clear
        quietly keep if part == "`p'"
        quietly _pctile m, percentiles(2.5 97.5)
        post P11B (`bar') ("`p'") (`e') (r(r1)) (r(r2)) (100 * `e' / `tot') (`np') (`ns')
        display as text "   `p': +" %5.3f `e' " points (" %5.1f 100 * `e' / `tot' "%)"
    }
}
postclose P11B
display as text "Expect 63 (4,651 pairs, 35,880 sheets): total 2.750; movements 2.207 (80.3%), gaits 0.049 (1.8%), impulsion 0.151 (5.5%), submission 0.196 (7.1%), rider 0.147 (5.3%)"
display as text "Expect 63 marks: gaits 0.139, impulsion 0.231, submission 0.307, rider 0.225"
display as text "Expect 60 (2,951 pairs, 22,253 sheets): total 2.776; movements 2.238 (80.6%), gaits 0.046 (1.7%), impulsion 0.133 (4.8%), submission 0.222 (8.0%), rider 0.136 (4.9%)"
display as text "Expect 60 marks: gaits 0.140, impulsion 0.209, submission 0.354, rider 0.213"
use `p11b', clear
list, noobs sepby(bar)
quietly save "$data/part11_where_points.dta", replace
* chart 2
summarize share if bar == 63 & part == "pp_mov", meanonly
local smov = trim(string(r(mean), "%2.0f"))
summarize share if bar == 63 & part == "pp_gaits", meanonly
local sgai = trim(string(r(mean), "%2.0f"))
summarize pairs if bar == 63, meanonly
local np = trim(string(r(max), "%6.0fc"))
keep if bar == 63 & part != "jpct"
gen y = cond(part == "pp_mov", 5, cond(part == "pp_subm", 4, cond(part == "pp_imp", 3, cond(part == "pp_rider", 2, 1))))
gen lab = "+" + trim(string(est, "%4.2f")) + " points (" + trim(string(share, "%2.0f")) + "%)"
twoway (rspike lo hi y if part != "pp_gaits", horizontal lcolor("$GREEN") lwidth(thick)) (rspike lo hi y if part == "pp_gaits", horizontal lcolor("$RUST") lwidth(thick)) ///
       (scatter y est if part != "pp_gaits", mcolor("$GREEN") msize(vlarge) mlabel(lab) mlabpos(3) mlabgap(2) mlabcolor("$INK")) ///
       (scatter y est if part == "pp_gaits", mcolor("$RUST") msize(vlarge) mlabel(lab) mlabpos(3) mlabgap(2) mlabcolor("$INK")), ///
    title(`"{fontface "Lora":From a 62 day to a 63 day: `smov'% of the extra points are in the movements. Gaits adds `sgai'%.}"', size(medlarge) color("$INK") pos(11) justification(left)) ///
    subtitle("Same horse and rider at the same level: days scoring 60-62.99% vs days scoring 63-65.99%", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("`np' horse-and-rider pairs with 2+ sheets of each. Points of final score = percentage points. Lines are 95% confidence intervals." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    ylabel(5 "Movements" 4 "Submission" 3 "Impulsion" 2 "Rider" 1 "Gaits", angle(0) labcolor("$INK") noticks nogrid) yscale(range(0.5 5.5)) ///
    xlabel(0 "0" 0.5 "+0.5" 1 "+1.0" 1.5 "+1.5" 2 "+2.0", grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(0 3)) ///
    xtitle("Extra points of final score", color("$GREY")) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part11_2_where_the_63_comes_from.png", replace width(2000)

* ---- 11C how close is a 62?
use "$data/part11_sheets.dta", clear
keep if inrange(jpct, 60, 62.999)
gen double short   = 0.63 * mx - pts                  // points of the sheet
gen double shortpp = 100 * short / mx                 // points of final score
quietly summarize short, detail
display as text "60-62.99% sheets, median short of 63%: " %5.2f r(p50) " points of the sheet"
quietly summarize shortpp, detail
display as text "   = " %5.2f r(p50) " points of final score"
quietly summarize short if jpct >= 62, detail
display as text "62-62.99% sheets, median short of 63%: " %5.2f r(p50) " points of the sheet"
display as text "Expect: 4.70, 1.41 and 1.70"
* a full mark off every collective box (gaits x1, impulsion x2, submission x2, two rider lines x1 = 7 points of the sheet), by level
use "$data/part11_sheets.dta", clear
gen double fm = 100 * 7 / mx                          // points of final score
foreach l in 1 4 {
    quietly summarize mx if lvl == `l', detail
    local m = r(p50)
    quietly summarize fm if lvl == `l', detail
    display as text "level `l': typical sheet " %4.0f `m' " points; a full mark off every collective box = " %5.2f r(p50) " points of final score"
}
display as text "Expect: Training 250 points, 2.80; Third 390 points, 1.79"

* ---- 11D the horse's usual gaits mark = its average at its OTHER shows (3+ sheets elsewhere)
use "$data/part11_sheets.dta", clear
gen show = cond(src == "srA", "h" + show_id, substr(cls, 1, strpos(cls, "_") - 1))
bysort hk: egen double hs = total(gaits)
bysort hk: gen long hn = _N
bysort hk show: egen double ss = total(gaits)
bysort hk show: gen long sn = _N
keep if hn - sn >= 3
gen double usual = (hs - ss) / (hn - sn)
gen byte band = cond(usual < 6.25, 1, cond(usual < 6.75, 2, cond(usual < 7.25, 3, 4)))
egen byte _th = tag(hk)
quietly count if _th
display as text %7.0fc _N " sheets, " %7.0fc r(N) " horses.  Expect: 170,496 sheets, 11,596 horses"
* the same sheet with only the gaits box changed to a 7 (it counts x1)
gen byte g7 = jpct + 100 * (7 - gaits) / mx >= 63
collapse (mean) m60 m63 g7 (count) n = m60, by(band)
foreach v in m60 m63 g7 {
    replace `v' = 100 * `v'
}
format m60 m63 g7 %5.1f
list, noobs
display as text "Expect 60%+:                 46.7, 66.4, 83.8, 95.2"
display as text "Expect 63%+:                 21.0, 38.0, 62.1, 85.9"
display as text "Expect 63%+ if gaits were 7: 22.2, 39.0, 62.5, 85.9"
quietly save "$data/part11_by_usual_gaits.dta", replace
* chart 3
gen y = 5 - band
gen l60 = trim(string(m60, "%3.0f")) + "%"
gen l63 = trim(string(m63, "%3.0f")) + "%"
local t60 = l60[1]
local t63 = l63[1]
twoway (rspike m63 m60 y, horizontal lcolor("$GRID") lwidth(vthick)) ///
       (scatter y m60, mcolor("$GOLD") msize(vlarge) mlabel(l60) mlabpos(3) mlabcolor("$INK")) ///
       (scatter y m63, mcolor("$GREEN") msize(vlarge) mlabel(l63) mlabpos(9) mlabcolor("$GREEN")), ///
    title(`"{fontface "Lora":A usual 6 mover reaches 60% on `t60' of its tests, and 63% on `t63'.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of tests that reached each score. Horses grouped by their usual gaits mark", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Usual gaits mark = the horse's average gaits mark at its other shows (3+ sheets). Test = one judge's sheet." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    ylabel(4 "About 6" 3 "About 6.5" 2 "About 7" 1 "7.5 or more", angle(0) labcolor("$INK") noticks nogrid) yscale(range(0.5 4.5)) ///
    xlabel(0 "0%" 25 "25%" 50 "50%" 75 "75%" 100 "100%", grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(0 106)) ///
    xtitle("Share of tests", color("$GREY")) ytitle("Horse's usual gaits mark", color("$GREY")) ///
    legend(order(3 "Reached 63% or more" 2 "Reached 60% or more") rows(1) region(color("$BG") lcolor("$BG"))) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part11_3_usual_gaits_60_and_63.png", replace width(2000)

/******************************************************************************
  PART 12 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 12  SHOULD THE MER USE ONE OF THE COLLECTIVES INSTEAD?  (sections 12A-12E)
    12A  Same rider, different horse (and same horse, different rider):
         how much of each mark stays with the rider                        (chart 1)
    12B  Same rider and level: a horse that usually gets a full mark more
         on gaits, what happens to the rider mark and the final score       (text)
    12C  Bars on each box as strict as 63%, by the horse's usual gaits      (chart 2, main)
    12D  Two judges on the same ride: how closely each mark lines up        (chart 3)
    12E  Riders (5+ sheets at a level): would an equally strict bar on a
         box's average pass the same riders as a usual 63%?                 (text)
  Sample: the Part 11 sheets (all four collective marks, box points add up as
  gaits x1, impulsion x2, submission x2, two rider lines x1 each) with a usable
  rider and horse name. Rider mark = the two rider lines averaged.
  12A: every mark is first taken as the difference from the level x year
  average. For each rider at a level who shows 2+ horses, every two sheets from
  different shows, different judges and within 365 days are a pair. "How alike"
  = the average product of the two sheets' marks, for pairs on the same horse
  and pairs on different horses. Share kept = (sum over riders of the
  different-horse number) / (sum of the same-horse number); riders need both
  kinds of pairs. Same horse, different rider = the same with roles swapped.
  95% ranges come from drawing riders (horses) at random with replacement
  (400 draws), so their third decimal can differ from the Python run.
  12C: equally strict bar = the mark that the same share of sheets reach as
  reach 63%. Sheets exactly at that mark count as part-passing, so the share
  is exactly the 63% share. Usual gaits mark = the horse's average gaits mark
  at its OTHER shows (3+ sheets elsewhere), as in 11D.
  The cover (social_part12_rider_mark_takeaway.png) is chart 2 with another
  headline and is made in Python only.
******************************************************************************/
global GOLD "224 180 106"
use "$data/sheets_part1.dta", clear
keep if !missing(gaits, imp, subm, ridermk) & mmx > 0
keep if abs(pts - mpts - (gaits + 2 * imp + 2 * subm + 2 * ridermk)) < 0.6
keep if ustrlen(rk) > 3 & ustrlen(hk) > 1 & !inlist(rk, "nan", "none") & !inlist(hk, "nan", "none")
keep sheet src cls cj ride judge lvl year date show_id hk rk gaits imp subm ridermk jpct
gen show = cond(src == "srA", "h" + show_id, substr(cls, 1, strpos(cls, "_") - 1))
count
egen byte _tr = tag(rk)
egen byte _th = tag(hk)
quietly count if _tr
local nr = r(N)
quietly count if _th
display as text "riders " %7.0fc `nr' ", horses " %7.0fc r(N)
display as text "Expect: 199,581 sheets, 15,940 riders, 20,767 horses (Stata drops 2 singleton sheets, see Part 11)"
drop _tr _th
foreach o in jpct ridermk gaits subm imp {
    bysort lvl year: egen double _m = mean(`o')
    gen double z_`o' = `o' - _m
    drop _m
}
* the horse's usual gaits mark at its OTHER shows (3+ sheets elsewhere)
bysort hk: egen double _hs = total(gaits)
by hk: gen long _hn = _N
bysort hk show: egen double _ss = total(gaits)
by hk show: gen long _sn = _N
gen double ug = (_hs - _ss) / (_hn - _sn) if _hn - _sn >= 3
drop _hs _hn _ss _sn
gen byte band = cond(missing(ug), ., cond(ug < 6.25, 1, cond(ug < 6.75, 2, cond(ug < 7.25, 3, 4))))
quietly save "$data/part12_sheets.dta", replace

* ---- 12A how much of each mark stays with the rider (and with the horse)
capture program drop p12kept
program define p12kept
    args unit other tag
    use "$data/part12_sheets.dta", clear
    egen long u = group(`unit' lvl)
    egen long cl = group(`unit')
    egen long oid = group(`other')
    bysort u oid: gen byte _t = _n == 1
    by u: egen int nother = total(_t)
    quietly keep if nother >= 2
    egen long sid = group(show)
    egen long jid = group(judge)
    keep u cl oid sid jid date z_*
    gen long i = _n
    tempfile L
    quietly save `L'
    rename (oid sid jid date i) (oid2 sid2 jid2 date2 i2)
    rename z_* y_*
    quietly joinby u using `L'
    quietly keep if i < i2 & sid != sid2 & jid != jid2 & abs(date - date2) <= 365
    gen byte same = oid == oid2
    foreach o in jpct ridermk gaits subm imp {
        gen double p_`o' = z_`o' * y_`o'
    }
    collapse (mean) p_* (count) n = i (first) cl, by(u same)
    bysort u: keep if _N == 2                  // units with both kinds of pairs
    quietly count if same
    local nu = r(N)
    quietly summarize n if same
    local ns = r(sum)
    quietly summarize n if !same
    display as text "`tag': " %6.0fc `nu' " units; sheet pairs same " %8.0fc `ns' ", different " %8.0fc r(sum)
    * cluster sums, then the share kept and its 95% range
    collapse (sum) p_*, by(cl same)
    reshape wide p_jpct p_ridermk p_gaits p_subm p_imp, i(cl) j(same)
    foreach v of varlist p_* {
        quietly replace `v' = 0 if missing(`v')
    }
    tempfile B
    tempname PB
    quietly postfile `PB' double(jpct ridermk gaits subm imp) using `B', replace
    forvalues r = 1/400 {
        preserve
        bsample
        foreach o in jpct ridermk gaits subm imp {
            quietly summarize p_`o'0, meanonly
            local c = r(sum)
            quietly summarize p_`o'1, meanonly
            local k_`o' = `c' / r(sum)
        }
        post `PB' (`k_jpct') (`k_ridermk') (`k_gaits') (`k_subm') (`k_imp')
        restore
    }
    postclose `PB'
    foreach o in jpct ridermk gaits subm imp {
        quietly summarize p_`o'0, meanonly
        local c = r(sum)
        quietly summarize p_`o'1, meanonly
        local k_`o' = `c' / r(sum)
    }
    quietly use `B', clear
    tempfile K
    tempname PK
    quietly postfile `PK' str8 tag str8 mark double(kept lo hi) using `K', replace
    foreach o in jpct ridermk gaits subm imp {
        _pctile `o', percentiles(2.5 97.5)
        post `PK' ("`tag'") ("`o'") (`k_`o'') (r(r1)) (r(r2))
        display as text "   `o': kept " %5.3f `k_`o'' "  (95% range " %5.3f r(r1) " to " %5.3f r(r2) ")"
    }
    postclose `PK'
    quietly use `K', clear
    quietly save "$data/part12_kept_`tag'.dta", replace
end
set seed 12
p12kept rk hk A
display as text "Expect A (same rider, other horse): 3,284 units; pairs same 145,166, different 117,421"
display as text "Expect A kept: final 0.727, rider 0.817, gaits 0.569, submission 0.644, impulsion 0.692"
p12kept hk rk B
display as text "Expect B (same horse, other rider): 2,405 units; pairs same 74,013, different 42,622"
display as text "Expect B kept: final 0.391, rider 0.267, gaits 0.746, submission 0.363, impulsion 0.515"
* chart 1
use "$data/part12_kept_A.dta", clear
gen y = cond(mark == "ridermk", 5, cond(mark == "jpct", 4, cond(mark == "imp", 3, cond(mark == "subm", 2, 1))))
foreach v in kept lo hi {
    replace `v' = 100 * `v'
}
gen lab = trim(string(kept, "%3.0f")) + "%"
twoway (rspike lo hi y if mark == "ridermk", horizontal lcolor("$GREEN") lwidth(vthick)) ///
       (rspike lo hi y if mark == "jpct", horizontal lcolor("$RUST") lwidth(vthick)) ///
       (rspike lo hi y if mark == "subm", horizontal lcolor("$GOLD") lwidth(vthick)) ///
       (rspike lo hi y if inlist(mark, "imp", "gaits"), horizontal lcolor("$CTX") lwidth(vthick)) ///
       (scatter y kept if mark == "ridermk", mcolor("$GREEN") msize(vlarge) mlabel(lab) mlabpos(12) mlabcolor("$GREEN") mlabsize(medlarge)) ///
       (scatter y kept if mark == "jpct", mcolor("$RUST") msize(vlarge) mlabel(lab) mlabpos(12) mlabcolor("$RUST") mlabsize(medlarge)) ///
       (scatter y kept if mark == "subm", mcolor("$GOLD") msize(vlarge) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(medlarge)) ///
       (scatter y kept if inlist(mark, "imp", "gaits"), mcolor("$CTX") msize(vlarge) mlabel(lab) mlabpos(12) mlabcolor("$INK") mlabsize(medlarge)), ///
    title(`"{fontface "Lora":The rider mark depends a bit less on the horse}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("How much of each mark stays with the rider when they show a different horse at the same level", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("How alike a rider's marks are on two different horses, as a share of how alike they are on the same horse (different shows and judges, within a year)." ///
            "Rider = the two rider lines averaged. Riders' horses are often similar, which probably lifts all five. Lines show 95% ranges." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    ylabel(5 "Rider mark" 4 "Final score" 3 "Impulsion" 2 "Submission" 1 "Gaits mark", angle(0) labcolor("$INK") noticks nogrid) yscale(range(0.5 5.6)) ///
    xlabel(0 "0%" 25 "25%" 50 "50%" 75 "75%" 100 "100%", grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(0 100)) ///
    xtitle("Share of the mark that stays with the rider", color("$GREY")) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part12_1_same_rider_different_horse.png", replace width(2000)

* ---- 12B same rider and level: a horse that usually gets a full mark more on gaits
use "$data/part12_sheets.dta", clear
keep if !missing(ug)
egen long rl = group(rk lvl)
bysort rl hk: gen byte _t = _n == 1
by rl: egen int nh = total(_t)
keep if nh >= 2
egen long rkid = group(rk)
egen byte _tr = tag(rk)
quietly count if _tr
display as text %7.0fc _N " sheets, " %6.0fc r(N) " riders.  Expect: 72,213 sheets, 2,723 riders"
foreach y in jpct ridermk {
    fereg `y' ug, absorb(cj rl) cluster(rkid)
    display as text "`y': " %6.3f _b[_d_ug] " per full mark of usual gaits (se " %5.3f _se[_d_ug] ")"
}
display as text "Expect: final score 3.448 (se 0.128), rider mark 0.280 (se 0.013); se can differ a little (Stata's small-sample factor)"

* ---- 12C bars as strict as 63%, by the horse's usual gaits
use "$data/part12_sheets.dta", clear
gen double b_jpct = jpct >= 63
quietly summarize b_jpct, meanonly
local p = r(mean)
local k = round(r(sum))
display as text "share of sheets at 63%+: " %5.1f 100 * `p' "%.  Expect: 56.5%"
foreach o in gaits imp subm ridermk {
    gen long _v = round(1000 * `o')
    gsort -_v
    local c = _v[`k']
    quietly count if _v > `c'
    local hi = r(N) / _N
    quietly count if _v >= `c'
    local lo = r(N) / _N
    local w = (`p' - `hi') / (`lo' - `hi')
    gen double b_`o' = cond(_v > `c', 1, cond(_v == `c', `w', 0))
    display as text "`o': bar at " %5.3f `c' / 1000 " (sheets exactly there count " %4.2f `w' ")"
    drop _v
}
display as text "Expect bars: gaits 7 (0.81), impulsion 6.5 (0.82), submission 6 (0.29), rider 6.5 (0.51)"
quietly save "$data/part12_bars.dta", replace
preserve
keep if !missing(band)
egen byte _th = tag(hk)
quietly count if _th
display as text %7.0fc _N " sheets, " %6.0fc r(N) " horses with a usual gaits mark.  Expect: 170,498 sheets, 11,596 horses"
collapse (mean) b_jpct b_gaits b_imp b_subm b_ridermk, by(band)
foreach v of varlist b_* {
    replace `v' = 100 * `v'
}
format b_* %5.1f
list, noobs
display as text "Expect about 6 (final, gaits, impulsion, submission, rider):   21.0 14.7 18.4 32.4 25.9"
display as text "Expect about 6.5:                                               38.0 34.6 36.6 44.7 40.3"
display as text "Expect about 7:                                                 62.1 63.8 62.5 60.1 61.0"
display as text "Expect 7.5 or more:                                             85.9 86.2 87.4 77.4 84.3"
restore
* 95% ranges for chart 2: draw horses at random with replacement within each band (500 draws)
set seed 1263
tempfile p12c
tempname PC
quietly postfile `PC' byte band str8 mark double(v lo hi) using `p12c', replace
forvalues b = 1/4 {
    quietly use "$data/part12_bars.dta", clear
    quietly keep if band == `b'
    collapse (sum) b_jpct b_ridermk b_subm (count) n = b_jpct, by(hk)
    foreach o in jpct ridermk subm {
        quietly summarize b_`o', meanonly
        local s = r(sum)
        quietly summarize n, meanonly
        local v_`o' = `s' / r(sum)
    }
    tempfile D
    tempname PD
    quietly postfile `PD' double(jpct ridermk subm) using `D', replace
    forvalues r = 1/500 {
        preserve
        bsample
        quietly summarize n, meanonly
        local nn = r(sum)
        foreach o in jpct ridermk subm {
            quietly summarize b_`o', meanonly
            local d_`o' = r(sum) / `nn'
        }
        post `PD' (`d_jpct') (`d_ridermk') (`d_subm')
        restore
    }
    postclose `PD'
    quietly use `D', clear
    foreach o in jpct ridermk subm {
        _pctile `o', percentiles(2.5 97.5)
        post `PC' (`b') ("`o'") (100 * `v_`o'') (100 * r(r1)) (100 * r(r2))
    }
}
postclose `PC'
use `p12c', clear
quietly save "$data/part12_bars_by_mover.dta", replace
list, noobs sepby(band)
* chart 2
gen x = band + cond(mark == "jpct", -0.22, cond(mark == "subm", 0.22, 0))
gen lab = trim(string(v, "%3.0f")) + "%"
twoway (rspike lo hi x if mark == "jpct", lcolor("$RUST") lwidth(vthick)) ///
       (rspike lo hi x if mark == "ridermk", lcolor("$GREEN") lwidth(vthick)) ///
       (rspike lo hi x if mark == "subm", lcolor("$GOLD") lwidth(vthick)) ///
       (scatter v x if mark == "jpct", mcolor("$RUST") msize(vlarge) mlabel(lab) mlabpos(12) mlabgap(4) mlabcolor("$RUST") mlabsize(medium)) ///
       (scatter v x if mark == "ridermk", mcolor("$GREEN") msize(vlarge) mlabel(lab) mlabpos(12) mlabgap(4) mlabcolor("$GREEN") mlabsize(medium)) ///
       (scatter v x if mark == "subm", mcolor("$GOLD") msize(vlarge) mlabel(lab) mlabpos(12) mlabgap(4) mlabcolor("$INK") mlabsize(medium)), ///
    title(`"{fontface "Lora":A submission bar would help the 6 movers most}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Share of tests that clear each bar, by the horse's usual gaits mark", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("The rider and submission bars are set so that the same share of all tests clear them as clear 63% (about a 6.5 to 6.75 on rider, a bit above a 6 on submission)." ///
            "Usual gaits mark = the horse's average at its other shows. Lines show 95% ranges." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    xlabel(1 "About 6" 2 "About 6.5" 3 "About 7" 4 "7.5 or more", labcolor("$INK") noticks nogrid) xscale(range(0.5 4.5)) ///
    ylabel(0 "0%" 25 "25%" 50 "50%" 75 "75%" 100 "100%", angle(0) glcolor("$GRID") labcolor("$GREY") noticks) yscale(range(0 100)) ///
    xtitle("The horse's usual gaits mark", color("$GREY")) ytitle("Share of tests that clear the bar", color("$GREY")) ///
    legend(order(4 "A 63% final score" 5 "An equally strict rider mark" 6 "An equally strict submission mark") rows(1) region(color("$BG") lcolor("$BG"))) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part12_2_who_clears_each_bar.png", replace width(2000)

* ---- 12D two judges on the same ride (the first two sheets of each ride, by sheet id)
use "$data/part12_sheets.dta", clear
keep if !missing(ride)
sort ride sheet
by ride: keep if _n <= 2
by ride: keep if _N == 2
by ride: gen byte k = _n
keep ride k jpct gaits imp subm ridermk
quietly reshape wide jpct gaits imp subm ridermk, i(ride) j(k)
display as text %7.0fc _N " rides with two judges.  Expect: 21,404"
tempfile p12d
tempname PJ
quietly postfile `PJ' str8 mark double r using `p12d', replace
foreach o in jpct subm ridermk imp gaits {
    quietly correlate `o'1 `o'2
    post `PJ' ("`o'") (r(rho))
    display as text "`o': " %5.3f r(rho)
}
postclose `PJ'
display as text "Expect: final 0.802, gaits 0.491, impulsion 0.583, submission 0.641, rider 0.628"
use `p12d', clear
quietly save "$data/part12_two_judges.dta", replace
gen y = 6 - _n
gen zero = 0
gen lab = string(r, "%4.2f")
twoway (rspike zero r y if mark == "jpct", horizontal lcolor("$RUST%35") lwidth(medthick)) ///
       (rspike zero r y if mark == "subm", horizontal lcolor("$GOLD%35") lwidth(medthick)) ///
       (rspike zero r y if mark == "ridermk", horizontal lcolor("$GREEN%35") lwidth(medthick)) ///
       (rspike zero r y if inlist(mark, "imp", "gaits"), horizontal lcolor("$CTX%35") lwidth(medthick)) ///
       (scatter y r if mark == "jpct", mcolor("$RUST") msize(vlarge) mlabel(lab) mlabpos(3) mlabcolor("$RUST") mlabsize(medlarge)) ///
       (scatter y r if mark == "subm", mcolor("$GOLD") msize(vlarge) mlabel(lab) mlabpos(3) mlabcolor("$INK") mlabsize(medlarge)) ///
       (scatter y r if mark == "ridermk", mcolor("$GREEN") msize(vlarge) mlabel(lab) mlabpos(3) mlabcolor("$GREEN") mlabsize(medlarge)) ///
       (scatter y r if inlist(mark, "imp", "gaits"), mcolor("$CTX") msize(vlarge) mlabel(lab) mlabpos(3) mlabcolor("$INK") mlabsize(medlarge)), ///
    title(`"{fontface "Lora":Two judges agree less on any one box than on the final score}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("How closely two judges' marks on the same ride line up (1 = perfect agreement)", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Correlation between two judges' marks on the same ride, rides scored by two or more judges. Rider = the two rider lines averaged." ///
            "The final score adds up 20 to 30 marks, so differences between judges partly wash out." ///
            "Source: publicly available score sheets from select recognized US shows, 2013-2026, Training to Fourth Level.", size(vsmall) color("$GREY") pos(7)) ///
    ylabel(5 "Final score" 4 "Submission" 3 "Rider mark" 2 "Impulsion" 1 "Gaits mark", angle(0) labcolor("$INK") noticks nogrid) yscale(range(0.5 5.5)) ///
    xlabel(0(0.25)1, format(%4.2f) grid glcolor("$GRID") labcolor("$GREY") noticks) xscale(range(0 1.05)) ///
    xtitle("Correlation between two judges", color("$GREY")) ytitle("") legend(off) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part12_3_two_judges_agree.png", replace width(2000)

* ---- 12E riders at a level with 5+ sheets: usual 63% vs an equally strict bar on a box's average
use "$data/part12_sheets.dta", clear
collapse (mean) jpct gaits imp subm ridermk (count) n = jpct, by(rk lvl)
keep if n >= 5
gen byte m = jpct >= 63
quietly summarize m
local k = r(sum)
display as text %7.0fc _N " riders x level; usual 63%+ " %5.1f 100 * r(mean) "%.  Expect: 13,625, 55.8%"
foreach o in gaits imp subm ridermk {
    gsort -`o'
    scalar c12 = `o'[`k']                              // a scalar keeps full precision
    gen byte s_`o' = (`o' >= scalar(c12)) == m
    quietly summarize s_`o', meanonly
    display as text "`o' bar " %5.3f scalar(c12) ": same answer as the usual 63% for " %5.1f 100 * r(mean) "% of riders"
}
display as text "Expect same answer: gaits 76.8%, impulsion 86.0%, submission 87.5%, rider 86.0%"

/******************************************************************************
  PART 13 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 13  WHAT HAPPENS IF WE REMOVE THE COLLECTIVES?  (sections 13A-13F)
    13A  Read the Training to Fourth sheets of 2023-2026 again, with the error
         deductions, and score every ride without the collective marks
    13B  New winners, new top threes, average change               (chart 1, cover)
    13C  Which classes change: winning margin and class size       (text)
    13D  A different judge against no collective marks             (chart 2)
    13E  60% and 63% by level, by gaits mark, and the breed gap    (chart 3)
    13F  The FEI tests                                             (chart 4: section 9F)
  New score = (points - collective points) / (maximum - collective maximum), minus
  the same error deduction. The movement marks and their coefficients stay exactly
  as the judges gave them. A = no gaits mark; C = no collective marks at all.
  2023-2026 = the current tests. Only rides where every sheet has one gaits, one
  impulsion and one submission line and at least one rider line, all judges scored
  the same test, and the rebuilt score equals the published one.
  A class counts only when every scored ride in it is in and everybody rode the same
  test. Winners: 2 or more rides. Top threes: 4 or more. Ties share the better place,
  and a new winner means that no horse that was first is still first.
  This section reads the raw files itself, because Part 0 leaves the error deductions out.
******************************************************************************/
* mean of a 0/1 column in percent, with a 95% range from resampling the rows (classes)
capture mata: mata drop p13pct() p13boot()
mata:
real scalar p13pct(real colvector x, real scalar p)
{
    real colvector s
    real scalar h, lo, hi
    s  = sort(x, 1)
    h  = (rows(s) - 1) * p + 1
    lo = floor(h)
    hi = min((lo + 1, rows(s)))
    return(s[lo] + (h - lo) * (s[hi] - s[lo]))
}
real rowvector p13boot(string scalar v, string scalar touse, real scalar reps)
{
    real colvector x, B
    real scalar i, n
    x = st_data(., v, touse)
    n = rows(x)
    if (reps == 0) return((100 * mean(x), ., ., sum(x), n))
    B = J(reps, 1, .)
    for (i = 1; i <= reps; i++) {
        B[i] = mean(x[runiformint(n, 1, 1, n)])
    }
    return((100 * mean(x), 100 * p13pct(B, 0.025), 100 * p13pct(B, 0.975), sum(x), n))
}
end
* rides in memory (cls, full, `old', `new') -> what changes; reps = resampling draws (0 = no range)
capture program drop p13cf
program define p13cf, rclass
    args old new reps
    preserve
    gen double chg  = `new' - `old'
    gen double achg = abs(chg)
    quietly summarize achg, meanonly
    return scalar abs = r(mean)
    quietly summarize chg, meanonly
    return scalar mean = r(mean)
    foreach t in 60 63 {
        gen byte c`t' = (`old' >= `t') != (`new' >= `t')
        gen byte u`t' = `old' < `t' & `new' >= `t'
        quietly summarize c`t', meanonly
        return scalar c`t' = 100 * r(mean)
        quietly summarize u`t', meanonly
        return scalar u`t' = 100 * r(mean)
    }
    quietly keep if full
    bysort cls: egen rko = rank(`old'), field          // 1 = the best score
    bysort cls: egen rkn = rank(`new'), field
    gen byte stay = rko == 1 & rkn == 1
    gen byte dtop = (rko <= 3) != (rkn <= 3)
    collapse (max) stay dtop (count) nh = rko, by(cls)
    gen byte newwin = 1 - stay
    gen byte b2 = nh >= 2
    gen byte b4 = nh >= 4
    tempname W T
    mata: st_matrix("`W'", p13boot("newwin", "b2", `reps'))
    mata: st_matrix("`T'", p13boot("dtop", "b4", `reps'))
    foreach k in win top {
        local M = cond("`k'" == "win", "`W'", "`T'")
        return scalar `k'    = `M'[1, 1]
        return scalar `k'_lo = `M'[1, 2]
        return scalar `k'_hi = `M'[1, 3]
        return scalar `k'_n  = `M'[1, 4]
        return scalar `k'_c  = `M'[1, 5]
    }
    restore
end

* ---- 13A read the sheets, one judge column at a time
tempfile p13yr p13acc p13all p13n
local first 1
local firsty 1
forvalues y = 2023/2026 {
    display as text "reading Training to Fourth with error deductions, `y'"
    quietly import delimited using "$ss/result_source_a_movement_scores_all_levels_`y'.csv", ///
        clear varnames(1) encoding("utf-8") stringcols(_all) bindquote(strict) maxquotedrows(unlimited)
    quietly keep if inlist(level, "Trn", "1st", "2nd", "3rd", "4th")
    keep level show_id class_id class_name ride_control_id horse ride_total_pct movement coefficient judge?_position judge?_score
    local js ""
    forvalues j = 1/7 {
        capture confirm variable judge`j'_score
        if _rc == 0 local js `js' `j'
    }
    * no freestyles or para classes (by class name, same rule as in Part 8)
    gen nm = ustrlower(class_name)
    gen byte isfs = ustrregexm(nm, "^(.*?)(k[uü]r\b|freestyle|to music|musical)")
    gen bef = ustrregexs(1) if ustrregexm(nm, "^(.*?)(k[uü]r\b|freestyle|to music|musical)")
    quietly replace isfs = 0 if ustrregexm(bef, "\bfor\b")
    gen byte ispara = ustrregexm(nm, "\bgrade\s*(i{1,3}|iv|v|[1-5])\b|\bpara\b")
    quietly drop if isfs | ispara
    drop nm isfs bef ispara class_name
    gen cls  = "`y'_" + show_id + "_" + class_id
    gen ride = cls + "_" + ride_control_id
    gen m = ustrlower(ustrtrim(movement))
    gen byte ch = ustrregexm(m, "choreog")
    bysort ride: egen byte fs = max(ch)
    quietly drop if fs == 1                            // a freestyle whose class name does not say so
    gen byte lv = cond(level == "Trn", 1, cond(level == "1st", 2, cond(level == "2nd", 3, cond(level == "3rd", 4, 5))))
    gen double score = real(subinstr(ride_total_pct, "%", "", .))
    gen double coef  = real(coefficient)
    gen c = ""
    quietly replace c = "g" if ustrregexm(m, "^(gaits|paces)\b")
    quietly replace c = "i" if ustrregexm(m, "^impulsion\b")
    quietly replace c = "s" if ustrregexm(m, "^submission\b")
    quietly replace c = "r" if ustrregexm(m, "^rider")
    quietly replace c = "h" if ustrregexm(m, "^(harmony|general impression)")
    keep cls ride lv horse score coef c judge?_position judge?_score
    quietly save `p13yr', replace
    * every scored ride in each class, with or without a score sheet
    quietly drop if missing(score)
    bysort ride: keep if _n == 1
    keep cls ride
    if `firsty' == 0 quietly append using `p13all'
    quietly save `p13all', replace
    local firsty 0
    foreach j of local js {
        quietly use cls ride lv horse score coef c judge`j'_position judge`j'_score using `p13yr', clear
        gen double mark = real(judge`j'_score)
        quietly drop if missing(mark) | judge`j'_position == ""
        if _N == 0 continue
        gen byte neg = coef < 0                        // error lines carry a negative coefficient
        gen double e = -coef * mark if neg
        gen double p = coef * mark if !neg
        gen double q = 10 * coef if !neg
        gen byte ln = !neg
        foreach v in g i s r h {
            gen double cp_`v' = p if c == "`v'"
            gen double cq_`v' = q if c == "`v'"
            gen byte   n`v' = c == "`v'" & !neg
        }
        gen double gm = mark if c == "g" & !neg
        collapse (sum) pts = p mx = q e nl = ln cp_g cp_i cp_s cp_r cq_g cq_i cq_s cq_r ng ni ns nr nh (mean) gm (first) cls lv horse score, by(ride)
        gen byte j = `j'
        if `first' == 0 quietly append using `p13acc'
        quietly save `p13acc', replace
        local first 0
    }
}
quietly use `p13acc', clear
gen double cp  = cp_g + cp_i + cp_s + cp_r                     // collective points and their maximum
gen double cq  = cq_g + cq_i + cq_s + cq_r
gen byte   ok  = ng == 1 & ni == 1 & ns == 1 & nr >= 1 & nh == 0 & e >= 0
gen double old = 100 * (pts - e) / mx
gen double vA  = 100 * (pts - cp_g - e) / (mx - cq_g)
gen double vC  = 100 * (pts - cp - e) / (mx - cq)
gen double share = 100 * cq / mx
gen test = string(mx) + "/" + string(nl)
quietly compress
quietly save "$data/part13_sheets.dta", replace
bysort ride (test): gen byte onet = test[1] == test[_N]
gen byte one = 1
collapse (mean) old vA vC gm share (min) ok onet (first) cls lv horse score test (count) nj = one, by(ride)
quietly count
display as text "rides with a score sheet " %6.0fc r(N) _continue
quietly count if ok
display as text ", with the standard set of collective marks " %6.0fc r(N) ".  Expect: 86,524 and 78,360"
quietly keep if ok & onet & !missing(score)
quietly count if abs(old - score) > 0.006
display as text "rebuilt score differs from the published one (left out): " r(N) ".  Expect: 342"
quietly drop if abs(old - score) > 0.006
foreach v in old vA vC {
    quietly replace `v' = round(1000 * `v') / 1000     // three decimals, as published
}
quietly save "$data/part13_rides.dta", replace
use `p13all', clear
gen byte one = 1
collapse (count) nall = one, by(cls)
quietly save `p13n'
use "$data/part13_rides.dta", clear
quietly merge m:1 cls using `p13n', keep(match) nogenerate
bysort cls: gen int nin = _N
bysort cls (test): gen byte full = nin == nall & test[1] == test[_N]
quietly save "$data/part13_rides.dta", replace
quietly summarize nj, meanonly
display as text "rides " %6.0fc _N ", judges' sheets " %6.0fc r(sum) ".  Expect: 77,987 and 89,359"
quietly summarize share, meanonly
display as text "collective marks: " %4.1f r(mean) "% of the points on the test (Training " _continue
quietly summarize share if lv == 1, meanonly
display as text %4.1f r(mean) "%).  Expect: 21.5% (27.0%)"

* ---- 13B who wins, who makes the top three
set seed 2013
local n_rides = _N
foreach v in A C {
    p13cf old v`v' 2000
    display as text _newline cond("`v'" == "A", "NO GAITS MARK", "NO COLLECTIVE MARKS") ": average change " %5.2f r(abs) " points, with its sign " %5.2f r(mean)
    display as text "   new winner " %4.1f r(win) " in 100 (95% " %3.1f r(win_lo) " to " %3.1f r(win_hi) "; " %6.0fc r(win_n) " of " %6.0fc r(win_c) " classes)"
    display as text "   different top three " %4.1f r(top) " in 100 (95% " %4.1f r(top_lo) " to " %4.1f r(top_hi) "; " %6.0fc r(top_n) " of " %6.0fc r(top_c) " classes)"
    display as text "   crosses 60% " %4.1f r(c60) " in 100 rides, 63% " %4.1f r(c63) " (moving up over 63%: " %3.1f r(u63) ")"
    if "`v'" == "A" display as text "Expect: change 0.18 / -0.17; winner 0.3 (about 0.2 to 0.4; 30 of 11,723); top three 4.3 (about 3.8 to 4.9; 288 of 6,656); 60% 1.3, 63% 1.5 (up 0.0)"
    if "`v'" == "C" {
        display as text "Expect: change 0.44 / -0.29; winner 3.3 (about 3.0 to 3.7; 392 of 11,723); top three 13.9 (about 13.1 to 14.6; 923 of 6,656); 60% 3.0, 63% 3.2 (up 0.6)"
        local w = round(r(win))
        local t = round(r(top))
        local cw : display %6.0fc r(win_c)
        local ct : display %6.0fc r(top_c)
    }
}
display as text _newline "NO COLLECTIVE MARKS, by level: new winner, different top three, average change"
forvalues l = 1/5 {
    quietly use if lv == `l' using "$data/part13_rides.dta", clear
    p13cf old vC 0
    display as text "   " word("Training First Second Third Fourth", `l') ": " %4.1f r(win) "  " %4.1f r(top) "  " %5.2f r(mean)
}
quietly use "$data/part13_rides.dta", clear
display as text "Expect: Training 3.5 16.8 -0.23; First 3.4 13.5 -0.23; Second 3.5 12.7 -0.31; Third 3.4 13.1 -0.40; Fourth 2.5 10.4 -0.41"
* chart 1: out of 100 classes
preserve
clear
quietly set obs 100
gen byte sx = mod(_n - 1, 10)
gen byte sy = 9 - floor((_n - 1) / 10)
foreach k in w t {
    local n = ``k''
    local s = 100 - `n'
    local hd = cond("`k'" == "w", "Who wins the class", "Who makes the top three")
    local l1 = cond("`k'" == "w", "have a", "have a different")
    local l2 = cond("`k'" == "w", "new winner", "horse in it")
    twoway (scatter sy sx if _n <= `s', msymbol(square) mcolor("$GREEN") msize(4.6)) ///
           (scatter sy sx if _n > `s', msymbol(square) mcolor("$RUST") msize(4.6)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) ///
        text(7.6 10.2 "`s'", placement(e) color("$GREEN") size(huge)) text(6.5 10.2 "stay the same", placement(e) color("$GREEN") size(small)) ///
        text(2.4 10.2 "`n'", placement(e) color("$RUST") size(huge)) text(1.4 10.2 "`l1'", placement(e) color("$RUST") size(small)) ///
        text(0.7 10.2 "`l2'", placement(e) color("$RUST") size(small)) ///
        xscale(range(-0.6 16) off) yscale(range(-0.6 9.6) off) xlabel(none) ylabel(none, nogrid) xtitle("") ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p13_1`k', replace) nodraw
}
local s = 100 - `w'
local nr : display %6.0fc `n_rides'
graph combine p13_1w p13_1t, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":Take off every collective mark and}"' `"{fontface "Lora":`s' of 100 classes keep the same winner.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Training through Fourth Level tests, scored again on the movements alone", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Each square is one class out of 100. `nr' rides. Winner: `cw' classes with at least 2 horses. Top three: `ct' with at least 4." "Source: publicly available score sheets from recognized US shows, 2023-2026.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part13_1_same_winner.png", replace width(2000)
restore

* ---- 13C which classes change
preserve
quietly keep if full & nin >= 2
bysort cls: egen rko = rank(old), field
bysort cls: egen rkn = rank(vC), field
gen byte stay = rko == 1 & rkn == 1
gen double nold = -old
bysort cls (nold): gen double mg = round(1000 * (nold[2] - nold[1])) / 1000     // winner minus second place
collapse (max) stay (first) mg nin, by(cls)
gen byte new = 1 - stay
gen byte mb = cond(mg <= 0.5, 1, cond(mg <= 1, 2, cond(mg <= 2, 3, 4)))
gen byte sb = cond(nin <= 3, 1, cond(nin <= 9, 2, 3))
label define p13mb 1 "won by up to 0.5" 2 "0.5 to 1" 3 "1 to 2" 4 "more than 2 points", replace
label values mb p13mb
label define p13sb 1 "2-3 horses" 2 "4-9" 3 "10 or more", replace
label values sb p13sb
foreach v in mb sb {
    quietly levelsof `v', local(all)
    foreach b of local all {
        quietly summarize new if `v' == `b', meanonly
        display as text "   `: label (`v') `b'': new winner in " %4.0f r(sum) " of " %6.0fc r(N) " classes (" %4.1f 100 * r(mean) "%)"
    }
}
display as text "Expect: 290 of 1,429 / 84 of 1,334 / 18 of 2,256 / 0 of 6,704"
display as text "Expect: 115 of 5,067 / 191 of 4,954 / 86 of 1,702"
restore

* ---- 13D a different judge, or the same judge without the collective marks
preserve
quietly keep if full & nin >= 2
keep ride
quietly merge 1:m ride using "$data/part13_sheets.dta", keep(match) nogenerate
quietly replace old = round(1000 * old) / 1000
quietly replace vC  = round(1000 * vC) / 1000
bysort ride (j): gen byte nj = _N
bysort ride (j): gen byte seat = _n
* the same two judges on every ride of the class
bysort cls: egen byte njlo = min(nj)
bysort cls: egen byte njhi = max(nj)
quietly keep if njlo == 2 & njhi == 2
foreach k in 1 2 {
    gen byte jj`k' = j if seat == `k'
    bysort cls: egen byte lo`k' = min(jj`k')
    bysort cls: egen byte hi`k' = max(jj`k')
}
quietly keep if lo1 == hi1 & lo2 == hi2
keep ride cls seat old vC
quietly reshape wide old vC, i(ride) j(seat)
foreach v in old1 old2 vC1 vC2 {
    bysort cls: egen r_`v' = rank(`v'), field
}
gen byte sj = r_old1 == 1 & r_old2 == 1
gen byte s1 = r_old1 == 1 & r_vC1 == 1
gen byte s2 = r_old2 == 1 & r_vC2 == 1
gen byte tj = (r_old1 <= 3) != (r_old2 <= 3)
gen byte t1 = (r_old1 <= 3) != (r_vC1 <= 3)
gen byte t2 = (r_old2 <= 3) != (r_vC2 <= 3)
collapse (max) sj s1 s2 tj t1 t2 (count) nh = old1, by(cls)
gen double judge_win = 1 - sj
gen double box_win   = 1 - (s1 + s2) / 2               // average of the two judges
gen double judge_top = tj
gen double box_top   = (t1 + t2) / 2
gen byte b2 = nh >= 2
gen byte b4 = nh >= 4
tempfile p13j
quietly postfile P13J str5 what str3 k double(b lo hi n) using `p13j', replace
foreach k in win top {
    local tu = cond("`k'" == "win", "b2", "b4")
    foreach x in judge box {
        mata: st_matrix("P13M", p13boot("`x'_`k'", "`tu'", 2000))
        post P13J ("`x'") ("`k'") (P13M[1, 1]) (P13M[1, 2]) (P13M[1, 3]) (P13M[1, 5])
        display as text cond("`x'" == "judge", "two judges, ", "same judge without the collectives, ") cond("`k'" == "win", "different winner: ", "different top three: ") ///
            %4.1f P13M[1, 1] " in 100 (95% " %4.1f P13M[1, 2] " to " %4.1f P13M[1, 3] "), " %6.0fc P13M[1, 5] " classes"
    }
}
postclose P13J
display as text "Expect: winner: two judges 34.6 (about 31.6 to 37.5), same judge 3.6 (about 2.8 to 4.5), 1,005 classes"
display as text "Expect: top three: two judges 63.3 (about 59.6 to 67.0), same judge 15.7 (about 13.8 to 17.6), 673 classes"
use `p13j', clear
quietly save "$data/part13_judge_swap.dta", replace
gen byte y = cond(what == "judge", 2, 1)
gen lab = string(b, "%3.0f")
foreach k in win top {
    quietly summarize n if k == "`k'", meanonly
    local n`k' : display %6.0fc r(max)
    local hd = cond("`k'" == "win", "A different winner", "A different horse in the top three")
    local yl = cond("`k'" == "win", `"2 "Different judge" 1 "Same judge, no collectives""', `"2 " " 1 " ""')
    twoway (rspike lo hi y if k == "`k'" & y == 2, horizontal lcolor("$RUST%60") lwidth(thick)) ///
           (rspike lo hi y if k == "`k'" & y == 1, horizontal lcolor("$GREEN%60") lwidth(thick)) ///
           (scatter y b if k == "`k'" & y == 2, mcolor("$RUST") msize(vlarge) mlabel(lab) mlabpos(12) mlabgap(2) mlabcolor("$RUST") mlabsize(medlarge)) ///
           (scatter y b if k == "`k'" & y == 1, mcolor("$GREEN") msize(vlarge) mlabel(lab) mlabpos(12) mlabgap(2) mlabcolor("$GREEN") mlabsize(medlarge)), ///
        subtitle("`hd'", size(medium) color("$INK") pos(11) justification(left)) ///
        xscale(range(0 80)) xlabel(0(20)80, glcolor("$GRID") labcolor("$GREY") noticks) yscale(range(0.5 2.6)) ///
        ylabel(`yl', angle(0) nogrid labcolor("$INK") noticks) xtitle("Classes out of 100", color("$GREY")) ytitle("") legend(off) ///
        graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) name(p13_2`k', replace) nodraw
}
graph combine p13_2win p13_2top, rows(1) graphregion(color("$BG")) ///
    title(`"{fontface "Lora":A different judge changes the winner far more often}"' `"{fontface "Lora":than removing the collectives.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Out of 100 classes with two judges, how often the result changes", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    caption("Winner: `nwin' classes with exactly two judges. Top three: `ntop' with at least 4 horses. Lines are 95% confidence intervals." "Source: publicly available score sheets from recognized US shows, 2023-2026.", size(vsmall) color("$GREY") pos(7)) ///
    xsize(12.8) ysize(8)
quietly graph export "$figs/part13_2_different_judge.png", replace width(2000)
restore

* ---- 13E reaching 60% and 63%
display as text _newline "tests at 60%+ and 63%+ out of 100, with and without the collective marks"
foreach v in old vC {
    foreach t in 60 63 {
        gen byte `v'_`t' = `v' >= `t'
    }
}
foreach v in old vC {
    quietly summarize `v'_60, meanonly
    local a = 100 * r(mean)
    quietly summarize `v'_63, meanonly
    display as text "   " cond("`v'" == "old", "with:    ", "without: ") %4.1f `a' "  " %4.1f 100 * r(mean)
}
display as text "Expect: with 77.0 and 54.0, without 74.7 and 52.0"
preserve
collapse (mean) old_63 vC_63, by(lv)
quietly replace old_63 = 100 * old_63
quietly replace vC_63  = 100 * vC_63
format old_63 vC_63 %4.1f
list lv old_63 vC_63, noobs clean
display as text "Expect (Training to Fourth): 61.7 60.2, 59.8 58.4, 45.7 43.7, 44.7 41.9, 48.2 44.6"
gen double x1 = lv - 0.13
gen double x2 = lv + 0.13
gen lab1 = string(old_63, "%3.0f")
gen lab2 = string(vC_63, "%3.0f")
twoway (pcspike old_63 x1 vC_63 x2, lcolor("$CTX") lwidth(medthick)) ///
       (scatter old_63 x1, mcolor("$GREEN") msize(large) mlabel(lab1) mlabpos(12) mlabcolor("$GREEN") mlabsize(medium)) ///
       (scatter vC_63 x2, mcolor("$RUST") msize(large) mlabel(lab2) mlabpos(6) mlabcolor("$RUST") mlabsize(medium)), ///
    title(`"{fontface "Lora":Without the collectives, fewer tests reach 63%.}"', size(large) color("$INK") pos(11) justification(left)) ///
    subtitle("Out of 100 tests at each level, how many score 63% or more", size(medsmall) color("$GREY") pos(11) justification(left)) ///
    xscale(range(0.6 5.4)) xlabel(1 "Training" 2 "First" 3 "Second" 4 "Third" 5 "Fourth", labcolor("$GREY") noticks nogrid) ///
    yscale(range(0 80)) ylabel(0(20)80, angle(0) glcolor("$GRID") labcolor("$GREY") noticks) ///
    xtitle("Level", color("$GREY")) ytitle("Tests at 63% or more, out of 100", color("$GREY")) ///
    legend(order(2 "With the collectives" 3 "Without them") rows(1) pos(6) region(lstyle(none) color("$BG")) color("$GREY")) ///
    caption("The movement marks and error deductions stay exactly as the judges gave them." "Source: publicly available score sheets from recognized US shows, 2023-2026.", size(vsmall) color("$GREY") pos(7)) ///
    graphregion(color("$BG")) plotregion(color("$BG") lcolor(none)) xsize(12.8) ysize(8)
quietly graph export "$figs/part13_3_share_at_63.png", replace width(2000)
restore
* by the gaits mark on the test (average of the judges)
gen byte gb = cond(gm < 5.75, 1, cond(gm < 6.25, 2, cond(gm < 6.75, 3, cond(gm < 7.25, 4, 5))))
gen double dC = vC - old
forvalues b = 1/5 {
    quietly summarize old_63 if gb == `b', meanonly
    local a = 100 * r(mean)
    quietly summarize vC_63 if gb == `b', meanonly
    local c = 100 * r(mean)
    quietly summarize dC if gb == `b', meanonly
    display as text "   gaits mark " word("5.5_or_less 6 6.5 7 7.5_or_more", `b') ": at 63%+ " %4.1f `a' " with, " %4.1f `c' " without; average change " %5.2f r(mean) " (" %6.0fc r(N) " rides)"
}
display as text "Expect: 3.6 3.6 -0.17; 9.5 10.2 -0.19; 30.2 29.2 -0.25; 62.9 60.0 -0.29; 92.0 90.0 -0.42"
* why the scores drop: the average mark in the movements and in each collective box
preserve
keep ride
quietly merge 1:m ride using "$data/part13_sheets.dta", keep(match) nogenerate
gen double a_mov = 10 * (pts - cp) / (mx - cq)
gen double a_col = 10 * cp / cq
gen double a_g = 10 * cp_g / cq_g
gen double a_i = 10 * cp_i / cq_i
gen double a_s = 10 * cp_s / cq_s
gen double a_r = 10 * cp_r / cq_r
foreach v in a_mov a_col a_g a_i a_s a_r {
    quietly summarize `v', meanonly
    display as text "   average mark, `v': " %4.2f r(mean)
}
display as text "Expect: movements 6.31, collectives 6.45, gaits 6.86, impulsion 6.43, submission 6.16, rider 6.56"
restore
* warmbloods minus every other breed in the same class (breed list by horse name, saved in section P0)
capture confirm file "$data/breed_names.dta"
if _rc {
    display as text "breed_names.dta not found (it is saved in section P0): breed gap skipped"
}
else {
    preserve
    gen hk = ustrlower(ustrtrim(ustrregexra(horse, "\s+", " ")))
    quietly count
    local n = r(N)
    quietly merge m:1 hk using "$data/breed_names.dta", keep(match) nogenerate
    quietly keep if fine_n != ""
    display as text "   breed known for " %4.1f 100 * _N / `n' "% of rides"
    gen byte wb = fine_n == "Warmblood"
    egen long cid = group(cls)
    quietly xtset cid
    foreach v in old vC {
        quietly xtreg `v' wb, fe
        display as text "   warmbloods minus other breeds, " cond("`v'" == "old", "with", "without") " the collectives: " %5.2f _b[wb]
    }
    display as text "Expect: about 2.22 with and 2.18 without (78.5% known)"
    restore
}

/* ---- 13F the FEI tests ------------------------------------------------------------------
   2026 tests without harmony (the 2027 rule): numbers and chart 4 are made in section 9F
   (figure part13_4_fei_without_harmony.png).
   US tests from before 2018 without all four collective marks: section 8G, version C. ---- */
display as text "FEI numbers of this post: sections 9F (2026 without harmony) and 8G (before 2018, version C)"
display as text "Expect: 2026 new winner 3 of 599 US and 1 of 103 European classes; before 2018 18 of 690 US classes"

/******************************************************************************
  PART 14 STARTS HERE
******************************************************************************/
/******************************************************************************
  PART 14  THE ROUND-UP  (sections 14A-14C)
    14A  The cover numbers: share of a test's possible points in each part,
         and how often each gaits mark is given                            (cover)
    14B  Where each number in the round-up is printed in this file          (index)
    14C  Data checks from an outside review: error deductions, incomplete sheets (checks)
  The round-up has no new analysis. Its cover (social_part13_picture.png, a
  picture of 100 squares) is drawn in Python only; this section prints its
  numbers. Sample: the Part 11 sheets (all four collective marks, box points
  add up).
******************************************************************************/
* ---- 14A cover numbers
use "$data/sheets_part1.dta", clear
keep if !missing(gaits, imp, subm, ridermk) & mmx > 0
keep if abs(pts - mpts - (gaits + 2 * imp + 2 * subm + 2 * ridermk)) < 0.6
display as text %8.0fc _N " sheets.  Expect: 199,587 (Stata drops 2 singleton sheets, see Part 11)"
gen double s_mov   = 100 * mmx / mx
gen double s_gaits = 100 * 10 / mx
gen double s_other = 100 * 60 / mx                    // impulsion x2, submission x2, two rider lines x1
foreach v in s_mov s_gaits s_other {
    quietly summarize `v', meanonly
    display as text "`v': " %5.1f r(mean) "% of the test's possible points"
}
display as text "Expect: movements 78.5%, gaits 3.1%, the other collective boxes 18.4%"
gen double g2 = round(2 * gaits) / 2
gen byte g7  = g2 == 7
gen byte g85 = g2 >= 8.5
gen byte g6  = g2 <= 6
foreach v in g7 g85 g6 {
    quietly summarize `v', meanonly
    display as text "`v': " %5.1f 100 * r(mean) "% of gaits marks"
}
display as text "Expect: a 7 51.3%, 8.5 or more 0.2%, 6 or less 9.5%"
tab g2

/* ---- 14B where each round-up number is printed in this file
   Part 1   best mover wins about 7 in 10; submission horse places higher 2 to 1   Part 1, sections B-C
   Part 2   7.5+ on gaits: warmbloods about 1 test in 4, stock breeds 1 in 100     section 2B
   Part 3   same test: non-warmbloods lose most on gaits and impulsion             sections 3B-3E
   Part 4   about 1 in 15 starting 6 movers later average a 7                      section 4D
   Part 5   amateur or junior takes over: about 3 points lower, mostly not gaits   sections 5C-5E
   Part 6   the trot                                                               sections 6A-6C
   Part 7   the canter improves, the walk does not                                 sections 7B-7H
   Part 8   better movers didn't lose ground after 2018                            sections 8D-8E
   Part 9   the last collective mark mostly summed up the test                     sections 9B-9C
   Part 10  more than half of all gaits marks are a 7; judges vs horses            sections 10A-10B
   Part 11  just under vs just over 63%: 2.8 points, 80% movements, 2% gaits       section 11B
   Part 12  6 movers clear a submission bar on 32% of tests vs 21% for 63%         section 12C
   Part 13  without any collective marks, 97 of 100 classes keep the same winner   section 13B
*/

/* ---- 14C data checks (outside review, Dec 24) --------------------------------
   (a) Our judge % is rebuilt from the marks, so it leaves out error deductions.
       In classes with ONE judge, the official ride % is that judge's % after
       deductions, so the two can be compared directly.
   (b) A sheet with fewer possible points than the usual sheet in its class may
       be missing a movement line. Count them and redo one headline without them. */
use "$data/sheets_part1.dta", clear
egen byte tj = tag(cls judge)
bysort cls: egen nj = total(tj)
preserve
keep if nj == 1 & !missing(opct)
count
gen double df = jpct - opct
gen byte ded = df > 0.01
summarize ded, meanonly
display as text "one-judge sheets with an error deduction: " %4.1f 100 * r(mean) "%"
quietly summarize df if ded, detail
display as text "   typical deduction (median): " %4.2f r(p50) " percentage points"
foreach b in 60 63 70 {
    gen byte x = jpct >= `b' & opct < `b'
    summarize x, meanonly
    display as text "   our % at `b'+ but the official % below `b': " %5.2f 100 * r(mean) "% of sheets"
    drop x
}
bysort cls: egen double mj = max(jpct)
bysort cls: egen double mo = max(opct)
gen byte both = jpct == mj & opct == mo
collapse (max) both, by(cls)
count
summarize both, meanonly
display as text "   classes where the top sheet by our % is also top by the official %: " %4.1f 100 * r(mean) "%"
restore
display as text "Expect: 160099 sheets; deduction on 9.2% (median 0.56); at 60/63/70+ only on our %: 0.47 / 0.54 / 0.10%; same top sheet 99.2% of 27661 classes"
bysort cls lvl: egen double mxm = mode(mx), minmode
gen byte inc = mx < mxm
count if inc
display as text "Expect: 2225 sheets with fewer possible points than usual for their class"
gen byte r63 = jpct >= 63
foreach g in 6 7 {
    quietly summarize r63 if gaits == `g', meanonly
    local a = 100 * r(mean)
    quietly summarize r63 if gaits == `g' & !inc, meanonly
    display as text "a `g' on gaits, share at 63%+: all sheets " %4.1f `a' "%, leaving those out " %4.1f 100 * r(mean) "%"
}
display as text "Expect: a 6 12.2 / 12.2%, a 7 66.4 / 66.4%"

graph drop _all
log close

* ---- Copy outputs to the synced output folder ------------------------------------
* Runs AFTER the log is closed, so the synced path never shows up in the log.
* Default: <your user folder>/Dropbox/datadrivendressage/output, built from the
* USERPROFILE environment variable (no names written in this file). Missing
* folders are created. To use another folder, set syncout; leave it "" for the default.
global syncout ""
if "$syncout" == "" {
    local home : env USERPROFILE
    global syncout "`home'/Dropbox/datadrivendressage/output"
}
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
