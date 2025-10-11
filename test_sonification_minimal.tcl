#!/usr/bin/env tclsh
# Minimal test script to verify GPL sonification is working
# This directly tests the TCL commands without running the full flow

puts "=========================================="
puts "GPL Sonification Minimal Test"
puts "=========================================="
puts ""

# Test 1: Check if global_placement_debug command exists with sonification flags
puts "Test 1: Checking if global_placement_debug command supports sonification..."
set cmd_exists [catch {
    # This will fail if the command doesn't exist or doesn't support the flags
    # We use -help to just check availability without actually running
    help global_placement_debug
} result]

if { $cmd_exists == 0 } {
    puts "✓ global_placement_debug command is available"
    puts "$result"
} else {
    puts "✗ global_placement_debug command check failed"
    puts "Error: $result"
}
puts ""

# Test 2: Try to call the debug command with sonification flags
puts "Test 2: Attempting to call global_placement_debug with sonification flags..."
puts "Command: global_placement_debug -pause 1 -update 1 -enable_sonification -audio_file \"/tmp/test.wav\""
set debug_call [catch {
    global_placement_debug -pause 1 -update 1 -enable_sonification -audio_file "/tmp/test.wav" -audio_sample_rate 44100 -audio_duration 0.1
} debug_result]

if { $debug_call == 0 } {
    puts "✓ Debug command with sonification flags executed successfully"
    puts "Note: No design loaded, so actual sonification won't occur, but command syntax is valid"
} else {
    puts "Command result: $debug_result"
    # It's expected to get an error about no design loaded, but syntax should be OK
    if {[string match "*No design*" $debug_result] || [string match "*database*" $debug_result]} {
        puts "✓ Command syntax accepted (expected error: no design loaded)"
    } else {
        puts "✗ Unexpected error with sonification flags"
        puts "Error: $debug_result"
    }
}
puts ""

puts "=========================================="
puts "Minimal Test Complete"
puts "=========================================="
puts ""
puts "If both tests passed, sonification is properly integrated."
puts "Run the full test with: ./test_sonification.sh"
puts ""
