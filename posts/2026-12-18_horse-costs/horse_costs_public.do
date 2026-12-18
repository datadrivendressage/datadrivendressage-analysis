/******************************************************************************
  DATA DRIVEN DRESSAGE: WHAT DOES IT COST TO KEEP A HORSE? HORSE COSTS VERSUS
  SHOW FEES VERSUS INFLATION, 2019-2026 (REPLICATION FILE)

  What does the same show weekend cost now, compared with 2019 and with
  prices overall? What is it made of, what does that mean for the MER, and
  how do show fees compare with the costs of keeping a horse (vet, boarding,
  feed, barn labor, farrier, hay) and of getting to the show (fuel, hotels)?

  The post, in order, and where each number comes from:
      1  A weekend costs more, but less   1_weekend_cost_over_time.png (C, F)
         than inflation
      2  What a weekend is made of        2_weekend_parts.png (C, G)
      3  What this means for the MER      3_mer_path_cost.png (C, F)
      4  And the horse?                   4_vs_horse_costs.png (C, H, G)
         extra: over time, 2019 = 100     extra_over_time.png (H, G)

  The analysis runs in this order (1, A, B, C are the same as in the
  cost-to-show do-file, so this file runs on its own from the raw files):
      1  RAW PULL: prize-list lines from both sources, one show = one prize list
      A  Fees per prize list
      B  Same show, year to year: how much each fee changed (chained)
      C  Levels by year: weekend, season, MER path, inflation
      F  Charts 1 and 3 (same code as the cost-to-show do-file)
      H  Horse-keeping prices: monthly series, farrier surveys, board index
      G  Charts 2, 4 and the extra

  HOW TO RUN
      Set global root (and outroot, if different) below and run the file.
      Raw file names appear only in the RAW PULL blocks (PART 1 and H.1).
      Plain Stata 16; no packages to install.

  FOLDERS
      In raw:
        costs - prize lists/   prize-list fee lines (two sources)
        xwalks/                xwalk_horse_prices_monthly.csv,
                               xwalk_farrier_survey.csv
      In outroot (NOT the synced root):
        output/horsecosts/     this do-file's own folder (made by the file):
          data/       fee_lines.dta, fee_shows.dta, chain.dta, levels.dta,
                      prices_monthly.dta, prices_yearly.dta, changes.dta (+ .csv)
          figures/    the four charts + extra_over_time.png
          logs/       horse_costs.log
      After the log closes, outputs are copied to the synced output folder
      (see the end of the file).

  DEFINITIONS
    Weekend      as in the cost-to-show post: one stall, two office fees, two
                 USEF drug fees, four classes at Training-Fourth Level.
    Price        monthly series, 2013-2026 (xwalk_horse_prices_monthly.csv):
    series         CUUR0000SA0      CPI-U all items (inflation)
                   CUUR0000SS62054  CPI veterinarian services (pets; no
                                    horse-only index exists)
                   CUUR0000SS62053  CPI pet services excl. vet (boarding,
                                    grooming; no index for horse board)
                   PCU311119311119  PPI other animal food manufacturing
                                    (livestock and horse feed, not dog/cat)
                   HAY_ALF, HAY_OTH hay prices received by farmers, US, $/ton
                                    (alfalfa; all other hay)
                   WAGE_ANIMAL      hired animal workers' wage rate, US, $/hour
                                    (quarterly survey; last data Apr 2025)
                   APU000074717     diesel, average price per gallon
                   APU000074714     gasoline, regular, average price per gallon
                   CUUR0000SEHB02   CPI lodging away from home incl. hotels
    Trip         gas to the show: 145 miles round trip (typical nearest show
                 about 72 miles away, show desert post) at 10 mpg hauling (a
                 guess) = 14.5 gallons.
    Change       2019 -> 2026 uses only the months 2026 has (Jan-Nov; hay
                 Jan-Oct) in both years. Barn pay: Jan + Apr 2019 -> Jan + Apr
                 2025, against inflation over the same months.
    Farrier      trade surveys: 2020 survey (full-time farriers) vs 2026
                 survey (national average): trim, and trim + 4 keg shoes.
                 Rough: the two surveys may not cover the same farriers.
    Index        yearly average of available months, 2019 = 100.
    Board index  (H.4) what a full-board barn pays, weighted by a published
                 2016 extension budget: labor 20%, hay 16%, bedding 19%,
                 facility 33%, utilities 10%, insurance 3%. No public price
                 series exists for board itself.

  Each section lists the numbers it should reproduce ("Expect:").
******************************************************************************/

clear all
set more off
version 16

* >>> CHANGE THIS LINE to your own folder <<<
global root  "."
global raw   "$root/raw"
* Outputs go OUTSIDE the root, in this do-file's own folder.
global outroot "."         // <-- where outputs and logs go
global post  "horsecosts"                     // <-- name of this post's folder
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

capture log close
log using "$logs/horse_costs.log", replace text

* a dollar amount; PDF text often splits digits ("$ 4 5 .00" = 45).
* The dollar sign is written as char(36) so Stata never reads it as a macro.
global AMTR = "[" + char(36) + "]\s*([0-9](?:\s?[0-9]){0,3})(?:\s?\.\s?[0-9]\s?[0-9])?"
global DOLRX = "[" + char(36) + "]"

/******************************************************************************
  PART 1: RAW PULL
******************************************************************************/
* RAW PULL: START (the only place the raw file names appear)
local fees1_file    "source1_fees_2017_2027.csv"
local fees2_file    "source2_fees_2019_2026.csv"

* ---- 1.1  Source 2 ------------------------------------------------------------
import delimited using "$raw/costs - prize lists/`fees2_file'", ///
    clear varnames(1) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
drop if ustrregexm(series, "\[S,")       // schooling shows are tagged [S,..]; keep recognized [R,..]
gen fshow = "b" + show_id + "_" + year
destring year, replace
gen state = ustrregexs(1) if ustrregexm(series, "\[[^,\]]*,\s*([A-Z][A-Z])\]")
gen org   = "b"
gen sname = series
keep fshow org year state sname line
tempfile f2
quietly save `f2'

* ---- 1.2  Source 1 ------------------------------------------------------------
import delimited using "$raw/costs - prize lists/`fees1_file'", ///
    clear varnames(1) stringcols(_all) encoding(utf-8) bindquote(strict) maxquotedrows(unlimited)
