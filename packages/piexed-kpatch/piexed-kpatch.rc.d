#!/bin/sh
# PROVIDE: piexed_kpatch
# REQUIRE: piexed_update
# KEYWORD: shutdown

. /etc/rc.subr

name="piexed_kpatch"
rcvar="piexed_kpatch_enable"

command="/usr/local/bin/piexed-kpatch"
command_args="--patch"

load_rc_config $name
: ${piexed_kpatch_enable:="NO"}

run_rc_command "$1"
