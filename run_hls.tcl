# Fluxul complet Vitis HLS (varianta clasica, ex. Vitis HLS 2023.1 din laborator):
# C simulation -> C synthesis -> export IP.
#
# Din folderul repo-ului (cel care contine acest fisier):
#     vitis_hls -f run_hls.tcl
#
# Proiectul HLS se creeaza in automat_hls/ (RTL in automat_hls/solution1/syn/verilog),
# unde il gaseste apoi create_project.tcl. Daca C simulation pica, scriptul se opreste.
# Ceasul este 10 ns = ceasul de 100 MHz al placii.

set src [file join [file dirname [file normalize [info script]]] automat_bauturi]

if {[catch {open_project -reset automat_hls} err]} {
    error "open_project -reset a esuat: $err\
\nAcest script se ruleaza cu Vitis HLS (vitis_hls -f run_hls.tcl), NU in Vivado.\
\nIn Vivado ruleaza create_project.tcl, dupa ce ai rulat HLS."
}
set_top automat_bauturi

add_files [file join $src automat_bauturi.h]
add_files [file join $src automat_bauturi.cpp]
add_files -tb [file join $src automat_bauturi_tb.cpp] -cflags "-Wno-unknown-pragmas"

open_solution -reset "solution1" -flow_target vivado
set_part {xc7a100t-csg324-1}
create_clock -period 10 -name default

csim_design
csynth_design

# Exportul IP nu e necesar pentru create_project.tcl (foloseste RTL-ul din syn/verilog).
if {[catch {export_design -rtl verilog -format ip_catalog} err]} {
    puts "ATENTIE: export IP esuat ($err). RTL-ul din automat_hls/solution1/syn/verilog este suficient."
}

exit
