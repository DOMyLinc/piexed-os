#!/bin/sh
# PROVIDE: piexed_update
# REQUIRE: NETWORKING
# KEYWORD: shutdown

. /etc/rc.subr

name="piexed_update"
rcvar="piexed_update_enable"

command="/usr/local/bin/piexed-update"
command_args="--update"

load_rc_config $name
: ${piexed_update_enable:="NO"}

run_rc_command "$1"
