# Jalankan dengan source di Tcl Console Vivado.
set root [file dirname [file normalize [info script]]]
set build_dir [file join $root build_ticket]

if {[file exists [file join $build_dir mesin_tiket.xpr]]} {
    error "Proyek sudah ada. Buka build_ticket/mesin_tiket.xpr melalui File > Open Project."
}

create_project mesin_tiket $build_dir -part xc7z010clg400-1
set_property target_language VHDL [current_project]
add_files -fileset sources_1 [list \
    [file join $root rtl input_filter.vhd] \
    [file join $root rtl ticket_machine.vhd] \
    [file join $root rtl ticket_top.vhd]]
add_files -fileset constrs_1 [file join $root constraints zybo_z7_10.xdc]
add_files -fileset sim_1 [file join $root sim tb_ticket_top.vhd]
set_property top ticket_top [get_filesets sources_1]
set_property top tb_ticket_top [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "PROYEK SIAP. Pilih Run Simulation > Run Behavioral Simulation."
