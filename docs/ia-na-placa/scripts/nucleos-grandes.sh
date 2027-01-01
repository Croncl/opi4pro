#!/bin/bash
#
# nucleos-grandes.sh
# Lista os núcleos de maior frequência (no A733, os dois Cortex-A76).
# Imprime no formato do taskset, por exemplo: 6,7
#
set -euo pipefail

SYSFS="${CPU_SYSFS:-/sys/devices/system/cpu}"
max=0
declare -A freq
for f in "$SYSFS"/cpu[0-9]*/cpufreq/cpuinfo_max_freq; do
    [ -r "$f" ] || continue
    cpu="$(basename "$(dirname "$(dirname "$f")")")"
    n="${cpu#cpu}"
    v="$(cat "$f")"
    freq[$n]="$v"
    [ "$v" -gt "$max" ] && max="$v"
done

if [ "$max" -eq 0 ]; then
    echo "Não consegui ler cpufreq; use lscpu -e para ver os núcleos." >&2
    exit 1
fi

lista=""
for n in $(printf '%s\n' "${!freq[@]}" | sort -n); do
    if [ "${freq[$n]}" -eq "$max" ]; then
        lista="${lista:+$lista,}$n"
    fi
done
echo "$lista"
