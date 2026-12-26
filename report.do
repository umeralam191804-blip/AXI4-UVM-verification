# Builds coverage_report.txt from the last run and prints it in the transcript.
# run.do calls this at the end. To rebuild it on its own, type:  do report.do
# Every number is read from axi.ucdb (coverage) and sim.log (UVM messages).

namespace eval axi_report {
  variable out ""
  variable W 78

  proc p {{s ""}} { variable out; append out $s "\n" }
  proc line {c} { variable W; p [string repeat $c $W] }
  proc title {s} { p; line "-"; p "  $s"; line "-" }
  proc bar {pct} {
    set n [expr {int($pct / 5.0)}]
    return "\[[string repeat # $n][string repeat . [expr {20 - $n}]]\]"
  }
  # first match of a pattern in the log, or "n/a" if it is not there
  proc grab {pat txt} {
    if {[regexp -line $pat $txt -> v]} { return $v }
    return "n/a"
  }
  proc slurp {f} { set h [open $f r]; set t [read $h]; close $h; return $t }

  proc build {} {
    variable out ""
    foreach f {axi.ucdb sim.log} {
      if {![file exists $f]} { echo "report.do: $f not found, type: do run.do"; return }
    }
    vcover report -details -cvg -output cov_raw.tmp axi.ucdb
    set raw [slurp cov_raw.tmp]
    file delete cov_raw.tmp
    set log [slurp sim.log]

    # ---- read the coverage: groups, coverpoints/crosses, bins ----
    set groups {}; set points {}; set cur ""; set grp ""
    foreach l [split $raw "\n"] {
      if {[regexp {^\s*TYPE\s+\S*/(\S+)\s+([\d.]+)%} $l -> n pct]} {
        # Questa may list a group twice, keep the first
        set grp ""; set cur ""
        if {![info exists gpct($n)]} { set grp $n; set gpct($n) $pct; lappend groups $n }
      } elseif {[regexp {^\s*Covergroup instance} $l]} {
        set grp ""; set cur ""
      } elseif {$grp ne "" && [regexp {^\s*(Coverpoint|Cross)\s+(\S+)\s+([\d.]+)%} $l -> k n pct]} {
        set cur $n; lappend points $n
        set kind($n) $k; set cpct($n) $pct; set bins($n) {}; set nhit($n) 0; set ntot($n) 0
      } elseif {$cur ne "" && [regexp {covered/total bins:\s+(\d+)\s+(\d+)} $l -> a b]} {
        set nhit($cur) $a; set ntot($cur) $b
      } elseif {$cur ne "" && [regexp {^\s+bin\s+(\S+)\s+(\d+)\s+(\d+)} $l -> n h goal]} {
        regsub -all {auto\[([^\]]*)\]} $n {\1} n
        lappend bins($cur) [list $n $h $goal]
      }
    }
    if {![llength $points]} { echo "report.do: no coverage found in axi.ucdb"; return }

    # ---- read the UVM messages ----
    set test  [grab {Running test (\w+)} $log]
    set simt  [grab {^#?\s*Time: (\d+ \w+)} $log]
    set ok    [grab {\[SCB\] bytes passed=(\d+)} $log]
    set bad   [grab {\[SCB\] bytes passed=\d+ failed=(\d+)} $log]
    foreach s {WARNING ERROR FATAL} { set u($s) [grab "UVM_$s :\\s+(\\d+)" $log] }
    set pass  [expr {$u(ERROR) eq "0" && $u(FATAL) eq "0" && $bad eq "0" && $ok ne "n/a" && $ok > 0}]

    set th 0; set tt 0
    foreach c $points { incr th $nhit($c); incr tt $ntot($c) }

    # ---- write the report ----
    line "="
    p "                AXI4 SLAVE  -  UVM FUNCTIONAL COVERAGE REPORT"
    line "="
    p [format "  %-18s: %s" "Test" $test]
    p [format "  %-18s: %s" "Simulator" [string trim [vsimVersionString]]]
    p [format "  %-18s: %s" "Simulated time" $simt]
    p [format "  %-18s: %s" "Report made" [clock format [clock seconds] -format "%d %b %Y  %H:%M"]]
    p
    p [format "  %-18s: %s" "TEST RESULT" [expr {$pass ? "PASSED" : "FAILED"}]]
    p [format "  %-18s: %d of %d" "BINS HIT" $th $tt]
    foreach g $groups { p [format "  %-18s: %s%%" "COVERAGE $g" $gpct($g)] }

    title "1. SCOREBOARD AND UVM MESSAGES"
    foreach b $bins(cp_op) { p [format "  %-30s %8s" "[lindex $b 0] transactions" [lindex $b 1]] }
    p [format "  %-30s %8s" "Read bytes matched" $ok]
    p [format "  %-30s %8s" "Read bytes mismatched" $bad]
    foreach s {WARNING ERROR FATAL} { p [format "  %-30s %8s" "UVM_$s" $u($s)] }

    title "2. COVERAGE SUMMARY"
    p [format "  %-16s %-11s %9s  %-22s %8s  %s" "Name" "Type" "Bins" "" "Coverage" ""]
    foreach c $points {
      p [format "  %-16s %-11s %9s  %-22s %7s%%  %s" $c $kind($c) "$nhit($c)/$ntot($c)" \
         [bar $cpct($c)] $cpct($c) [expr {$nhit($c) == $ntot($c) ? "OK" : "GAP"}]]
    }

    title "3. EVERY BIN"
    foreach c $points {
      p
      p "  $c  ($cpct($c)%)"
      foreach b $bins($c) {
        lassign $b n h goal
        p [format "      %-34s %8s hits   %s" $n $h [expr {$h >= $goal ? "covered" : "NOT HIT  <--"}]]
      }
    }

    title "4. COVERAGE GAPS"
    set gaps 0
    foreach c $points {
      foreach b $bins($c) {
        if {[lindex $b 1] < [lindex $b 2]} { incr gaps; p "  $gaps. $c : bin '[lindex $b 0]' was not hit" }
      }
    }
    if {!$gaps} { p "  None. Every bin was hit." }
    p
    line "="

    set h [open coverage_report.txt w]; puts -nonewline $h $out; close $h
    foreach l [split [string trimright $out "\n"] "\n"] { echo $l }
    echo "Saved as [file join [pwd] coverage_report.txt]"
    echo "To open it in Notepad, type:  exec notepad coverage_report.txt &"
  }
}
axi_report::build
