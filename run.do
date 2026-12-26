# Compiles and runs the whole testbench.
# In the Questa transcript type:  do run.do
# (Do not use Compile All: the class files are compiled through axi_pkg.sv)
# At the end it prints the coverage report and saves it as coverage_report.txt
onerror {resume}
quit -sim
onerror {abort}

if {![file exists work]} { vlib work }
vlog -sv -timescale 1ns/1ps axi_if.sv axi_slave.sv axi_pkg.sv tb_top.sv
transcript file sim.log
vsim -coverage -onfinish stop -voptargs=+acc tb_top
if {![batch_mode]} { add wave /tb_top/vif/* }
onbreak {resume}
run -all
coverage save axi.ucdb
transcript file ""
do report.do
