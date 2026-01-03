export DESIGN_NICKNAME = verilog_bastien
export DESIGN_NAME = RSCM
export PLATFORM    = sky130hd

export VERILOG_FILES = $(sort $(wildcard $(DESIGN_HOME)/src/$(DESIGN_NICKNAME)/*.v))
export SDC_FILE      = $(DESIGN_HOME)/$(PLATFORM)/$(DESIGN_NICKNAME)/constraint.sdc

#export PLACE_PINS_ARGS   = -min_distance 4 -min_distance_in_tracks

export CORE_UTILIZATION  = 40
export CORE_ASPECT_RATIO = 1
#export CORE_MARGIN       = 2

#export PLACE_DENSITY = 0.6
export TNS_END_PERCENT = 100
