# Copyright (c) 2026 p4rol
#
# Permission to use, copy, modify, and distribute this software for any
# purpose with or without fee is hereby granted, provided that the above
# copyright notice and this permission notice appear in all copies.
#
# THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
# WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
# MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
# ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
# WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
# ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
# OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
#
# fish completions for vmtool(8). make install puts this file in
# /usr/local/share/fish/vendor_completions.d, where fish finds the
# completions of the programs it does not come with.
#
# tests/test_fish.sh checks that each option of the script is here, and tries
# the completions with fish if it is installed.

# The ISO images and the folders that match the word at the cursor
function __vmtool_isos
    __fish_complete_suffix .iso | string match -r '.*(?:/|\.iso)(?:\t.*)?$'
end

# The SSH public keys and the folders that match the word at the cursor
function __vmtool_keys
    __fish_complete_suffix .pub | string match -r '.*(?:/|\.pub)(?:\t.*)?$'
end

# The names of the VMs, from vmtool list
function __vmtool_vms
    vmtool list 2>/dev/null | string match -rv '^(NAME|No VMs)' | string replace -r '\s.*' ''
end

# The commands come first, then their options
set -l cmds create list start stop console change remove adopt
set -l create '__fish_seen_subcommand_from create'
set -l values '__fish_seen_subcommand_from create change'
set -l acting '__fish_seen_subcommand_from create change remove adopt'
set -l tools '__fish_seen_subcommand_from create change remove'
set -l named '__fish_seen_subcommand_from start stop console change remove adopt'

complete -c vmtool -f
complete -c vmtool -n "not __fish_seen_subcommand_from $cmds" -a create -d 'Build a VM'
complete -c vmtool -n "not __fish_seen_subcommand_from $cmds" -a list -d 'List the VMs'
complete -c vmtool -n "not __fish_seen_subcommand_from $cmds" -a start -d 'Start a VM'
complete -c vmtool -n "not __fish_seen_subcommand_from $cmds" -a stop -d 'Stop a VM'
complete -c vmtool -n "not __fish_seen_subcommand_from $cmds" -a console -d 'Open the console of a VM'
complete -c vmtool -n "not __fish_seen_subcommand_from $cmds" -a change -d 'Change a VM'
complete -c vmtool -n "not __fish_seen_subcommand_from $cmds" -a remove -d 'Remove a VM'
complete -c vmtool -n "not __fish_seen_subcommand_from $cmds" -a adopt -d 'Give a VM of vm.conf a file of its own'
complete -c vmtool -n $named -a '(__vmtool_vms)'
complete -c vmtool -s h -d 'Show the commands and options'
complete -c vmtool -s V -d 'Show the version'
complete -c vmtool -n $create -s a -x -a auto -d 'The fixed address of a VM on the LAN, or auto'
complete -c vmtool -n $values -s b -d 'Start the VM when this machine boots'
complete -c vmtool -n '__fish_seen_subcommand_from change' -s B -d 'Do not start the VM when this machine boots'
complete -c vmtool -n $create -s d -x -a '(__fish_complete_directories)' -d 'The folder for the disk'
complete -c vmtool -n $create -s f -x -d 'The name of the disk'
complete -c vmtool -n $create -s I -d 'Install the VM with netboot'
complete -c vmtool -n '__fish_seen_subcommand_from change' -s I -x -a none -d 'After an install with netboot: start from the disk'
complete -c vmtool -n $values -s i -x -a '(__vmtool_isos)' -d 'The ISO image, or its folder'
complete -c vmtool -n $create -s k -x -a '(__vmtool_keys)' -d 'With -I: the SSH key of the user'
complete -c vmtool -n $values -s m -x -a '0.5 1 2 4 8' -d 'The RAM in GB'
complete -c vmtool -n $values -s N -x -a 'private lan none' -d 'The network: private, lan, or none'
complete -c vmtool -n $create -s n -x -d 'The name of the VM'
complete -c vmtool -n $create -s P -x -a none -d 'With -I: a password hash, or none'
complete -c vmtool -n $values -s p -x -a '(seq (sysctl -n hw.ncpuonline))' -d 'The number of cores'
complete -c vmtool -n $create -s s -x -a '10 20 40 80' -d 'The size of the disk in GB'
complete -c vmtool -n $create -s u -x -d 'With -I: the user on the VM'
complete -c vmtool -n $acting -s r -d 'Run the commands, without asking first'
complete -c vmtool -n $acting -s y -d 'Ask nothing'
complete -c vmtool -n $tools -s T -d 'Only print the commands of netboot, dhcptool and unboundtool'
complete -c vmtool -n '__fish_seen_subcommand_from remove' -s k -d 'Keep the disk'
complete -c vmtool -n '__fish_seen_subcommand_from start' -s c -d 'Open the console after the start'
complete -c vmtool -n '__fish_seen_subcommand_from start' -s I -d 'Install the VM with netboot, which erases its disk'
complete -c vmtool -n '__fish_seen_subcommand_from stop' -s f -d 'Stop the VM at once'
