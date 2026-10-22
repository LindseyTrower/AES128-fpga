# =============================================================================
#  BEETLE FPGA template : project generator
#
#  Creates the Vivado project from the sources in this template.
#
#    GUI      :  vivado -source scripts/create_project.tcl
#    Batch    :  vivado -mode batch -source scripts/create_project.tcl
#
#  The project is written to vivado/ and is entirely disposable: delete that
#  folder and re-run this script to get a clean project back. The only real
#  sources are rtl/, sim/, constraints/, ip/ and host/.
#
#  rtl/ and sim/ are split per module (common, lighthouse, crypto). New files
#  are picked up automatically, so adding a module means dropping files into
#  the right folder and re-running this script.
# =============================================================================

set project_name "BeetleFPGA"
set part_name    "xc7s50csga324-1"
set board_name   "digilentinc.com:arty-s7-50:part0:1.1"

# Resolve the template root from the script's own location, so it does not
# matter which directory Vivado was launched from.
set script_dir [file normalize [file dirname [info script]]]
set root_dir   [file normalize [file join $script_dir ..]]
set build_dir  [file join $root_dir vivado]

# Collect files matching a pattern from a directory and everything under it.
proc find_files {dir pattern} {
    set found {}
    foreach f [glob -nocomplain -directory $dir -types f -- $pattern] {
        lappend found $f
    }
    foreach sub [glob -nocomplain -directory $dir -types d -- *] {
        set found [concat $found [find_files $sub $pattern]]
    }
    return $found
}

# -----------------------------------------------------------------------------
# Fresh project
# -----------------------------------------------------------------------------
# Close whatever is open first, so the script can be sourced straight from the
# Vivado GUI Tcl Console without create_project failing.
catch { close_project }

if {[file exists $build_dir]} {
    # This is a recursive delete, so refuse anything that is not exactly the
    # vivado/ folder directly inside the template root.
    if {[file tail $build_dir] ne "vivado" || [file dirname $build_dir] ne $root_dir} {
        error "refusing to delete '$build_dir': expected '[file join $root_dir vivado]'"
    }
    puts "INFO: removing the previous project at $build_dir"
    file delete -force -- $build_dir
}
file mkdir $build_dir

create_project $project_name $build_dir -part $part_name -force

# The board file is optional. The clocking IP is configured as a custom clock
# (USE_BOARD_FLOW is false), so the project builds without the Digilent board
# files installed. Set the board part only when it is actually available.
if {[llength [get_board_parts -quiet $board_name]] > 0} {
    set_property board_part $board_name [current_project]
    puts "INFO: board part set to $board_name"
} else {
    puts "INFO: board files for $board_name not installed, using part $part_name only"
}

# -----------------------------------------------------------------------------
# Design sources
# -----------------------------------------------------------------------------
set rtl_dir     [file join $root_dir rtl]
set rtl_sources [find_files $rtl_dir *.sv]
set rtl_headers [find_files $rtl_dir *.vh]

if {[llength $rtl_sources] > 0} {
    add_files -norecurse -fileset sources_1 $rtl_sources
    puts "INFO: added [llength $rtl_sources] design source(s)"
} else {
    puts "WARNING: no .sv files found under $rtl_dir"
}

# Headers such as Polynomials.vh declare a localparam array meant to be
# included inside a module, so they are headers and must not be global
# includes. Every directory holding one goes on the include path.
set include_dirs [list $rtl_dir]
foreach header $rtl_headers {
    add_files -norecurse -fileset sources_1 $header
    set header_file [get_files -quiet $header]
    if {[llength $header_file] > 0} {
        set_property file_type {Verilog Header} $header_file
        catch { set_property is_global_include false $header_file }
    }
    set header_dir [file dirname $header]
    if {[lsearch -exact $include_dirs $header_dir] < 0} {
        lappend include_dirs $header_dir
    }
}

set_property top ArtyS7Top [get_filesets sources_1]

# Pinned rather than left to the installation default, so every machine
# generates IP wrappers the same way.
set_property target_language Verilog [current_project]

# -----------------------------------------------------------------------------
# Constraints
# -----------------------------------------------------------------------------
foreach xdc [find_files [file join $root_dir constraints] *.xdc] {
    add_files -norecurse -fileset constrs_1 $xdc
}

# -----------------------------------------------------------------------------
# Simulation
# -----------------------------------------------------------------------------
set sim_sources [find_files [file join $root_dir sim] *.sv]
if {[llength $sim_sources] > 0} {
    add_files -norecurse -fileset sim_1 $sim_sources
    puts "INFO: added [llength $sim_sources] simulation source(s)"
}

# ExampleTB is only the starting point. Change the simulation top in the GUI,
# or here, to run a different testbench.
if {[llength [get_files -quiet -of_objects [get_filesets sim_1] ExampleTB.sv]] > 0} {
    set_property top ExampleTB [get_filesets sim_1]
}
set_property top_lib xil_defaultlib [get_filesets sim_1]

# Vivado defaults to 1000ns, which is far too short here: at 166 ns per symbol
# a pulse would barely start before the run stops. This matches the runtime the
# reference project used.
set_property -name {xsim.simulate.runtime} -value {100000ns} -objects [get_filesets sim_1]

# Headers are included from both design and testbench files, so the same
# include path is given to both filesets.
set_property include_dirs $include_dirs [get_filesets sources_1]
set_property include_dirs $include_dirs [get_filesets sim_1]

# -----------------------------------------------------------------------------
# IP
# -----------------------------------------------------------------------------
# read_ip keeps ip/<name>/<name>.xci as the master copy. Vivado writes the
# generated output products under vivado/ and they stay disposable.
foreach xci [find_files [file join $root_dir ip] *.xci] {
    read_ip $xci
    puts "INFO: read IP [file tail $xci]"
}

set all_ips [get_ips -quiet]
if {[llength $all_ips] > 0} {
    # Only relevant when the template is opened with a newer Vivado than the
    # one that packaged the IP.
    catch { upgrade_ip $all_ips }
    generate_target all $all_ips
}

# -----------------------------------------------------------------------------
# Implementation outputs
# -----------------------------------------------------------------------------
# Write a .bin next to the .bit. The .bit is what you program over JTAG, the
# .bin is what goes into the QSPI flash for standalone boot.
if {[llength [get_runs -quiet impl_1]] > 0} {
    set_property STEPS.WRITE_BITSTREAM.ARGS.BIN_FILE true [get_runs impl_1]
}

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts ""
puts "============================================================"
puts " Project         [file join $build_dir ${project_name}.xpr]"
puts " Part            $part_name"
puts " Synthesis top   ArtyS7Top"
puts " Simulation top  [get_property top [get_filesets sim_1]]"
puts " Include dirs    $include_dirs"
puts "============================================================"
puts ""