* RAW PULL: END
keep if cancelled == "no" & likely_schooling == "no"
gen year = real(substr(start_date, 1, 4))
* one show = organizer + show id + start date (show ids repeat across organizers)
gen fshow = "a" + organizer_id + "_" + event_or_show_id + "_" + start_date
gen org   = "a" + organizer_id
gen sname = name
* state: a 2-letter code at the end ("Lexington, VA", "Allentown NJ 08501"),
* else a state name, else the organizer's most common state
gen loc = ustrtrim(location)
replace loc = ustrtrim(ustrregexra(loc, "\.+$", ""))
gen state = ustrupper(ustrregexs(1)) if ustrregexm(loc, "(?:,|\s)\s*([A-Za-z][A-Za-z])(?:\s+[0-9]{5})?$")
local codes AL AK AZ AR CA CO CT DE FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY DC
gen byte okst = 0
foreach s of local codes {
    replace okst = 1 if state == "`s'"
}
replace state = "" if !okst
drop okst
* state names, longest first (West Virginia before Virginia)
local names `" "DC|District of Columbia" "NH|New Hampshire" "NC|North Carolina" "SC|South Carolina" "WV|West Virginia" "MA|Massachusetts" "ND|North Dakota" "SD|South Dakota" "CT|Connecticut" "MS|Mississippi" "PA|Pennsylvania" "RI|Rhode Island" "CA|California" "LA|Louisiana" "MN|Minnesota" "TN|Tennessee" "WA|Washington" "WI|Wisconsin" "AR|Arkansas" "CO|Colorado" "DE|Delaware" "IL|Illinois" "KY|Kentucky" "MD|Maryland" "MI|Michigan" "MO|Missouri" "NE|Nebraska" "NJ|New Jersey" "NM|New Mexico" "OK|Oklahoma" "VA|Virginia" "AL|Alabama" "AZ|Arizona" "FL|Florida" "GA|Georgia" "IN|Indiana" "MT|Montana" "NV|Nevada" "NY|New York" "VT|Vermont" "WY|Wyoming" "AK|Alaska" "HI|Hawaii" "ID|Idaho" "KS|Kansas" "ME|Maine" "OR|Oregon" "TX|Texas" "IA|Iowa" "OH|Ohio" "UT|Utah" "'
foreach p of local names {
    local c = substr("`p'", 1, 2)
    local n = substr("`p'", 4, .)
    replace state = "`c'" if state == "" & ustrregexm(loc, "(?i)\b`n'\b")
}
preserve
    keep if state != ""
    bysort fshow: keep if _n == 1
    bysort org: egen st_org = mode(state), minmode
    bysort org: keep if _n == 1
    keep org st_org
    tempfile om
    quietly save `om'
restore
merge m:1 org using `om', keep(master match) nogen
replace state = st_org if state == ""
keep fshow org year state sname line
append using `f2'
keep if inrange(year, 2018, 2026)
replace line = "" if missing(line)
gen strL L = ustrregexra(line, "[\x{2010}\x{2011}\x{2013}]", "-")
gen long lid = _n
quietly save "$data/fee_lines.dta", replace
* Expect: prize lists by year 2018-2026: 28 40 35 95 119 177 248 251 218; 42 states
preserve
    bysort fshow: keep if _n == 1
    tab year
    quietly levelsof state, local(sts)
    display as result "states: " wordcount(`"`sts'"')
restore

