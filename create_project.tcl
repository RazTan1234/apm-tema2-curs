# Creeaza proiectul Vivado pentru automatul de bauturi pe Nexys A7-100T.
#
# In Vivado: Tools -> Run Tcl Script... -> alegi acest fisier. ATAT.
#
# Scriptul are nevoie de Verilog-ul generat de Vitis HLS (automat_bauturi.v):
#   1. daca ai setat hls_rtl_dir in Tcl Console inainte, se foloseste acel folder:
#          set hls_rtl_dir C:/drum/catre/folderul/cu/automat_bauturi.v
#          source C:/drum/catre/create_project.tcl
#   2. altfel, cel mai nou automat_bauturi.v gasit in acest folder (.../syn/verilog,
#      .../impl/verilog sau .../ip/hdl/verilog);
#   3. daca nu exista inca, scriptul RULEAZA SINGUR HLS (run_hls.tcl: C Simulation +
#      C Synthesis), cu Vitis HLS instalat langa Vivado, apoi continua. Dureaza 1-3 minute,
#      timp in care Vivado pare blocat.
#
# Dupa o modificare in codul C, sterge folderul automat_hls/ si ruleaza din nou scriptul.

set origin [file dirname [file normalize [info script]]]

proc find_hls_rtl {dir skip} {
    set found {}
    foreach sub [glob -nocomplain -types d -directory $dir *] {
        if {[file tail $sub] in $skip} { continue }
        set candidate [file join $sub automat_bauturi.v]
        set parent [file tail [file dirname $sub]]
        if {[file tail $sub] eq "verilog" && $parent in {syn impl hdl} && [file isfile $candidate]} {
            lappend found $candidate
        }
        set found [concat $found [find_hls_rtl $sub $skip]]
    }
    return $found
}

# Cauta Vitis HLS: in PATH sau instalat langa Vivado. Intoarce comanda care ruleaza run_hls.tcl.
proc find_hls_tool {} {
    set p [auto_execok vitis_hls]
    if {$p ne ""} { return [concat $p [list -f run_hls.tcl]] }
    set p [auto_execok vitis-run]
    if {$p ne ""} { return [concat $p [list --mode hls --tcl run_hls.tcl]] }
    if {![info exists ::env(XILINX_VIVADO)]} { return "" }

    set viv  [file normalize $::env(XILINX_VIVADO)]
    set ver  [file tail $viv]
    set up1  [file dirname $viv]
    set up2  [file dirname $up1]
    set cand [list \
        [list [file join $up2 Vitis_HLS $ver bin vitis_hls] -f run_hls.tcl] \
        [list [file join $up2 Vitis $ver bin vitis_hls] -f run_hls.tcl] \
        [list [file join $up1 Vitis bin vitis-run] --mode hls --tcl run_hls.tcl] \
        [list [file join $up1 Vitis bin vitis_hls] -f run_hls.tcl]]
    # ex.: C:/Xilinx/Vivado/2023.1 -> C:/Xilinx/Vitis_HLS/2023.1/bin/vitis_hls.bat
    #      C:/Xilinx/2025.2/Vivado -> C:/Xilinx/2025.2/Vitis/bin/vitis-run.bat
    foreach c $cand {
        set exe [lindex $c 0]
        foreach ext {.bat ""} {
            if {[file isfile $exe$ext]} { return [concat [list $exe$ext] [lrange $c 1 end]] }
        }
    }
    return ""
}

proc newest_hls_rtl {origin} {
    set rtl_dir ""
    set newest -1
    foreach f [find_hls_rtl $origin {vivado_project .git .Xil fpga sim csim}] {
        if {[file mtime $f] > $newest} {
            set newest [file mtime $f]
            set rtl_dir [file dirname $f]
        }
    }
    return $rtl_dir
}

if {[info exists ::hls_rtl_dir]} {
    set rtl_dir [file normalize $::hls_rtl_dir]
    if {![file isfile [file join $rtl_dir automat_bauturi.v]]} {
        error "Nu exista automat_bauturi.v in $rtl_dir"
    }
} else {
    set rtl_dir [newest_hls_rtl $origin]
    if {$rtl_dir eq ""} {
        set cmd [find_hls_tool]
        if {$cmd eq ""} {
            error "Nu gasesc automat_bauturi.v si nici Vitis HLS instalat langa Vivado.\
\nRuleaza HLS manual, din folderul $origin :  vitis_hls -f run_hls.tcl\
\n(sau, in Vitis 2025.2: C Simulation + C Synthesis pe componenta automat_bauturi),\
\napoi ruleaza din nou acest script."
        }
        puts "Nu exista inca Verilog-ul generat de HLS. Rulez HLS acum (1-3 minute):"
        puts "    $cmd"
        set old_dir [pwd]
        cd $origin
        set rc [catch {exec {*}$cmd 2>@1} out]
        cd $old_dir
        puts $out
        set rtl_dir [newest_hls_rtl $origin]
        if {$rtl_dir eq ""} {
            error "HLS nu a generat automat_bauturi.v (vezi mesajele de mai sus).\
\nRuleaza manual, din folderul $origin :  vitis_hls -f run_hls.tcl"
        }
        puts "HLS gata."
    }
}

set hls_rtl [lsort [glob -directory $rtl_dir *.v]]
puts "RTL generat de HLS folosit din: $rtl_dir"
foreach f $hls_rtl { puts "    [file tail $f]" }

# HLS poate redenumi portul "rst" din C (ex. rst_r): il citim din RTL-ul generat.
set fh [open [file join $rtl_dir automat_bauturi.v] r]
set rtl_text [read $fh]
close $fh
if {![regexp {\minput\s+(?:\[0:0\]\s+)?(rst\w*)\s*;} $rtl_text -> rst_port]} {
    error "Nu gasesc portul de reset (rst...) in [file join $rtl_dir automat_bauturi.v]"
}
puts "Portul de reset al modulului HLS: $rst_port"

create_project automat_bauturi_fpga [file join $origin vivado_project] -part xc7a100tcsg324-1 -force

add_files -fileset sources_1 $hls_rtl
add_files -fileset sources_1 [file join $origin fpga automat_top.v]
add_files -fileset sim_1     [file join $origin fpga automat_top_tb.v]
add_files -fileset constrs_1 [file join $origin fpga nexys_a7.xdc]

set_property verilog_define [list RST_PORT=$rst_port] [get_filesets sources_1]
set_property verilog_define [list RST_PORT=$rst_port] [get_filesets sim_1]
set_property top AUTOMAT_TOP    [get_filesets sources_1]
set_property top AUTOMAT_TOP_TB [get_filesets sim_1]
# testbench-ul are nevoie de ~4 ms simulati si se opreste singur cu $finish
set_property -name {xsim.simulate.runtime} -value {10ms} -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Proiect creat in [file join $origin vivado_project]"
