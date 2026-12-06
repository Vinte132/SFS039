#!/bin/bash
# Runs every ultmenu2 scenario (stages 1-5) and prints PASS/FAIL per scenario. Exit 1 if any fails.
# Scenarios that read the saved file (settings_*, profile_*) run on the fake-FS copy test_fs.txt.
cd "$(dirname "$0")/../.." || exit 1
SF=sfsim-iterate/scripts/sfsim.py
scores/ultmenu2/make_test_fs.sh
run_one() {
    s="$1"; n=$(basename "$s" .json)
    case "$n" in denyfs_*) chip=chips/ultmenu2/test_fs_deny.txt ;; settings_*|profile_*) chip=chips/ultmenu2/test_fs.txt ;; *) chip=chips/ultmenu2/main.txt ;; esac
    out=$(mktemp -d)
    if python3 sfsim-iterate/scripts/sfsim.py run "$chip" -s "$s" --no-story --no-frames -o "$out" > "$out/log.txt" 2>&1; then
        echo "PASS $n"
    else
        echo "FAIL $n"; grep -E "^(ERROR|EXPECT|WARN)" "$out/log.txt" | grep -v "writer's sim" | head -5 | sed 's/^/     /'
    fi
    rm -rf "$out"
}
export -f run_one
ls scores/ultmenu2/*.json | grep -v -E "rects.json|world2.json|fuzz_" | sort | xargs -P "$(nproc)" -I{} bash -c 'run_one {}' > /tmp/um2_run_all.txt
# fuzz regression scenarios (minimized fails turned into scores) run on main.txt too
for f in scores/ultmenu2/fuzz_*.json; do [ -e "$f" ] && run_one "$f" >> /tmp/um2_run_all.txt; done
# static guard: the anti-zombie code never calls a damage function (rods and slugs do their work as physics props)
if grep -n "applyDamage\|:ignite(\|takeDamage" chips/ultmenu2/main.txt > /dev/null; then echo "FAIL static_no_damage_calls" >> /tmp/um2_run_all.txt; else echo "PASS static_no_damage_calls" >> /tmp/um2_run_all.txt; fi
sort /tmp/um2_run_all.txt
P=$(grep -c "^PASS" /tmp/um2_run_all.txt); F=$(grep -c "^FAIL" /tmp/um2_run_all.txt)
echo "== $P passed, $F failed"
[ "$F" -eq 0 ]
