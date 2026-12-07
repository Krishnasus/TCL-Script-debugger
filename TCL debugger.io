package require Tk

wm title . "Tcl Script Debugger"
wm geometry 1000x650

set ip ""
set lines {}
set current 0
set started 0
set finished 0
set buffer ""
set bufferStart 1

# ---------------- GUI ----------------

label .title -text "TCL SCRIPT DEBUGGER AND EXECUTION TRACER" \
    -font {Arial 16 bold} -bg navy -fg white
pack .title -fill x

frame .buttons
pack .buttons -fill x

button .buttons.run -text RUN -bg green -fg white -command runScript
button .buttons.step -text STEP -bg blue -fg white -command stepScript
button .buttons.reset -text RESET -command resetScript

pack .buttons.run .buttons.step .buttons.reset -side left -padx 10 -pady 5

panedwindow .main -orient horizontal
pack .main -fill both -expand 1

frame .left
frame .right
.main add .left
.main add .right

label .left.lbl -text "TCL CODE EDITOR"
pack .left.lbl

text .left.code -width 60 -font {Consolas 11}
pack .left.code -fill both -expand 1

label .right.lbl -text "VARIABLE WATCHER"
pack .right.lbl

text .right.vars -height 8
pack .right.vars -fill both -expand 1

label .right.traceLabel -text "EXECUTION TRACE"
pack .right.traceLabel

text .right.trace -height 8
pack .right.trace -fill both -expand 1

label .outLabel -text "OUTPUT CONSOLE"
pack .outLabel

text .output -height 8 -bg black -fg lime
pack .output -fill both

label .status -text "READY" -bg lightblue
pack .status -fill x

.left.code tag configure current -background yellow

# ---------------- OUTPUT ----------------

proc output {msg} {
    .output insert end "$msg\n"
    .output see end
}

proc trace {msg} {
    .right.trace insert end "$msg\n"
    .right.trace see end
}

proc capturePuts {args} {
    if {[llength $args] == 1} {
        output [lindex $args 0]
    } elseif {[llength $args] == 2 &&
              [lindex $args 0] eq "-nonewline"} {
        .output insert end [lindex $args 1]
        .output see end
    } elseif {[llength $args] == 2 &&
              [lindex $args 0] in {stdout stderr}} {
        output [lindex $args 1]
    } else {
        error "Invalid puts arguments"
    }
}

# ---------------- INTERPRETER ----------------

proc createInterp {} {
    global ip

    if {$ip ne ""} {
        catch {interp delete $ip}
    }

    set ip [interp create]
    interp alias $ip puts {} capturePuts
}

# ---------------- VARIABLE WATCHER ----------------

proc watchVariables {} {
    global ip

    .right.vars delete 1.0 end

    foreach v [interp eval $ip {info globals}] {
        if {![string match "tcl_*" $v]} {
            if {![catch {
                set value [interp eval $ip [list set $v]]
            }]} {
                .right.vars insert end "$v = $value\n"
            }
        }
    }
}

# ---------------- INITIALIZE ----------------

proc initialize {} {
    global ip lines current started finished buffer bufferStart

    set code [.left.code get 1.0 end-1c]

    if {[string trim $code] eq ""} {
        output "Please enter Tcl code."
        return 0
    }

    set lines [split $code "\n"]
    set current 0
    set started 1
    set finished 0
    set buffer ""
    set bufferStart 1

    .output delete 1.0 end
    .right.trace delete 1.0 end
    .left.code tag remove current 1.0 end

    createInterp
    trace "Execution Started"

    return 1
}

# ---------------- RUN ----------------

proc runScript {} {
    global ip

    if {![initialize]} {
        return
    }

    set code [.left.code get 1.0 end-1c]

    set result [catch {
        interp eval $ip $code
    } msg]

    watchVariables

    if {$result == 0} {
        output "Execution Successful"
        trace "Execution Completed"
        .status configure -text "RUN COMPLETED"
    } else {
        output "ERROR: $msg"
        trace "Execution Failed"
        .status configure -text "RUNTIME ERROR"
    }
}

# ---------------- STEP ----------------

proc stepScript {} {
    global ip lines current started finished buffer bufferStart

    if {$finished} {
        output "Program already completed. Press RESET."
        return
    }

    if {!$started} {
        if {![initialize]} {
            return
        }
    }

    # Read until one complete Tcl command is available
    while {$current < [llength $lines]} {

        if {$buffer eq ""} {
            set bufferStart [expr {$current + 1}]
        }

        append buffer [lindex $lines $current] "\n"
        incr current

        if {![info complete $buffer]} {
            continue
        }

        set command $buffer
        set buffer ""

        set lastLine $current

        .left.code tag remove current 1.0 end
        .left.code tag add current \
            "$bufferStart.0" "$lastLine.0"
        .left.code see "$bufferStart.0"

        trace "Line $bufferStart to $lastLine"

        set result [catch {
            interp eval $ip $command
        } msg]

        watchVariables

        if {$result != 0} {
            output "ERROR: $msg"
            trace "Execution Failed"
            set finished 1
            .status configure -text "STEP ERROR"
            return
        }

        .status configure -text "Executed through line $lastLine"
        return
    }

    if {$buffer ne ""} {
        output "ERROR: Incomplete Tcl command"
        set finished 1
    } else {
        output "Program Completed Successfully"
        trace "Execution Completed"
        set finished 1
    }

    .status configure -text "STEP COMPLETED"
}

# ---------------- RESET ----------------

proc resetScript {} {
    global ip current started finished lines buffer bufferStart

    if {$ip ne ""} {
        catch {interp delete $ip}
    }

    set ip ""
    set current 0
    set started 0
    set finished 0
    set lines {}
    set buffer ""
    set bufferStart 1

    .output delete 1.0 end
    .right.vars delete 1.0 end
    .right.trace delete 1.0 end

    .left.code tag remove current 1.0 end

    .status configure -text "RESET | READY"
}

# ---------------- SAMPLE PROGRAM ----------------

.left.code insert 1.0 {
set a 10
set b 20
set sum [expr {$a + $b}]

puts "Sum = $sum"

if {$sum > 20} {
    puts "Sum is greater than 20"
}

set result [expr {$sum * 2}]
puts "Final Result = $result"
}