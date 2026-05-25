#############################
# User variables
#############################
TB       ?= tb
SIMDIR   ?= .
LIBDIR   ?= .

VFILES   = $(SIMDIR)/apb_slave_if.sv \
           $(SIMDIR)/packet_sram.sv \
           $(SIMDIR)/tb.sv

#############################
# Environment variables
#############################
VCOMP    = vlog -work $(LIBDIR)/work -sv -cover bcst -timescale=1ns/1ps -l comp.log
RUN      = vsim -voptargs=+acc -work $(LIBDIR)/work $(TB) -l run.log 

#############################
# Targets
#############################

# 快速冒烟测试（你要的 make smoke）
smoke: comp run

# 全回归（make regress）
regress: clean smoke

# 覆盖率（简化版，Questa 平台）
cov: comp
	vsim -coverage -voptargs=+acc -work ./work $(TB) -c -do "run -all; coverage report -output cov.txt -all; quit -f"

# 编译
comp:
	$(VCOMP) $(VFILES)

# 运行
run:
	$(RUN) -c -do "run -all; quit -f"

# 图形界面
rung:
	$(RUN) -i

# 清理
clean:
	rm -rf *.log* work *.wlf cov.txt

	