/******************************************************************************
  A  FEES PER PRIZE LIST
******************************************************************************/
* firstamt: on the lines in memory (L), the first dollar amount after the
* keyword (class lines: anywhere in the line, with add-ons like "+$20",
* "GAIG $20" removed) that is within [lo, hi]. Stops (no fee) if an excluded
* word comes before the amount. Class lines use only the first amount.
* Makes v.
capture program drop firstamt
program define firstamt
    args kw exc lo hi cls
    gen strL kwt = ustrregexs(0) if ustrregexm(L, "(?i)`kw'")
    gen long kpos = ustrpos(L, kwt)
    gen strL t = L
    if `cls' quietly replace t = ustrregexra(L, "(?i)(\+|gaig|swdc|qualif\w*|usdf q\w*|add\w*)\s*$AMTR", "")
    gen long off = cond(`cls', 0, kpos - 1)
    gen strL rest = usubstr(t, off + 1, .)
    gen double v = .
    gen byte done = 0
    gen byte anyamt = 0
    forvalues k = 1/10 {
        quietly {
        gen strL m = ustrregexs(0) if !done & ustrregexm(rest, "$AMTR")
        gen strL g = ustrregexs(1) if !done & ustrregexm(rest, "$AMTR")
        replace done = 1 if m == ""
        replace anyamt = 1 if m != ""
        gen long mp = ustrpos(rest, m) if m != ""
        gen double a = real(subinstr(g, " ", "", .)) if m != ""
        gen byte ex = 0
        if `"`exc'"' != "" replace ex = ustrregexm(usubstr(t, 1, off + mp - 1), "(?i)`exc'") if m != ""
        replace done = 1 if m != "" & ex
        replace v = a if m != "" & !ex & inrange(a, `lo', `hi')
        replace done = 1 if m != "" & inrange(a, `lo', `hi')
        if `cls' replace done = 1 if m != ""
        replace off = off + mp - 1 + ustrlen(m) if !done
        replace rest = usubstr(t, off + 1, .) if !done
        drop m g mp a ex
        }
    }
    if `cls' {
        * "Third Level Test 3 Open 55 GAIG + $15": the fee has no $ sign
        quietly {
        gen strL y = ustrregexs(0) if !anyamt & ustrregexm(L, "(?<![0-9.$])([0-9]{2,3})(?:\.00)?\s+$DOLRX\s*[0-9]")
        gen double yv = real(ustrregexs(1)) if y != "" & ustrregexm(y, "^([0-9]{2,3})")
        gen byte yex = 0
        if `"`exc'"' != "" replace yex = ustrregexm(usubstr(L, 1, ustrpos(L, y) - 1), "(?i)`exc'") if y != ""
        replace v = yv if y != "" & !yex & inrange(yv, `lo', `hi')
        drop y yv yex
        }
    }
    drop kwt kpos t off rest done anyamt
end

* showfee: name, keyword, exclusions, lo, hi, how to combine within a show
* (median / max / mode), longest line, class rule (0/1)
capture program drop showfee
program define showfee
    args name kw exc lo hi how maxlen cls
    use "$data/fee_lines.dta", clear
    quietly keep if ustrregexm(L, "(?i)`kw'") & ustrlen(L) < `maxlen'
    firstamt `"`kw'"' `"`exc'"' `lo' `hi' `cls'
    quietly keep if !missing(v)
    if "`how'" == "mode" {
        bysort fshow: egen double `name' = mode(v), maxmode
        bysort fshow: keep if _n == 1
    }
    else collapse (`how') `name' = v, by(fshow)
    keep fshow `name'
    merge 1:1 fshow using "$data/fee_shows.dta", nogen
    quietly save "$data/fee_shows.dta", replace
end

* ---- A.1  One row per prize list ---------------------------------------------
use "$data/fee_lines.dta", clear
bysort fshow (lid): keep if _n == 1
keep fshow org year state sname
quietly save "$data/fee_shows.dta", replace

* ---- A.2  The fees ------------------------------------------------------------
local XC "choice|toc|freestyle|musical|pas de|quadrille|western|eventing|para|young horse|materiale|dshb|equitation|seat|intro|fei|prix|intermediate|grand|basic|level \d|pony|sponsor|donation|post entry|late|change|scratch"
local LV "\s*level\s*(,|-)?\s*(test|tests|\d|one|two|three)"
showfee cls_rng "training(\s*level)?\s*(thru|through|-|to)\s*(fourth|4)(\s*level)?" "fei|post|late|change|sponsor" 25 120 median 200 1
showfee cls_tst "(training|first|second|third|fourth)`LV'" "`XC'" 25 120 median 200 1
showfee mer_tst "(second|third|fourth)`LV'" "`XC'" 25 120 median 200 1
showfee fei "prix st\S*|intermediate\s*(i+|1|2|a|b)?|grand prix|\bfei\b" "freestyle|musical|young horse|pony|children|junior|choice|toc|pas de|team|prize money|award|para|vest|cdi|nayc|qualif|late|post|change|drug" 40 200 median 200 0
showfee stall "stall\w*|stabling" "tack|one.?day|1.?day|day stall|single day|early|late|night|per day|/day|daily|additional|extra|camping|\brv\b|shaving|grounds|haul|deposit|cancel|refund|stallion|deduct|clean|after|before|arriv|depart|foal|overnight|day use|bedding|non.?compet" 80 600 max 200 0
showfee office "office fee|office\s*:|office" "non.?compet|refund|cancel|less|deduct|minus|retain|keep|forfeit|withh|scratch|late|post entry|change|schooling fee" 15 100 median 200 0
showfee drug "usef\s*(drugs?|d\s*&\s*m|fee)|drugs?\s*(&|and)\s*med|d\s*&\s*m|medication fee|usef\s*drug" "cdfa|cdi|state|non.?member|show pass|horse id|recording|registration|dues|membership" 20 35 mode 200 0
showfee pass "show pass" "" 30 120 mode 400 0
showfee usdfnm "usdf\s*non.?\s*member|non.?\s*member\s*fee" "usef|show pass" 25 100 mode 400 0
showfee qual "qualif\w*|gaig|great american" "championship|freestyle|prize|award|vest|ribbon|sponsor" 10 30 mode 200 0
gen double cls = cond(!missing(cls_rng), cls_rng, cls_tst)
gen double mer = cond(!missing(mer_tst), mer_tst, cls_rng)

* same show across years: organizer + simplified name
gen n = ustrlower(sname)
replace n = ustrregexra(n, "\[.*?\]", "")
replace n = ustrregexra(n, "\b(19|20)\d\d\b", "")
replace n = ustrregexra(n, "\b(january|february|march|april|may|june|july|august|september|october|november|december|jan|feb|mar|apr|jun|jul|aug|sep|sept|oct|nov|dec)\b", "")
replace n = ustrregexra(n, "\b(i{1,3}|iv|v|1st|2nd|3rd|\d+(st|nd|rd|th)?|annual|show|shows|and|sat|sun|saturday|sunday|day|one|two|weekend|cancelled|postponed)\b", " ")
replace n = ustrtrim(ustrregexra(n, "[^a-z]+", " "))
gen sid = org + "|" + n
drop n
quietly save "$data/fee_shows.dta", replace

* ---- A.3  How many prize lists have each fee; national fees ---------------------
* Expect, 2026 prize lists with the fee / median: class (Training-Fourth) 138 / $55,
*   MER test (Second-Fourth) 137 / $55, FEI 94 / $70, stall 90 / $150, office 126 / $40.
* Most common value by year: drug $23 (2018-2025), $25 (2026); qualifying $15 -> $20
*   (2025); USDF non-member $35 -> $55 (2025); show pass $45 (most 2026 lists still
*   print $45; about 20 lines print the new $85).
tabstat cls mer fei stall office if year == 2026, stat(n p50)
foreach v in drug qual usdfnm pass {
    display as text "most common `v' by year:"
    tab year `v'
}

/******************************************************************************
  B  SAME SHOW, YEAR TO YEAR (chained change in each fee)
******************************************************************************/
* Expect, shows in both years (2020 ... 2026) and the change 2019 -> 2026:
*   class   7 10 28 34 51 67 60   +22%
*   MER test 7 10 28 34 51 64 60  +24%
*   FEI     5 11 20 16 40 48 45   +28%
*   stall   4  6 10 18 32 44 43   +32%
*   office  7  9 17 23 41 57 55   +30%
clear
quietly save "$data/chain.dta", replace emptyok
foreach c in cls mer fei stall office {
    use "$data/fee_shows.dta", clear
    quietly summarize `c' if year == 2026, detail
    local L26 = r(p50)
    keep if !missing(`c')
    collapse (mean) x = `c', by(sid year)
    bysort sid (year): gen double dl = ln(x / x[_n - 1]) if year == year[_n - 1] + 1
    collapse (mean) dl (count) pairs = dl, by(year)
    keep if inrange(year, 2019, 2026)
    sort year
    gen double idx = 1 if year == 2019
    replace idx = idx[_n - 1] * cond(missing(dl), 1, exp(dl)) if year > 2019
    quietly summarize idx if year == 2026
    gen double level = `L26' * idx / r(mean)
    gen fee = "`c'"
    list year pairs idx level, noobs clean
    append using "$data/chain.dta"
    quietly save "$data/chain.dta", replace
}

/******************************************************************************
  C  LEVELS BY YEAR: weekend, season, MER path, one more try, inflation
******************************************************************************/
* national fees, dues and inflation (see DEFINITIONS)
clear
input int year drug qual usdfnm pass dues_usef dues_usdf double cpi
2019 23 15 35 45  80  90 255.657
2020 23 15 35 45  80  90 258.811
2021 23 15 35 45  80  90 270.970
2022 23 15 35 45  80  90 292.655
2023 23 15 35 45  80  90 304.702
2024 23 15 35 45  80  90 313.689
2025 23 20 55 45  80 100 321.943
2026 25 20 55 85 100 100 331.787
end
tempfile nat
quietly save `nat'
use "$data/chain.dta", clear
keep year fee level
reshape wide level, i(year) j(fee) string
rename level* *
merge 1:1 year using `nat', nogen
sort year
gen double weekend     = stall + 2 * office + 2 * drug + 4 * cls
gen double weekend_cpi = weekend[1] * cpi / cpi[1]
gen double season      = 4 * weekend + 4 * 2 * qual + dues_usef + dues_usdf
gen double base        = office + drug + stall / 2
quietly summarize base if year == 2026
gen double pershow     = base * (1 + 40 / r(mean))
gen double tests_cost  = 46 * mer + 25 * fei
gen double shows_cost  = 41 * pershow
gen double path        = tests_cost + shows_cost
gen double one_ride    = mer
gen double one_show    = mer + pershow
gen double one_ride_fei = fei
gen double one_show_fei = fei + pershow
quietly save "$data/levels.dta", replace
export delimited using "$data/levels.csv", replace
* Expect (2019 -> 2026): weekend $401 -> $500 (+25%); at inflation $521 (CPI +30%);
*   stall $114 -> $150, office $31 -> $40, class $45 -> $55, FEI $55 -> $70;
*   season $1,896 -> $2,360 (dues 8% in 2026); per show $142 -> $180;
*   MER path $9,245 -> $11,660 (shows 63%); one more ride $44 -> $55;
*   one more show $187 -> $235; FEI ride $55 -> $70, FEI show $197 -> $250.
*   2023 MER path about $10,582. 2019 in 2026 dollars (x 1.298): weekend $521,
*   season $2,461, MER path $11,998, one more ride $58, one more show $242.
list year weekend weekend_cpi stall office cls mer fei season pershow path one_ride one_show, noobs clean
gen double pct_shows = 100 * shows_cost / path
list year pct_shows if year == 2026, noobs clean

/******************************************************************************
  F  CHARTS 1 AND 3, saved to $figs (same code as the cost-to-show do-file)
  Same numbers and look as the post's charts (the original post's palette:
  dark green, teal, gold, rust, beige). Close, not pixel-identical.
******************************************************************************/
global BG     "246 243 235"
global INK    "36 43 38"
global GREY   "108 111 105"
global GRID   "221 216 200"
global DKGREEN "47 84 70"
global TEAL   "95 149 131"
global GOLD   "224 180 106"
global RUST   "179 94 58"
global BEIGE  "221 213 197"
global TAN    "201 191 172"
global BAND   "235 227 214"
local D = char(36)
global SRC   "Publicly available prize lists for recognized dressage shows, 2018-2026, about 1,200 shows in 42 states."
global GBG   `"graphregion(color("$BG") margin(l=2 r=4 t=2 b=2)) plotregion(color("$BG") lcolor(none))"'
global TTL   `"pos(11) justification(left) span color("$INK") size(vlarge)"'
global SUB   `"pos(11) justification(left) span color("$GREY") size(medsmall)"'
global CAP   `"pos(7) span color("$RUST") size(medium)"'
global NOTE  `"pos(7) span color("$GREY") size(vsmall)"'
capture graph set window fontface "Inter"

* ---- F.1  Weekend over time: actual (green) vs kept pace with inflation (dotted rust) ----
use "$data/levels.dta", clear
sort year
gen wlab = "`D'" + string(round(weekend), "%9.0f")
quietly summarize weekend if year == 2019
local w19 = string(round(r(mean), 5), "%9.0fc")
quietly summarize weekend if year == 2026
local w26 = string(round(r(mean), 5), "%9.0fc")
local y26 = r(mean)
quietly summarize weekend_cpi if year == 2026
local c26 = string(round(r(mean)), "%9.0fc")
local c26r = string(round(r(mean), 5), "%9.0fc")
local yc26 = r(mean)
twoway (rarea weekend weekend_cpi year, color("$BAND") lwidth(none))                       ///
       (line weekend_cpi year, lcolor("$RUST") lwidth(thick) lpattern(shortdash))          ///
       (connected weekend year, lcolor("$DKGREEN") mcolor("$DKGREEN") mlcolor(white)        ///
            lwidth(vthick) msize(large) mlabel(wlab) mlabpos(6) mlabgap(3) mlabcolor("$DKGREEN") mlabsize(medium)), ///
    text(`yc26' 2026.2 "`D'`c26' if fees had" "kept pace with inflation", place(e) color("$RUST") size(medsmall)) ///
    text(`y26' 2026.2 "Actual cost", place(e) color("$DKGREEN") size(medsmall))           ///
    xlabel(2019(1)2026, labcolor("$INK") labsize(large) noticks) xscale(range(2018.7 2027.9)) ///
    ylabel(400(50)550, format(%9.0fc) angle(0) labcolor("$GREY") glcolor("$GRID") noticks) yscale(range(380 555)) ///
    ytitle("Cost of one show weekend (`D')", color("$GREY")) xtitle("Show season", color("$GREY")) ///
    title(`"{fontface "Lora":Show fees grew, but slower than prices overall}"', $TTL)       ///
    subtitle("Typical weekend: 4 classes, 2 office fees, 2 USEF drug fees and a stall", $SUB) ///
    caption(`"{fontface "Lora":A `D'`w19' weekend in 2019 costs `D'`w26' today, not the `D'`c26r' inflation alone would predict.}"', $CAP) ///
    note("$SRC Each show compared with its own prize list the year before. Inflation: CPI-U.", $NOTE) ///
    legend(off) $GBG xsize(12.8) ysize(8.1)
quietly graph export "$figs/1_weekend_cost_over_time.png", replace width(2400)

* ---- F.5  The MER path at 2019, 2023 and 2026 prices --------------------------------
use "$data/levels.dta", clear
keep if inlist(year, 2019, 2023, 2026)
gen x = _n
gen double s1 = shows_cost
gen double s2 = s1 + 46 * mer
gen double s3 = s2 + 25 * fei
gen zero = 0
gen double m1 = s1 / 2
gen double m2 = (s1 + s2) / 2
gen double m3 = (s2 + s3) / 2
gen l1 = "`D'" + string(round(s1), "%9.0fc")
gen l2 = "`D'" + string(round(s2 - s1), "%9.0fc")
gen l3 = "`D'" + string(round(s3 - s2), "%9.0fc")
gen tlab = "`D'" + string(round(s3), "%9.0fc")
twoway (rbar zero s1 x, barwidth(0.54) color("$GOLD") lwidth(none))    ///
       (rbar s1 s2 x, barwidth(0.54) color("$DKGREEN") lwidth(none))   ///
       (rbar s2 s3 x, barwidth(0.54) color("$TEAL") lwidth(none))      ///
       (scatter m1 x, msymbol(none) mlabel(l1) mlabpos(0) mlabcolor("$INK") mlabsize(medium)) ///
       (scatter m2 x, msymbol(none) mlabel(l2) mlabpos(0) mlabcolor(white) mlabsize(medium))  ///
       (scatter m3 x, msymbol(none) mlabel(l3) mlabpos(0) mlabcolor(white) mlabsize(medium))  ///
       (scatter s3 x, msymbol(none) mlabel(tlab) mlabpos(12) mlabcolor("$INK") mlabsize(large)), ///
    xlabel(1 "At 2019 prices" 2 "At 2023 prices" 3 "At 2026 prices", labcolor("$INK") labsize(large) noticks) ///
    xscale(range(0.5 3.5)) ylabel(none) yscale(range(0 12800))                   ///
    xtitle("") ytitle("Show fees for the whole path", color("$GREY"))           ///
    legend(order(3 "FEI tests (25)" 2 "Second-Fourth Level tests (46)" 1 "Per-show fees (41 shows)") ///
        cols(1) pos(3) region(color("$BG") lcolor(none)))                       ///
    title(`"{fontface "Lora":What the MER path costs in show fees}"', $TTL)                ///
    subtitle("Second Level to Grand Prix, the path a typical judge took (71 tests, 41 shows), priced with each year's fees", $SUB) ///
    caption(`"{fontface "Lora":The same path cost about `D'9,200 in 2019. It costs about `D'11,700 now.}"', $CAP) ///
    note("2026: `D'55/test (`D'70 FEI), `D'180/show (office, drug fee, half a weekend stall, about `D'40 other). Earlier years scaled by prize-list fee changes." ///
         "Excludes dues, travel and training. Publicly available prize lists for recognized dressage shows, 2018-2026.", $NOTE) ///
    $GBG xsize(12.8) ysize(8.1)
quietly graph export "$figs/3_mer_path_cost.png", replace width(2400)


/******************************************************************************
  H  HORSE-KEEPING PRICES
******************************************************************************/
* ---- H.1  Raw pull -----------------------------------------------------------
* RAW PULL: START
local prices_file  "xwalk_horse_prices_monthly.csv"
local farrier_file "xwalk_farrier_survey.csv"
import delimited using "$raw/xwalks/`prices_file'", clear varnames(1) encoding(utf-8)
* RAW PULL: END
keep series year month value
keep if year >= 2013
quietly save "$data/prices_monthly.dta", replace
export delimited using "$data/prices_monthly.csv", replace

* ---- H.2  Change 2019 -> 2026 (same months in both years) -------------------------
* Expect: inflation +30%; vet +55%; pet boarding/grooming +43%; feed +34%;
*   alfalfa hay +3% ($185 -> $190/ton); other hay -1% ($143 -> $141/ton).
capture program drop samemonths
program define samemonths, rclass
    * samemonths series y0 y1 [months]: % change y0 -> y1 over the months y1 has
    args s y0 y1 mlist
    use "$data/prices_monthly.dta", clear
    keep if series == "`s'"
    if "`mlist'" != "" keep if inlist(month, `mlist')
    quietly levelsof month if year == `y1', local(ms)
    gen byte keepm = 0
    foreach m of local ms {
        quietly replace keepm = 1 if month == `m'
    }
    quietly summarize value if year == `y0' & keepm
    local a = r(mean)
    quietly summarize value if year == `y1' & keepm
    local b = r(mean)
    return scalar a = `a'
    return scalar b = `b'
    return scalar p = 100 * (`b' / `a' - 1)
end

tempname P
postfile `P' str40 item str12 group double(a b p infl) using "$data/changes.dta", replace
samemonths CUUR0000SA0 2019 2026
local cpi = r(p)
samemonths CUUR0000SA0 2019 2025 "1, 4"
local cpi25 = r(p)
samemonths CUUR0000SA0 2020 2026
local cpi20 = r(p)
samemonths CUUR0000SS62054 2019 2026
post `P' ("Vet visits") ("horse") (r(a)) (r(b)) (r(p)) (`cpi')
samemonths CUUR0000SS62053 2019 2026
post `P' ("Boarding and grooming (pets)") ("horse") (r(a)) (r(b)) (r(p)) (`cpi')
samemonths PCU311119311119 2019 2026
post `P' ("Feed") ("horse") (r(a)) (r(b)) (r(p)) (`cpi')
* Expect: barn pay $13.71 -> $18.15 an hour, +32% (2019 -> early 2025; inflation +26%)
samemonths WAGE_ANIMAL 2019 2025 "1, 4"
post `P' ("Barn worker pay (to 2025)") ("horse") (r(a)) (r(b)) (r(p)) (`cpi25')

* farrier: Expect trim $51 -> $61 (+19%), trim + 4 shoes $155 -> $184 (+19%), 2020 -> 2026
preserve
* RAW PULL: START
import delimited using "$raw/xwalks/`farrier_file'", clear varnames(1) encoding(utf-8)
* RAW PULL: END
quietly summarize price if item == "shoes" & survey_year == 2020
local fa = r(mean)
quietly summarize price if item == "shoes" & survey_year == 2026
local fb = r(mean)
quietly summarize price if item == "trim" & survey_year == 2020
local ta = r(mean)
quietly summarize price if item == "trim" & survey_year == 2026
local tb = r(mean)
restore
post `P' ("Farrier: trim and 4 shoes (2020-)") ("horse") (`fa') (`fb') (100 * (`fb' / `fa' - 1)) (`cpi20')
display "Farrier trim: " %6.2f `ta' " -> " %6.2f `tb' " (" %4.1f 100 * (`tb' / `ta' - 1) "%)"
samemonths HAY_ALF 2019 2026
post `P' ("Hay: alfalfa") ("horse") (r(a)) (r(b)) (r(p)) (`cpi')
samemonths HAY_OTH 2019 2026
post `P' ("Hay: grass and other") ("horse") (r(a)) (r(b)) (r(p)) (`cpi')

* getting to the show. Expect: diesel $3.07 -> $5.34 a gallon (+74%), gas $2.64 -> $4.01
*   (+52%), hotels +15%. Trip: 145 miles round trip at 10 mpg hauling (a guess) = 14.5
*   gallons: diesel about $45 -> $77, gas about $38 -> $58.
samemonths APU000074717 2019 2026
post `P' ("Diesel") ("travel") (r(a)) (r(b)) (r(p)) (`cpi')
display "Diesel for a 145-mile round trip at 10 mpg: " %6.2f 14.5 * r(a) " -> " %6.2f 14.5 * r(b)
samemonths APU000074714 2019 2026
post `P' ("Gas") ("travel") (r(a)) (r(b)) (r(p)) (`cpi')
display "Gas for a 145-mile round trip at 10 mpg: " %6.2f 14.5 * r(a) " -> " %6.2f 14.5 * r(b)
samemonths CUUR0000SEHB02 2019 2026
post `P' ("Hotels and motels") ("travel") (r(a)) (r(b)) (r(p)) (`cpi')

* show fees from section C. Expect: weekend +25% ($402 -> $500), stall +32%, class +22%
use "$data/levels.dta", clear
sort year
foreach v in weekend stall cls {
    local a`v' = `v'[1]
    local b`v' = `v'[_N]
}
post `P' ("Show weekend") ("show") (`aweekend') (`bweekend') (100 * (`bweekend' / `aweekend' - 1)) (`cpi')
post `P' ("Weekend stall at a show") ("show") (`astall') (`bstall') (100 * (`bstall' / `astall' - 1)) (`cpi')
post `P' ("Class fee: Training-Fourth") ("show") (`acls') (`bcls') (100 * (`bcls' / `acls' - 1)) (`cpi')
postclose `P'
use "$data/changes.dta", clear
gen faster = p > infl + 0.5
format a b %9.2f
format p infl %5.1f
list item a b p infl faster, noobs clean
export delimited using "$data/changes.csv", replace
display "Inflation 2019 -> 2026 (same months): " %4.1f `cpi' "%"

* ---- H.3  Yearly index, 2019 = 100 ---------------------------------------------
* Expect (2026): vet 154.7, feed 133.8, other hay 99.4, prices overall 130.3,
*   show weekend 124.5. Peaks: feed 140.8 (2022), other hay 122.8 (2023).
use "$data/prices_monthly.dta", clear
collapse (mean) value, by(series year)
gen double b19 = value if year == 2019
bysort series (b19): replace b19 = b19[1]
gen double idx = 100 * value / b19
drop b19
merge m:1 year using "$data/levels.dta", keepusing(weekend) nogen keep(master match)
quietly summarize weekend if year == 2019
gen double idx_weekend = 100 * weekend / r(mean)
quietly save "$data/prices_yearly.dta", replace
export delimited using "$data/prices_yearly.csv", replace
keep series year idx
replace series = subinstr(series, "0000", "", .)
reshape wide idx, i(year) j(series) string
merge 1:1 year using "$data/levels.dta", keepusing(weekend) nogen
quietly summarize weekend if year == 2019
gen double idxweekend = 100 * weekend / r(mean)
drop weekend
sort year
quietly save "$data/prices_yearly_wide.dta", replace
list year idxCUURSS62054 idxPCU311119311119 idxHAY_OTH idxCUURSA0 idxweekend, noobs clean


* ---- H.4  Board index: what a boarding barn pays ------------------------------------
* Weights: a published 2016 extension budget for full board (25 horses, about $351 per
* horse per month in costs), dollars per horse per year: labor 824, hay + salt 692,
* bedding 780, facility (depreciation, interest, repairs, pasture, taxes, waste) 1,373.64,
* utilities 432, insurance 109.13. Prices: labor = farm animal workers' wage (to 2024;
* 2025-2026 carried forward with all private wages, CEU0500000008), hay = HAY_OTH,
* bedding = PPI sawmills (PCU321113321113), facility = PPI construction materials
* (WPUSI012011), utilities = CPI electricity (CUUR0000SEHF01), insurance = CPI-U.
* Expect (2019 = 100): 2013 91.3, 2016 90.8, 2020 103.5, 2021 123.5, 2022 133.9,
*   2023 127.9, 2024 126.8, 2025 128.2, 2026 135.0 (+35%); sample barn cost about
*   $386 -> $522 a month. Parts 2019 -> 2026: labor +37%, hay -1%, bedding +26%,
*   facility +56%, utilities +43%, insurance +30%.
use "$data/prices_monthly.dta", clear
* all private wages: 2026 vs the same months of 2025
quietly levelsof month if series == "CEU0500000008" & year == 2026, local(ms26)
gen byte m26 = 0
foreach m of local ms26 {
    quietly replace m26 = 1 if month == `m'
}
quietly summarize value if series == "CEU0500000008" & year == 2026
local ahe26 = r(mean)
quietly summarize value if series == "CEU0500000008" & year == 2025 & m26
local ahe25s = r(mean)
drop m26
keep if inlist(series, "WAGE_ANIMAL", "CEU0500000008", "HAY_OTH", "PCU321113321113", "WPUSI012011", "CUUR0000SEHF01", "CUUR0000SA0")
collapse (mean) value, by(series year)
replace series = "AHE" if series == "CEU0500000008"
replace series = "WAGE" if series == "WAGE_ANIMAL"
replace series = "BED" if series == "PCU321113321113"
replace series = "FAC" if series == "WPUSI012011"
replace series = "UTIL" if series == "CUUR0000SEHF01"
replace series = "CPI" if series == "CUUR0000SA0"
replace series = "HAY" if series == "HAY_OTH"
reshape wide value, i(year) j(series) string
rename value* *
sort year
* labor: farm wage to 2024, then all private wages
gen double LAB = WAGE if year <= 2024
replace LAB = LAB[_n - 1] * AHE / AHE[_n - 1] if year == 2025
replace LAB = LAB[_n - 1] * `ahe26' / `ahe25s' if year == 2026
local tot = 824 + 692 + 780 + 1373.64 + 432 + 109.13
foreach v in LAB HAY BED FAC UTIL CPI {
    quietly summarize `v' if year == 2016
    gen double r_`v' = `v' / r(mean)
}
gen double board = (824 * r_LAB + 692 * r_HAY + 780 * r_BED + 1373.64 * r_FAC + 432 * r_UTIL + 109.13 * r_CPI) / `tot'
quietly summarize board if year == 2016
gen double board_cost = 351 * board / r(mean)
quietly summarize board if year == 2019
replace board = 100 * board / r(mean)
foreach v in LAB HAY BED FAC UTIL CPI {
    quietly summarize `v' if year == 2019
    local a = r(mean)
    quietly summarize `v' if year == 2026
    display "`v' 2019 -> 2026: " %5.1f 100 * (r(mean) / `a' - 1) "%"
}
list year board board_cost, noobs clean
keep year board board_cost
quietly save "$data/board_index.dta", replace
export delimited using "$data/board_index.csv", replace
quietly summarize board if year == 2026
local bch = r(mean) - 100
quietly summarize board_cost if year == 2019
local bc19 = r(mean)
quietly summarize board_cost if year == 2026
local bc26 = r(mean)
use "$data/changes.dta", clear
drop if item == "Boarding and grooming (pets)"
quietly summarize infl if item == "Vet visits"
local cpi_b = r(mean)
local nn = _N + 1
set obs `nn'
replace item = "Board (barn cost index)" in `nn'
replace group = "horse" in `nn'
replace a = `bc19' in `nn'
replace b = `bc26' in `nn'
replace p = `bch' in `nn'
replace infl = `cpi_b' in `nn'
gen byte ord = _n
replace ord = 1.5 if item == "Board (barn cost index)"
sort ord
drop ord
quietly save "$data/changes.dta", replace
export delimited using "$data/changes.csv", replace

/******************************************************************************
  G  MORE CHARTS (palette and globals from section F above)
******************************************************************************/
* ---- G.0  What a show weekend is made of (stacked by part) -------------------------
* Expect (2019 -> 2026): classes $180 -> $220 (+22%), stall $114 -> $150 (+32%),
*   office $62 -> $80 (+30%), drug $46 -> $50 (+9%); total $402 -> $500.
use "$data/levels.dta", clear
sort year
gen double p1 = 4 * cls
gen double p2 = p1 + stall
gen double p3 = p2 + 2 * office
gen double p4 = p3 + 2 * drug
gen zero = 0
gen double m1 = p1 / 2
gen double m2 = (p1 + p2) / 2
gen double m3 = (p2 + p3) / 2
gen double m4 = (p3 + p4) / 2
gen l1 = "`D'" + string(round(p1), "%9.0f")
gen l2 = "`D'" + string(round(p2 - p1), "%9.0f")
gen l3 = "`D'" + string(round(p3 - p2), "%9.0f")
gen l4 = "`D'" + string(round(p4 - p3), "%9.0f")
gen tl = "`D'" + string(round(p4), "%9.0f")
foreach v in cls stall office drug {
    local c_`v' = string(round(100 * (`v'[_N] / `v'[1] - 1)), "%9.0f")
}
list year p1 p2 p3 p4, noobs clean
twoway (rbar zero p1 year, barwidth(0.62) color("$DKGREEN") lwidth(none))           ///
       (rbar p1 p2 year, barwidth(0.62) color("$TEAL") lwidth(none))                ///
       (rbar p2 p3 year, barwidth(0.62) color("$GOLD") lwidth(none))                ///
       (rbar p3 p4 year, barwidth(0.62) color("$BEIGE") lwidth(none))               ///
       (scatter m1 year, msymbol(none) mlabel(l1) mlabpos(0) mlabcolor(white) mlabsize(small)) ///
       (scatter m2 year, msymbol(none) mlabel(l2) mlabpos(0) mlabcolor(white) mlabsize(small)) ///
       (scatter m3 year, msymbol(none) mlabel(l3) mlabpos(0) mlabcolor("$INK") mlabsize(small)) ///
       (scatter m4 year, msymbol(none) mlabel(l4) mlabpos(0) mlabcolor("$INK") mlabsize(small)) ///
       (scatter p4 year, msymbol(none) mlabel(tl) mlabpos(12) mlabcolor("$INK") mlabsize(medium)), ///
    xlabel(2019(1)2026, labcolor("$INK") labsize(large) noticks) ylabel(none) yscale(range(0 560)) ///
    xtitle("Show season", color("$GREY")) ytitle("Cost of one show weekend, by part", color("$GREY")) ///
    legend(order(4 "2 USEF drug fees (+`c_drug'% since 2019)" 3 "2 office fees (+`c_office'%)" ///
                 2 "1 weekend stall (+`c_stall'%)" 1 "4 classes (+`c_cls'%)") cols(1) pos(3) region(color("$BG") lcolor(none))) ///
    title(`"{fontface "Lora":What a show weekend is made of}"', $TTL)                          ///
    subtitle("Typical member weekend at Training-Fourth Level: 4 classes, a stall, 2 office and 2 drug fees", $SUB) ///
    caption(`"{fontface "Lora":Classes are almost half the bill. Only the stall rose faster than prices overall (+30%).}"', $CAP) ///
    note("$SRC Show fees only: no hauling, hotel, shavings, coaching or vet.", $NOTE)          ///
    $GBG xsize(12.8) ysize(8.1)
quietly graph export "$figs/2_weekend_parts.png", replace width(2400)

* ---- G.1  And the horse? What got more expensive, 2019 to 2026 ----------------------------------
use "$data/changes.dta", clear
gen k = _n + 1
replace k = k + 2 if group == "travel"
replace k = k + 4 if group == "show"
gen faster = p > infl + 0.5
gen str40 blab = cond(p >= 0, "+", "") + string(round(p), "%9.0f") + "%"
replace blab = blab + "   `D'" + string(a, "%9.2f") + " -> `D'" + string(b, "%9.2f") + " an hour" if strpos(item, "Barn")
replace blab = blab + "   `D'" + string(a, "%9.2f") + " -> `D'" + string(b, "%9.2f") + " a gallon" if inlist(item, "Diesel", "Gas")
replace blab = blab + "   sample barn: `D'" + string(round(a, 10), "%9.0f") + " -> `D'" + string(round(b, 10), "%9.0f") + " a month in costs" if strpos(item, "Board")
replace blab = blab + "   `D'" + string(round(a), "%9.0f") + " -> `D'" + string(round(b), "%9.0f") if strpos(item, "Hay") | strpos(item, "Farrier") | group == "show"
quietly summarize infl if item == "Vet visits"
local cpi = r(mean)
local ylab `"1 "{bf:KEEPING A HORSE}" 10 "{bf:GETTING TO THE SHOW}" 15 "{bf:SHOW FEES}""'
forvalues i = 1/`=_N' {
    local ylab `"`ylab' `=k[`i']' "`=item[`i']'""'
}
twoway (function y = 18.6, range(`=`cpi' - 4' `=`cpi' + 4') recast(area) base(0.4) color("$BAND") lwidth(none)) ///
       (bar p k if faster, horizontal barwidth(0.5) color("$RUST"))                      ///
       (bar p k if !faster, horizontal barwidth(0.5) color("$DKGREEN"))                  ///
       (scatter k p, msymbol(none) mlabel(blab) mlabpos(3) mlabgap(2) mlabcolor("$INK") mlabsize(medsmall)), ///
    text(0.2 `cpi' "Inflation ~`=round(`cpi')'%", color("$GREY") size(small))           ///
    yscale(reverse range(0 18.7)) ylabel(`ylab', angle(0) labcolor("$INK") labsize(small) noticks nogrid) ///
    xscale(range(-5 90)) xlabel(none) xline(0, lcolor("$GREY")) xtitle("Change in price from 2019 to 2026 (%)", color("$GREY")) ytitle("") ///
    legend(order(2 "Rose faster than inflation" 3 "Rose slower than inflation") rows(1) pos(12) region(color("$BG") lcolor(none))) ///
    title(`"{fontface "Lora":What got more expensive, 2019 to 2026}"', $TTL)               ///
    subtitle("Change in price of keeping a horse, getting to a show, and the show fees themselves", $SUB) ///
    caption(`"{fontface "Lora":Fuel, the vet and board rose fastest. Show fees, hotels and hay rose slower than prices.}"', $CAP) ///
    note("Publicly available price data (price indexes, fuel prices, hay prices, farm wages, farrier trade surveys) and prize lists." ///
         "Vet: index for pets (no horse-only index). Board: barn cost index (labor, hay, bedding, barn, utilities). Barn pay: 2019 to early 2025. Farrier: 2020 to 2026, rough.", $NOTE) ///
    $GBG xsize(11) ysize(11.5)
quietly graph export "$figs/4_vs_horse_costs.png", replace width(2100)

* ---- G.2  Extra: over time, 2019 = 100 ----------------------------------------------------
use "$data/prices_yearly_wide.dta", clear
sort year
local lv = idxCUURSS62054[_N]
local lf = idxPCU311119311119[_N] + 3
local lh = idxHAY_OTH[_N]
local lc = idxCUURSA0[_N] - 2
local lw = idxweekend[_N] - 3
twoway (line idxCUURSS62054 year, lcolor("$RUST") lwidth(vthick))                       ///
       (line idxPCU311119311119 year, lcolor("$GOLD") lwidth(thick))                     ///
       (line idxHAY_OTH year, lcolor("$TEAL") lwidth(thick))                             ///
       (line idxCUURSA0 year, lcolor("$GREY") lwidth(thick) lpattern(shortdash))         ///
       (connected idxweekend year if year >= 2019, lcolor("$DKGREEN") mcolor("$DKGREEN") mlcolor(white) lwidth(vthick) msize(medium)), ///
    yline(100, lcolor("$GREY") lwidth(thin))                                             ///
    text(`lv' 2026.2 "Vet visits", place(e) color("$RUST") size(medsmall))               ///
    text(`lf' 2026.2 "Feed", place(e) color("$GOLD") size(medsmall))                     ///
    text(`lc' 2026.2 "Prices overall", place(e) color("$GREY") size(medsmall))           ///
    text(`lw' 2026.2 "Show weekend", place(e) color("$DKGREEN") size(medsmall))          ///
    text(`lh' 2026.2 "Hay (grass and other)", place(e) color("$TEAL") size(medsmall))    ///
    xlabel(2013(2)2025, labcolor("$INK") labsize(large) noticks) xscale(range(2012.7 2029.5)) ///
    ylabel(80(20)160, angle(0) labcolor("$GREY") glcolor("$GRID") noticks) yscale(range(75 162)) ///
    ytitle("Price compared with 2019 (2019 = 100)", color("$GREY")) xtitle("Year", color("$GREY")) ///
    title(`"{fontface "Lora":Hay and feed swing. The vet bill only goes up.}"', $TTL)      ///
    subtitle("Price compared with 2019 (2019 = 100), yearly average", $SUB)               ///
    caption(`"{fontface "Lora":Hay is back near 2019 prices after the 2022-23 spike. Vet prices never came down.}"', $CAP) ///
    note("Publicly available price data and prize lists for recognized dressage shows. 2026 = January to November (hay: to October).", $NOTE) ///
    legend(off) $GBG xsize(12.8) ysize(8.1)
quietly graph export "$figs/extra_over_time.png", replace width(2400)

* ---- G.3  Extra: board index over time --------------------------------------------
use "$data/board_index.dta", clear
merge 1:1 year using "$data/prices_yearly_wide.dta", keepusing(idxCUURSA0) nogen
sort year
quietly summarize board if year == 2026
local lb = r(mean) + 2
local bch = string(round(r(mean) - 100), "%9.0f")
quietly summarize idxCUURSA0 if year == 2026
local lc = r(mean) - 3
local cch = string(round(r(mean) - 100), "%9.0f")
twoway (line idxCUURSA0 year, lcolor("$GREY") lwidth(thick) lpattern(shortdash))         ///
       (connected board year, lcolor("$RUST") mcolor("$RUST") mlcolor(white) lwidth(vthick) msize(medium)), ///
    yline(100, lcolor("$GREY") lwidth(thin))                                             ///
    text(`lb' 2026.2 "Board index", place(e) color("$RUST") size(medsmall))              ///
    text(`lc' 2026.2 "Prices overall", place(e) color("$GREY") size(medsmall))           ///
    xlabel(2013(2)2025, labcolor("$INK") labsize(large) noticks) xscale(range(2012.7 2028.5)) ///
    ylabel(80(20)140, angle(0) labcolor("$GREY") glcolor("$GRID") noticks) yscale(range(80 145)) ///
    ytitle("Cost compared with 2019 (2019 = 100)", color("$GREY")) xtitle("Year", color("$GREY")) ///
    title(`"{fontface "Lora":What it costs a barn to keep your horse}"', $TTL)            ///
    subtitle("Board index: what a boarding barn pays for labor, hay, bedding, the barn and utilities (2019 = 100)", $SUB) ///
    caption(`"{fontface "Lora":Full board costs a barn about `bch'% more than in 2019; prices overall, `cch'%.}"', $CAP) ///
    note("Publicly available price data (wages, hay prices, producer and consumer price indexes), weighted by a published 2016 extension budget for full board.", $NOTE) ///
    legend(off) $GBG xsize(12.8) ysize(8.1)
quietly graph export "$figs/extra_board_index.png", replace width(2400)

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
