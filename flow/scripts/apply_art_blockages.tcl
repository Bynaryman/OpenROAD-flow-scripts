source $::env(SCRIPTS_DIR)/load.tcl
erase_non_stage_variables place
load_design 2_floorplan.odb 2_floorplan.sdc

namespace eval ::art_blockages {
  variable default_grid 40
  variable default_threshold 128
  variable default_area_pct 20.0
  variable default_mode "soft"
  variable default_flip_y 1

  proc _bool { value default } {
    if { $value eq "" } {
      return $default
    }
    set lowered [string tolower $value]
    return [expr { $lowered in {"1" "true" "yes" "on"} }]
  }

  proc _split_layers { raw } {
    set layers {}
    foreach token [split $raw ", "] {
      set token [string trim $token]
      if { $token eq "" } {
        continue
      }
      if { [lsearch -exact $layers $token] < 0 } {
        lappend layers $token
      }
    }
    return $layers
  }

  proc parse_data { path } {
    set meta [dict create cols 0 rows 0 area_pct 0.0 mode "soft" route_layers {} placed_cells 0]
    set spans {}
    set fh [open $path r]
    while { [gets $fh line] >= 0 } {
      set line [string trim $line]
      if { $line eq "" || [string match "#*" $line] } {
        continue
      }
      set parts [split $line]
      set key [lindex $parts 0]
      switch -- $key {
        cols {
          dict set meta cols [expr {int([lindex $parts 1])}]
        }
        rows {
          dict set meta rows [expr {int([lindex $parts 1])}]
        }
        area_pct {
          dict set meta area_pct [expr {double([lindex $parts 1])}]
        }
        mode {
          dict set meta mode [string tolower [lindex $parts 1]]
        }
        route_layers {
          set raw [string trim [join [lrange $parts 1 end] " "]]
          if { $raw eq "-" } {
            dict set meta route_layers {}
          } else {
            dict set meta route_layers [_split_layers $raw]
          }
        }
        placed_cells {
          dict set meta placed_cells [expr {int([lindex $parts 1])}]
        }
        span {
          if { [llength $parts] < 4 } {
            continue
          }
          lappend spans [list \
            [expr {int([lindex $parts 1])}] \
            [expr {int([lindex $parts 2])}] \
            [expr {int([lindex $parts 3])}] \
          ]
        }
      }
    }
    close $fh
    dict set meta spans $spans
    return $meta
  }

  proc _find_layer { tech name } {
    set layer [$tech findLayer $name]
    if { $layer ne "" } {
      return $layer
    }
    foreach lyr [$tech getLayers] {
      if { [string equal [$lyr getName] $name] } {
        return $lyr
      }
    }
    return ""
  }

