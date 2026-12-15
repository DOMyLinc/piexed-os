#!/bin/sh
#
# PROVIDE: piexed_fw
# REQUIRE: NETWORKING
# KEYWORD: shutdown
#
# piexed-fw - Piexed OS enterprise firewall (FreeBSD rc.d)
#
# Add to /etc/rc.conf:
#   piexed_fw_enable="YES"
#   piexed_fw_config="/etc/piexed/fw.conf"
#

. /etc/rc.subr

name="piexed_fw"
rcvar="piexed_fw_enable"

command="/usr/local/sbin/piexed-fw"
pidfile="/var/run/piexed-fw.pid"
required_files="${piexed_fw_config:-/etc/piexed/fw.conf}"

piexed_fw_config="${piexed_fw_config:-/etc/piexed/fw.conf}"

command_args="-c ${piexed_fw_config}"

load_rc_config $name
run_rc_command "$1"