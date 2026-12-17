# Creeaza proiectul Vivado pentru automatul de bauturi pe Nexys A7-100T.
#
# In Vivado: Tools -> Run Tcl Script... -> alegi acest fisier.
# Inainte trebuie rulat HLS (run_hls.tcl sau Vitis 2025.2), ca sa existe automat_bauturi.v.
#
# RTL-ul generat de HLS este ales astfel:
#   1. daca ai setat hls_rtl_dir in Tcl Console inainte, se foloseste acel folder:
#          set hls_rtl_dir C:/drum/catre/folderul/cu/automat_bauturi.v
#          source C:/drum/catre/create_project.tcl
#   2. altfel, cel mai nou automat_bauturi.v gasit in acest folder, in .../syn/verilog,
#      .../impl/verilog sau .../ip/hdl/verilog.
#
# Dupa o noua sinteza HLS, ruleaza din nou acest script.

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

if {[info exists ::hls_rtl_dir]} {
    set rtl_dir [file normalize $::hls_rtl_dir]
    if {![file isfile [file join $rtl_dir automat_bauturi.v]]} {
        error "Nu exista automat_bauturi.v in $rtl_dir"
    }
} else {
    set rtl_dir ""
    set newest -1
    foreach f [find_hls_rtl $origin {vivado_project .git .Xil fpga sim csim}] {
        if {[file mtime $f] > $newest} {
            set newest [file mtime $f]
            set rtl_dir [file dirname $f]
        }
    }
    if {$rtl_dir eq ""} {
        error "Nu gasesc automat_bauturi.v generat de HLS sub $origin.\
\nRuleaza intai HLS: vitis_hls -f run_hls.tcl (sau C Synthesis in Vitis 2025.2)."
    }
}

set hls_rtl [lsort [glob -directory $rtl_dir *.v]]
puts "RTL generat de HLS folosit din: $rtl_dir"
foreach f $hls_rtl { puts "    [file tail $f]" }

create_project automat_bauturi_fpga [file join $origin vivado_project] -part xc7a100tcsg324-1 -force

add_files -fileset sources_1 $hls_rtl
add_files -fileset sources_1 [file join $origin fpga automat_top.v]
add_files -fileset sim_1     [file join $origin fpga automat_top_tb.v]
add_files -fileset constrs_1 [file join $origin fpga nexys_a7.xdc]

set_property top AUTOMAT_TOP    [get_filesets sources_1]
set_property top AUTOMAT_TOP_TB [get_filesets sim_1]
# testbench-ul are nevoie de ~4 ms simulati si se opreste singur cu $finish
set_property -name {xsim.simulate.runtime} -value {10ms} -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Proiect creat in [file join $origin vivado_project]"
