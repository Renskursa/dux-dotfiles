#!/bin/sh
# Every 2 seconds: temperature, load in %, memory used and there in MiB, watts
command -v nvidia-smi > /dev/null && exec nvidia-smi --query-gpu=temperature.gpu,utilization.gpu,memory.used,memory.total,power.draw --format=csv,noheader,nounits -l 2
# AMD tells it in files. Of two, the one with more memory plays the games.
most=0
for d in "${1:-/sys/class/drm}"/card*/device; do
    size=$(cat "$d/mem_info_vram_total" 2>/dev/null || echo 0)
    [ "$size" -gt "$most" ] && most=$size card=$d
done
[ -n "$card" ] || exit
value() { cat $1 2>/dev/null | head -1 | grep . || echo 0; }
while :; do
    watts=$(value "$card/hwmon/hwmon*/power1_average"); [ "$watts" = 0 ] && watts=$(value "$card/hwmon/hwmon*/power1_input")
    echo "$(($(value "$card/hwmon/hwmon*/temp1_input") / 1000)), $(value "$card/gpu_busy_percent"), $(($(value "$card/mem_info_vram_used") >> 20)), $((most >> 20)), $((watts / 1000000))"
    sleep 2
done