  proc apply { data_path } {
    set block [ord::get_db_block]
    set tech [ord::get_db_tech]
    set data [parse_data $data_path]

    set cols [dict get $data cols]
    set rows [dict get $data rows]
    if { $cols <= 0 || $rows <= 0 } {
      error "ART_BLOCKAGE: invalid grid dimensions (${cols}x${rows})."
    }
    set spans [dict get $data spans]
    set area_pct [dict get $data area_pct]
    set mode [dict get $data mode]
    set route_layers [dict get $data route_layers]

    set scale [expr { max(0.0, min(1.0, double($area_pct) / 100.0)) }]
    set core [$block getCoreArea]
    if { $core eq "" } {
      set core [$block getDieArea]
    }
    set core_xl [$core xMin]
    set core_yl [$core yMin]
    set core_xh [$core xMax]
    set core_yh [$core yMax]
    set core_w [expr { $core_xh - $core_xl }]
    set core_h [expr { $core_yh - $core_yl }]
    set pad_x [expr { int($core_w * (1.0 - $scale) / 2.0) }]
    set pad_y [expr { int($core_h * (1.0 - $scale) / 2.0) }]
    set offset_x [expr { $core_xl + $pad_x }]
    set offset_y [expr { $core_yl + $pad_y }]
    set cell_w [expr { max(1, int(($core_w * $scale) / $cols)) }]
    set cell_h [expr { max(1, int(($core_h * $scale) / $rows)) }]

    set mode_lc [string tolower $mode]
    if { [lsearch -exact {soft hard route} $mode_lc] < 0 } {
      error "ART_BLOCKAGE: unsupported mode '$mode_lc'."
    }
    set want_place [expr { $mode_lc eq "soft" || $mode_lc eq "hard" }]
    set want_route [expr { $mode_lc eq "route" || [llength $route_layers] > 0 }]
    if { $want_route && [llength $route_layers] == 0 } {
      error "ART_BLOCKAGE: routing mode requires ART_BLOCKAGE_ROUTE_LAYERS."
    }

    set placed 0
    foreach span $spans {
      lassign $span row start end
      if { $end <= $start } {
        continue
      }
      set llx [expr { $offset_x + $start * $cell_w }]
      set lly [expr { $offset_y + $row * $cell_h }]
      set urx [expr { $offset_x + $end * $cell_w }]
      set ury [expr { $offset_y + ($row + 1) * $cell_h }]

      if { $want_place } {
        set blk [odb::dbBlockage_create $block $llx $lly $urx $ury]
        if { $mode_lc eq "soft" } {
          $blk setSoft
        } else {
          catch {$blk setSoft false}
          catch {$blk setMaxDensity 0.0}
        }
        incr placed
      }

      if { $want_route } {
        foreach layer_name $route_layers {
          set layer [_find_layer $tech $layer_name]
          if { $layer eq "" } {
            error "ART_BLOCKAGE: route layer '${layer_name}' not found in tech."
          }
          odb::dbObstruction_create $block $layer $llx $lly $urx $ury
        }
      }
    }

    puts "ART_BLOCKAGE: applied [llength $spans] spans, placed $placed blockages (mode=$mode_lc)."
    set stats [::art_blockages::report_capacity $block $core $tech]
    dict with stats {
      puts "ART_BLOCKAGE: blocked=[format %.1f $blocked_pct]% free=[format %.1f $free_pct]% cells/core=[format %.1f $cell_core_pct]% free_vs_cells=[format %.1f $free_vs_cells_pct]%"
      if { $available_area <= $stdcell_area } {
        error "ART_BLOCKAGE: blockages leave $free_pct% of the core free but cells require $cell_core_pct% (free_vs_cells=$free_vs_cells_pct%). Reduce ART_BLOCKAGE_AREA_PCT, adjust threshold, or enable ART_BLOCKAGE_INVERT."
      }
    }
  }

  proc report_capacity { block core tech } {
    set core_w [expr {double([$core xMax] - [$core xMin])}]
    set core_h [expr {double([$core yMax] - [$core yMin])}]
    set core_area [expr {$core_w * $core_h}]

    set stdcell_area 0.0
    foreach inst [$block getInsts] {
      set master [$inst getMaster]
      if { [$master getType] == "BLOCK" } {
        continue
      }
      set bbox [$inst getBBox]
      set w [expr {double([$bbox xMax] - [$bbox xMin])}]
      set h [expr {double([$bbox yMax] - [$bbox yMin])}]
      set stdcell_area [expr {$stdcell_area + ($w * $h)}]
    }

    set shapes {}
    foreach blk [$block getBlockages] {
      set rect [$blk getBBox]
      lappend shapes [odb::newSetFromRect [$rect xMin] [$rect yMin] [$rect xMax] [$rect yMax]]
    }
    set blocked_area 0.0
    if { [llength $shapes] > 0 } {
      set merged [odb::orSets $shapes]
      foreach rect [odb::getRectangles $merged] {
        set blocked_area [expr {$blocked_area + (double([$rect xMax] - [$rect xMin]) * double([$rect yMax] - [$rect yMin]))}]
      }
    }
    set available_area [expr {$core_area - $blocked_area}]

    set blocked_pct [expr {$core_area == 0 ? 0.0 : ($blocked_area / $core_area) * 100.0}]
    set free_pct [expr {$core_area == 0 ? 0.0 : ($available_area / $core_area) * 100.0}]
    set cell_core_pct [expr {$core_area == 0 ? 0.0 : ($stdcell_area / $core_area) * 100.0}]
    set free_vs_cells_pct [expr {$stdcell_area == 0 ? 0.0 : ($available_area / $stdcell_area) * 100.0}]

    return [dict create \
      blocked_area $blocked_area \
      available_area $available_area \
      core_area $core_area \
      stdcell_area $stdcell_area \
      blocked_pct $blocked_pct \
      free_pct $free_pct \
      cell_core_pct $cell_core_pct \
      free_vs_cells_pct $free_vs_cells_pct \
    ]
  }
}

set art_image ""
if { [env_var_exists_and_non_empty ART_BLOCKAGE_IMAGE] } {
  set art_image $::env(ART_BLOCKAGE_IMAGE)
}

if { $art_image eq "" } {
  puts "ART_BLOCKAGE: ART_BLOCKAGE_IMAGE not set, passing through floorplan database."
} else {
  set data_file [file join $::env(OBJECTS_DIR) art_blockages.txt]
  set preview_path [file join $::env(RESULTS_DIR) art_blockages_preview.png]
  if { [env_var_exists_and_non_empty ART_BLOCKAGE_PREVIEW] } {
    set preview_path $::env(ART_BLOCKAGE_PREVIEW)
  }

  set python_cmd [list $::env(PYTHON_EXE) [file join $::env(UTILS_DIR) art_blockages.py]]
  lappend python_cmd --image $art_image

  set grid $::art_blockages::default_grid
  if { [env_var_exists_and_non_empty ART_BLOCKAGE_GRID] } {
    set grid $::env(ART_BLOCKAGE_GRID)
  }
  lappend python_cmd --grid $grid

  set threshold $::art_blockages::default_threshold
  if { [env_var_exists_and_non_empty ART_BLOCKAGE_THRESHOLD] } {
    set threshold $::env(ART_BLOCKAGE_THRESHOLD)
  }
  lappend python_cmd --threshold $threshold

  if { [env_var_exists_and_non_empty ART_BLOCKAGE_INVERT] && [::art_blockages::_bool $::env(ART_BLOCKAGE_INVERT) 0] } {
    lappend python_cmd --invert
  }

  set area_pct $::art_blockages::default_area_pct
  if { [env_var_exists_and_non_empty ART_BLOCKAGE_AREA_PCT] } {
    set area_pct $::env(ART_BLOCKAGE_AREA_PCT)
  }
  lappend python_cmd --area-pct $area_pct

  set mode $::art_blockages::default_mode
  if { [env_var_exists_and_non_empty ART_BLOCKAGE_MODE] } {
    set mode [string tolower $::env(ART_BLOCKAGE_MODE)]
  }
  lappend python_cmd --mode $mode

  if { [env_var_exists_and_non_empty ART_BLOCKAGE_ROUTE_LAYERS] } {
    set route_layers [regsub -all {\s+} $::env(ART_BLOCKAGE_ROUTE_LAYERS) ","]
    lappend python_cmd --route-layers $route_layers
  }

  set flip_y $::art_blockages::default_flip_y
  if { [env_var_exists_and_non_empty ART_BLOCKAGE_FLIP_Y] } {
    set flip_y [::art_blockages::_bool $::env(ART_BLOCKAGE_FLIP_Y) 1]
  }
  if { $flip_y } {
    lappend python_cmd --flip-y
  } else {
    lappend python_cmd --no-flip-y
  }

  lappend python_cmd --data-file $data_file
  lappend python_cmd --preview $preview_path

  puts "ART_BLOCKAGE: generating spans from $art_image"
  if { [catch {exec {*}$python_cmd} python_err] } {
    error "ART_BLOCKAGE: python generator failed:\n$python_err"
  }

  ::art_blockages::apply $data_file
}

write_db $::env(RESULTS_DIR)/3_0_place_art.odb
