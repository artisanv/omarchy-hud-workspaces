#!/usr/bin/env bash
# Tests for HUD Workspaces: syntax/lint, ws-step order logic (mirrors
# computeWorkspaceIds() in Workspaces.qml), ws-room room validation,
# ws-setup install/remove/drop on a copy of a Hyprland config, ws-room
# capture against a stubbed hyprctl, ws-settings import validation. Nothing here touches the real config or Hyprland.
#
#   tests/run.sh            run everything; exit 1 on any failure

here=$(cd "$(dirname "$0")" && pwd)
src=$here/..
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_STATE_HOME=$tmp/state
pass=0 fail=0

ok() { pass=$((pass + 1)); printf '  ok  %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL %s\n' "$1"; [[ -n ${2:-} ]] && printf '       %s\n' "$2"; }
eq() { [[ $2 == "$3" ]] && ok "$1" || bad "$1" "expected [$3], got [$2]"; }

echo "syntax"
for s in ws-step ws-room ws-setup ws-settings; do
  bash -n "$src/$s" && ok "bash -n $s" || bad "bash -n $s"
done
if command -v shellcheck >/dev/null; then
  for s in ws-step ws-room ws-setup ws-settings; do
    shellcheck -S error "$src/$s" >/dev/null && ok "shellcheck $s" || bad "shellcheck $s"
  done
else
  echo "  (shellcheck not installed, skipped)"
fi
if [[ -x /usr/lib/qt6/bin/qmllint ]]; then
  for q in Workspaces.qml DropIndicator.qml; do
    /usr/lib/qt6/bin/qmllint "$src/$q" 2>&1 | grep -q '\[syntax\]' && bad "qmllint $q" || ok "qmllint $q (syntax)"
  done
fi
grep -q IpcHandler "$src/Workspaces.qml" && bad "no test IpcHandler left in Workspaces.qml" || ok "no test IpcHandler left in Workspaces.qml"
v_manifest=$(jq -r .version "$src/manifest.json")
grep -q "Version $v_manifest" "$src/README.md" && ok "README version matches manifest ($v_manifest)" ||
  bad "README version matches manifest" "manifest $v_manifest"
eq "manifest id" "$(jq -r .id "$src/manifest.json")" swordfish.workspaces

echo "ws-step order"
order() { HUD_TEST_ENTRY=$1 HUD_TEST_LIVE=$2 "$src/ws-step" order; }
eq "default"                         "$(order '{}' '[1]')" "1 2 3 4 5"
eq "saved order first"               "$(order '{"order":"[3,1,2]"}' '[1]')" "3 1 2 4 5"
eq "order as a real array"           "$(order '{"order":[5,4]}' '[]')" "5 4 1 2 3"
eq "ids above 5 only while live"     "$(order '{"order":"[8,9,1]"}' '[1,8]')" "8 1 2 3 4 5"
eq "other live ws appended in order" "$(order '{}' '[7,6,1]')" "1 2 3 4 5 6 7"
eq "deleted hidden unless live"      "$(order '{"hidden":"[2,3]"}' '[3]')" "1 3 4 5"
eq "closed (kept) above 5 stays"     "$(order '{"order":"[1,2,3,4,5,8]","kept":"[8]"}' '[1]')" "1 2 3 4 5 8"
eq "closed (kept) 1-5 stays in place" "$(order '{"order":"[3,1,2,4,5]","kept":"[3]"}' '[1]')" "3 1 2 4 5"
eq "junk in order ignored"           "$(order '{"order":"[\"x\",0,11,2.5,2,2]"}' '[]')" "2 1 3 4 5"
eq "broken JSON order"               "$(order '{"order":"[1,"}' '[]')" "1 2 3 4 5"

echo "ws-room check"
check() { "$src/ws-room" check "$1"; }
eq "argv kept, quoted"        "$(check '[{"argv":["gnome-terminal","--working-directory=/tmp/a b"]}]')" 'gnome-terminal --working-directory=/tmp/a\ b'
eq "legacy cmd split"         "$(check '[{"cmd":"gnome-terminal --working-directory=/tmp/a\\ b"}]')" 'gnome-terminal --working-directory=/tmp/a\ b'
eq "shell syntax not run"     "$(check '[{"cmd":"$(touch '"$tmp"'/pwned)"}]')" skip
[[ -e $tmp/pwned ]] && bad "command substitution did not run" || ok "command substitution did not run"
eq "metacharacters stay data" "$(check '[{"argv":["sh","-c;","x"]}]')" 'sh -c\; x'
eq "missing program"          "$(check '[{"argv":["/nonexistent/prog"]}]')" skip
eq "flatpak id allowlisted"   "$(check '[{"argv":["flatpak","run","com.x;rm"]}]')" skip
eq "flatpak extra args"       "$(check '[{"argv":["flatpak","run","--command=sh","org.x"]}]')" skip
eq "argv not a list"          "$(check '[{"argv":"bash"}]')" skip
eq "empty argv element"       "$(check '[{"argv":["bash",""]}]')" skip
eq "room not a list"          "$(check '{"a":1}')" "not a list"

echo "ws-setup (on a copy, stand-in Hyprland)"
cfg=$tmp/cfg
mkdir -p "$cfg/hypr" "$cfg/omarchy" "$tmp/home/.config/omarchy/plugins/swordfish.workspaces" "$tmp/sbin"
: >"$tmp/home/.config/omarchy/plugins/swordfish.workspaces/ws-step"
cat >"$cfg/hypr/hyprland.lua" <<'EOF'
require("hypr.input")
require("hypr.bindings")
-- personal config
EOF
cat >"$cfg/hypr/input.lua" <<'EOF'
-- Enable touchpad gestures for changing workspaces.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
EOF
echo '-- my binds' >"$cfg/hypr/bindings.lua"
cp -r "$cfg/hypr" "$tmp/orig"
# A stand-in for Hyprland that "runs" whatever the config copy says, so
# ws-setup's checks are exercised for real (there is no switch in ws-setup
# to skip them). HUD_STUB_MODE breaks one thing at a time:
#   reload-fails       no reload is ever acknowledged
#   reload-fails-once  the first reload is refused, later ones work
#   errors-after       config errors appear once the config changed
#   errors-before      the config has errors from the start
#   unreachable        Hyprland doesn't answer at all
#   stale              Hyprland keeps running the old bindings
#   lock               the first reload fails and the config folder turns
#                      read-only, so nothing can be put back
#   module-fails       the bindings appear, but the generated file stops
#                      with an error before its end
#   no-rerun           reloads are acknowledged without running the config
#   slow               a reload takes two seconds (to interrupt a run)
cat >"$tmp/sbin/hyprctl" <<'STUB'
#!/usr/bin/env bash
hypr=$HUD_STUB_CFG/hypr
mode=${HUD_STUB_MODE:-}
changed() { ! diff -rq "$HUD_STUB_REF" "$hypr" >/dev/null 2>&1; }
[[ $mode == unreachable ]] && exit 1
case $1 in
  reload)
    case $mode in
      reload-fails) echo "refused"; exit 1 ;;
      reload-fails-once) [[ -e $HUD_STUB_CFG/.reloaded ]] || { : >"$HUD_STUB_CFG/.reloaded"; echo "refused"; exit 1; } ;;
      lock) [[ -e $HUD_STUB_CFG/.reloaded ]] || { : >"$HUD_STUB_CFG/.reloaded"; chmod 555 "$hypr"; exit 1; } ;;
      slow) sleep 2 ;;
    esac
    # A real reload runs the config again, so the file counts as run again.
    [[ $mode == no-rerun ]] || rm -f "$HUD_STUB_CFG/.forgot"
    echo ok ;;
  eval)
    # package.loaded["hypr.hud_workspaces"]: true once the generated file
    # ran to its end, until it is forgotten (rawset ... nil).
    view=$hypr
    [[ $mode == stale ]] && view=$HUD_STUB_REF
    loaded=0
    if grep -qF 'require, "hypr.hud_workspaces"' "$view/hyprland.lua" 2>/dev/null && [[ -f $view/hud_workspaces.lua ]] &&
        [[ ! -e $HUD_STUB_CFG/.forgot && $mode != module-fails ]]; then
      loaded=1
    fi
    case $2 in
      rawset*) : >"$HUD_STUB_CFG/.forgot"; echo ok ;;
      *"== true"*) (( loaded )) && echo ok || echo 'error: [string "return assert..."]:1: hud_workspaces.lua did not run to its end' ;;
      *"== nil"*) (( loaded )) && echo 'error: [string "return assert..."]:1: hud_workspaces.lua is still loaded' || echo ok ;;
      *) echo ok ;;
    esac ;;
  configerrors)
    [[ $mode == errors-before ]] && echo "hyprland.lua:3: something else is broken"
    [[ $mode == errors-after ]] && changed && echo "hud_workspaces.lua:1: unexpected symbol"
    echo ;;
  binds)
    view=$hypr
    [[ $mode == stale ]] && view=$HUD_STUB_REF
    out='[]'
    if grep -qF 'managed by ws-setup' "$view/hyprland.lua" 2>/dev/null && [[ -f $view/hud_workspaces.lua ]]; then
      out='[{"description":"Switch to card 1"}]'
      grep -q 'drop window on a card' "$view/hud_workspaces.lua" &&
        out='[{"description":"Switch to card 1"},{"description":"HUD Workspaces: drop window on a card"}]'
    fi
    echo "$out" ;;
esac
exit 0
STUB
chmod +x "$tmp/sbin/hyprctl"
mkdir -p "$tmp/run"
setup() { XDG_CONFIG_HOME=$cfg XDG_RUNTIME_DIR=$tmp/run HOME=$tmp/home HUD_STUB_CFG=$cfg HUD_STUB_REF=$tmp/ref PATH=$tmp/sbin:$PATH "$src/ws-setup" "$@"; }
st() { setup status | jq -r "$1"; }
# What a broken run starts from, to compare with afterwards.
mark() { rm -rf "$tmp/ref"; cp -r "$cfg/hypr" "$tmp/ref"; rm -f "$cfg/.reloaded" "$cfg/.forgot"; cp -f "$cfg/omarchy/hud-workspaces/setup.json" "$tmp/ref-state" 2>/dev/null || : >"$tmp/ref-state"; }
unchanged() { diff -r "$tmp/ref" "$cfg/hypr" >/dev/null && { [[ ! -s $tmp/ref-state ]] || cmp -s "$tmp/ref-state" "$cfg/omarchy/hud-workspaces/setup.json"; }; }
grep -q 'NO_RELOAD' "$src/ws-setup" && bad "no switch to skip the reload check" || ok "no switch to skip the reload check"
eq "starts not installed"         "$(st .installed)" false
eq "status: live state agrees"    "$(st .active)" true
HOME=$tmp/nohome XDG_CONFIG_HOME=$cfg HUD_STUB_CFG=$cfg PATH=$tmp/sbin:$PATH "$src/ws-setup" install --quiet 2>/dev/null
eq "install refuses without the plugin" "$?/$(st .installed)" 1/false
setup install --quiet
eq "installed"                    "$?/$(st .ok)" 0/true
eq "installed and running"        "$(st .active)" true
eq "stock swipe off"              "$(st .stockSwipe)" false
eq "drop on by default"           "$(st .drop)" true
command -v luac >/dev/null && { luac -p "$cfg/hypr/hud_workspaces.lua" && ok "generated Lua parses" || bad "generated Lua parses"; }
setup install --quiet
eq "idempotent loader"            "$(grep -c 'managed by ws-setup' "$cfg/hypr/hyprland.lua")" 1
setup install --no-drop --quiet
eq "drop off"                     "$(st .drop)" false
[[ -e $cfg/omarchy/hooks/post-update.d/hud-workspaces.hook ]] && bad "no hook unless asked" || ok "no hook unless asked"
setup install --auto-reapply --quiet
[[ -x $cfg/omarchy/hooks/post-update.d/hud-workspaces.hook ]] && ok "hook with --auto-reapply" || bad "hook with --auto-reapply"
echo '-- an update rewrote this' >"$cfg/hypr/hud_workspaces.lua"
eq "detects a changed file"       "$(st .ok)" false
setup reapply --quiet
eq "reapply restores it"          "$(st .ok)/$(st .active)" true/true
setup remove --quiet
diff -q "$tmp/orig/hyprland.lua" "$cfg/hypr/hyprland.lua" >/dev/null && ok "remove: hyprland.lua as before" || bad "remove: hyprland.lua as before" "$(diff "$tmp/orig/hyprland.lua" "$cfg/hypr/hyprland.lua")"
diff -q "$tmp/orig/input.lua" "$cfg/hypr/input.lua" >/dev/null && ok "remove: input.lua as before" || bad "remove: input.lua as before" "$(diff "$tmp/orig/input.lua" "$cfg/hypr/input.lua")"
[[ -e $cfg/hypr/hud_workspaces.lua || -e $cfg/omarchy/hooks/post-update.d/hud-workspaces.hook ]] &&
  bad "remove: files gone" || ok "remove: files gone"
# Legacy README snippet is migrated.
cat >>"$cfg/hypr/bindings.lua" <<'EOF'
-- HUD Workspaces: Super+<number> follows the bar order (the n-th card), not the
local hud_ws_step = os.getenv("HOME") .. "/.config/omarchy/plugins/swordfish.workspaces/ws-step"
for n = 1, 10 do
  o.bind("SUPER + x", "y", hud_ws_step .. " slot " .. n)
end
EOF
eq "legacy detected"              "$(st .legacy)" true
setup install --quiet
eq "legacy migrated"              "$(st .legacy)/$(st .ok)" false/true
eq "rest of bindings.lua kept"    "$(cat "$cfg/hypr/bindings.lua")" "-- my binds"
# Window drop on its own: rewrites only the generated file, never installs.
cp "$cfg/hypr/hyprland.lua" "$tmp/main-before.lua"
cp "$cfg/hypr/input.lua" "$tmp/input-before.lua"
setup drop off --quiet
eq "drop off alone"               "$(st .drop)/$(st .ok)" false/true
eq "drop choice remembered"       "$(jq -r .drop "$cfg/omarchy/hud-workspaces/setup.json")" false
diff -q "$tmp/main-before.lua" "$cfg/hypr/hyprland.lua" >/dev/null && diff -q "$tmp/input-before.lua" "$cfg/hypr/input.lua" >/dev/null &&
  ok "drop: only the generated file changes" || bad "drop: only the generated file changes"
setup drop on --quiet
eq "drop on alone"                "$(st .drop)" true

echo "ws-setup: no change without a verified backup and a confirmed reload"
bk=$cfg/omarchy/hud-workspaces/backups
# The backup can't be made: nothing may be written.
mark; chmod 500 "$bk"
msg=$(setup drop off --quiet 2>&1); rc=$?
chmod 700 "$bk"
eq "drop: failed backup stops the run"       "$rc" 1
unchanged && ok "drop: failed backup changes nothing" || bad "drop: failed backup changes nothing"
[[ $msg == *"verified backup"*"nothing changed"* ]] && ok "drop: failed backup is reported" || bad "drop: failed backup is reported" "$msg"
eq "drop: still on after the failed backup"  "$(st .drop)/$(jq -r .drop "$cfg/omarchy/hud-workspaces/setup.json")" true/true
# A copy that doesn't match the original is not a backup.
mkdir -p "$tmp/cpbin"
printf '#!/bin/sh\nfor a; do last=$a; done\n: >"$last"\n' >"$tmp/cpbin/cp"; chmod +x "$tmp/cpbin/cp"
mark
msg=$(XDG_CONFIG_HOME=$cfg XDG_RUNTIME_DIR=$tmp/run HOME=$tmp/home HUD_STUB_CFG=$cfg HUD_STUB_REF=$tmp/ref PATH=$tmp/cpbin:$tmp/sbin:$PATH "$src/ws-setup" drop off --quiet 2>&1); rc=$?
eq "drop: an unequal copy stops the run"     "$rc" 1
unchanged && ok "drop: an unequal copy changes nothing" || bad "drop: an unequal copy changes nothing"
# The reload isn't acknowledged: files go back, and that is checked.
mark
msg=$(HUD_STUB_MODE=reload-fails-once setup drop off --quiet 2>&1); rc=$?
eq "drop: unacknowledged reload fails"       "$rc" 1
unchanged && ok "drop: unacknowledged reload leaves the old file and option" || bad "drop: unacknowledged reload leaves the old file and option"
[[ $msg == *"didn't acknowledge the reload"*"restored and checked"* ]] && ok "drop: says what happened" || bad "drop: says what happened" "$msg"
# Hyprland never confirms, not even the restored config: files are back,
# but success isn't claimed.
mark
msg=$(HUD_STUB_MODE=reload-fails setup drop off --quiet 2>&1); rc=$?
eq "drop: restore not confirmed by Hyprland" "$rc" 4
unchanged && ok "drop: files are back all the same" || bad "drop: files are back all the same"
[[ $msg == *"didn't confirm running them again"* && $msg != *"restored and checked. Nothing changed"* ]] &&
  ok "drop: doesn't claim a confirmed restore" || bad "drop: doesn't claim a confirmed restore" "$msg"
# Config errors after the change.
mark
msg=$(HUD_STUB_MODE=errors-after setup drop off --quiet 2>&1); rc=$?
eq "drop: config errors roll back"           "$rc" 1
unchanged && ok "drop: config errors leave the old file and option" || bad "drop: config errors leave the old file and option"
[[ $msg == *"unexpected symbol"* ]] && ok "drop: shows Hyprland's errors" || bad "drop: shows Hyprland's errors" "$msg"
# Reload acknowledged, no errors, but Hyprland isn't running the new file.
mark
msg=$(HUD_STUB_MODE=stale setup drop off --quiet 2>&1); rc=$?
eq "drop: unconfirmed live state rolls back" "$rc" 1
unchanged && ok "drop: unconfirmed live state leaves the old file and option" || bad "drop: unconfirmed live state leaves the old file and option"
# The previous file can't be put back: say so, with where the copy is.
mark
msg=$(HUD_STUB_MODE=lock setup drop off --quiet 2>&1); rc=$?
chmod 755 "$cfg/hypr"
eq "drop: failed restore is not called restored" "$rc" 4
[[ $msg == *"could NOT"*"your copy: $bk/hud_workspaces.lua."* ]] && ok "drop: failed restore names the file and its copy" || bad "drop: failed restore names the file and its copy" "$msg"
eq "drop: option not committed after a failed restore" "$(jq -r .drop "$cfg/omarchy/hud-workspaces/setup.json")" true
copy=$(ls -1t "$bk"/hud_workspaces.lua.* | head -1)
cp "$copy" "$cfg/hypr/hud_workspaces.lua"
# Before any edit: Hyprland must answer and the config must be clean.
mark
msg=$(HUD_STUB_MODE=unreachable setup drop off --quiet 2>&1); rc=$?
unchanged && eq "drop: Hyprland unreachable, nothing changed" "$rc" 1 || bad "drop: Hyprland unreachable, nothing changed"
mark
msg=$(HUD_STUB_MODE=errors-before setup drop off --quiet 2>&1); rc=$?
unchanged && eq "drop: config already broken, nothing changed" "$rc" 1 || bad "drop: config already broken, nothing changed"
# Install and remove go through the same steps.
mark
msg=$(HUD_STUB_MODE=errors-after setup install --no-drop --quiet 2>&1); rc=$?
eq "install: config errors roll back"        "$rc" 1
unchanged && ok "install: every file as before" || bad "install: every file as before"
mark
msg=$(HUD_STUB_MODE=reload-fails-once setup remove --quiet 2>&1); rc=$?
eq "remove: unacknowledged reload fails"     "$rc/$(st .ok)" 1/true
unchanged && ok "remove: every file as before" || bad "remove: every file as before"
[[ -f $cfg/omarchy/hud-workspaces/setup.json ]] && ok "remove: options kept when it failed" || bad "remove: options kept when it failed"

echo "ws-setup: the new file must really have run; one run at a time"
copies() { ls -1 "$bk" | grep -c '\.lua\.'; }
# The bindings are there, but the generated file stopped before its end
# (the loader's pcall would hide that from the config errors).
mark; before=$(copies)
msg=$(HUD_STUB_MODE=module-fails setup drop off --quiet 2>&1); rc=$?
eq "drop: a file that didn't run to its end rolls back" "$rc" 1
unchanged && ok "drop: old file and option kept" || bad "drop: old file and option kept"
eq "a run that changed nothing leaves no copies" "$(copies)" "$before"
# Same options again: the bindings can't tell old from new, so the reload
# itself must be seen to run the file.
mark
msg=$(HUD_STUB_MODE=no-rerun setup install --quiet 2>&1); rc=$?
eq "install: a reload that ran nothing isn't confirmed" "$rc" 1
unchanged && ok "install: every file as before (nothing re-ran)" || bad "install: every file as before (nothing re-ran)"
setup install --quiet
eq "install: same options again, really reloaded" "$?/$(st .ok)/$(st .active)" 0/true/true
# A mistyped option installs nothing else by accident.
mark
setup install --nodrop --quiet 2>/dev/null
eq "unknown option refused" "$?" 2
unchanged && ok "unknown option changes nothing" || bad "unknown option changes nothing"
# One run at a time.
mark
msg=$( ( flock 8; setup drop off --quiet 2>&1 ) 8>"$tmp/run/hud-workspaces-setup.lock" ); rc=$?
[[ $rc == 1 && $msg == *"Another ws-setup"* ]] && unchanged && ok "a second run waits its turn (lock)" || bad "a second run waits its turn (lock)" "$rc $msg"
# Interrupted between the edit and the confirmation: everything goes back.
mark
env XDG_CONFIG_HOME=$cfg XDG_RUNTIME_DIR=$tmp/run HOME=$tmp/home HUD_STUB_CFG=$cfg HUD_STUB_REF=$tmp/ref HUD_STUB_MODE=slow PATH=$tmp/sbin:$PATH \
  "$src/ws-setup" drop off --quiet 2>"$tmp/int.err" &
pid=$!
sleep 0.8; kill -TERM "$pid" 2>/dev/null; wait "$pid"; rc=$?
eq "interrupted run reports it" "$rc" 1
unchanged && ok "interrupted run puts everything back" || bad "interrupted run puts everything back" "$(cat "$tmp/int.err")"
grep -q 'Interrupted' "$tmp/int.err" && ok "interrupted run says so" || bad "interrupted run says so" "$(cat "$tmp/int.err")"
# A hook you opted into survives a plain install; --no-auto-reapply ends it.
setup install --auto-reapply --quiet
setup install --quiet
[[ -x $cfg/omarchy/hooks/post-update.d/hud-workspaces.hook ]] && eq "plain install keeps the hook you chose" "$(jq -r .autoReapply "$cfg/omarchy/hud-workspaces/setup.json")" true || bad "plain install keeps the hook you chose"
setup install --no-auto-reapply --quiet
[[ -e $cfg/omarchy/hooks/post-update.d/hud-workspaces.hook ]] && bad "--no-auto-reapply removes the hook" || ok "--no-auto-reapply removes the hook"
# A stock swipe line that came back next to the markers is switched off too.
echo 'hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })' >>"$cfg/hypr/input.lua"
eq "a returned stock swipe is noticed" "$(st .stockSwipe)/$(st .ok)" true/false
setup install --quiet
eq "install switches it off again" "$?/$(st .stockSwipe)/$(st .ok)" 0/false/true
sed -i '$d' "$cfg/hypr/input.lua"
# Hand-pasted lines that can't be taken out stop the install, with a reason.
cp "$cfg/hypr/bindings.lua" "$tmp/bindings-good.lua"
cat >>"$cfg/hypr/bindings.lua" <<'EOF'
-- HUD Workspaces: Super+<number> follows the bar order (the n-th card), not the
local hud_ws_step = os.getenv("HOME") .. "/.config/omarchy/plugins/swordfish.workspaces/ws-step"
for n = 1, 10 do
  o.bind("SUPER + x", "y", hud_ws_step .. " slot " .. n)
end -- edited by hand
my_own_bind_after()
function mine()
end
EOF
mark
msg=$(setup install --quiet 2>&1); rc=$?
[[ $rc == 1 && $msg == *"by hand"*"restored and checked"* ]] && unchanged && ok "an edited old snippet stops the install, nothing lost" || bad "an edited old snippet stops the install, nothing lost" "$rc $msg"
cp "$tmp/bindings-good.lua" "$cfg/hypr/bindings.lua"
# Your own binds that call ws-step (the README's example) are not a snippet.
cat >>"$cfg/hypr/bindings.lua" <<'EOF'
local ws_step = os.getenv("HOME") .. "/.config/omarchy/plugins/swordfish.workspaces/ws-step"
o.bind("SUPER + ALT + RIGHT", "Next card", ws_step .. " next")
EOF
eq "own ws-step binds aren't legacy" "$(st .legacy)/$(st .ok)" false/true
setup install --quiet
eq "install leaves own ws-step binds alone" "$?/$(grep -c 'Next card' "$cfg/hypr/bindings.lua")" 0/1
cp "$tmp/bindings-good.lua" "$cfg/hypr/bindings.lua"
# Anything that isn't an option it knows is refused, dashes or not.
mark
setup install nodrop --quiet 2>/dev/null
eq "unknown word refused" "$?" 2
unchanged && ok "unknown word changes nothing" || bad "unknown word changes nothing"
# The hook itself says whether re-applying is on, also with no options file.
setup install --auto-reapply --quiet
rm -f "$cfg/omarchy/hud-workspaces/setup.json"
setup drop off --quiet; setup drop on --quiet
eq "drop: remembered options agree with the hook" "$(jq -r .autoReapply "$cfg/omarchy/hud-workspaces/setup.json")" true
setup install --no-auto-reapply --quiet
# Turning the stock swipe back on never leaves two of them.
echo 'hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })' >>"$cfg/hypr/input.lua"
setup remove --quiet
eq "remove: one stock swipe line, not two" "$?/$(grep -cxF 'hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })' "$cfg/hypr/input.lua")" 0/1
cp "$tmp/orig/input.lua" "$cfg/hypr/input.lua"
setup install --quiet
# A damaged end marker never takes the rest of the file with it.
cp "$cfg/hypr/hyprland.lua" "$tmp/main-good.lua"; cp "$cfg/hypr/input.lua" "$tmp/input-good.lua"
sed -i 's/^-- <<< HUD Workspaces <<<$/-- <<< HUD Workspaces <<< /' "$cfg/hypr/hyprland.lua" "$cfg/hypr/input.lua"
echo 'my_own_line_main()' >>"$cfg/hypr/hyprland.lua"; echo 'my_own_line_input()' >>"$cfg/hypr/input.lua"
setup remove --quiet
eq "remove with damaged end markers" "$?/$(st .installed)" 0/false
grep -q 'my_own_line_main()' "$cfg/hypr/hyprland.lua" && grep -q 'my_own_line_input()' "$cfg/hypr/input.lua" &&
  ok "damaged markers: the rest of both files is kept" || bad "damaged markers: the rest of both files is kept"
grep -qxF 'hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })' "$cfg/hypr/input.lua" && ok "damaged markers: stock swipe back" || bad "damaged markers: stock swipe back"
cp "$tmp/orig/hyprland.lua" "$cfg/hypr/hyprland.lua"; cp "$tmp/orig/input.lua" "$cfg/hypr/input.lua"
setup install --quiet
# Errors that were already there don't block the way out; install still refuses.
mark
HUD_STUB_MODE=errors-before setup remove --quiet 2>/dev/null
eq "remove works with errors that were there before" "$?/$(st .installed)" 0/false
mark
HUD_STUB_MODE=errors-before setup install --quiet 2>/dev/null; rc=$?
unchanged && eq "install still refuses a broken config" "$rc/$(st .installed)" 1/false || bad "install still refuses a broken config"
setup install --quiet
# A failed remove of a linked generated file leaves the link a link.
mv "$cfg/hypr/hud_workspaces.lua" "$tmp/dotfiles-gen.lua"
ln -s "$tmp/dotfiles-gen.lua" "$cfg/hypr/hud_workspaces.lua"
mark
HUD_STUB_MODE=reload-fails-once setup remove --quiet 2>/dev/null
[[ $? == 1 && -L $cfg/hypr/hud_workspaces.lua && -f $tmp/dotfiles-gen.lua ]] && ok "failed remove: a linked file is still a link" || bad "failed remove: a linked file is still a link"
rm -f "$cfg/hypr/hud_workspaces.lua"; mv "$tmp/dotfiles-gen.lua" "$cfg/hypr/hud_workspaces.lua"
# ws-settings keeps the settings backups in the same folder: pruning the
# config copies must never take those.
first_copy=$(ls -1tr "$bk" | grep -E '^hud_workspaces\.lua\.' | head -1)
for d in 01 02 03 04 05 06 07 08 09 10 11 12 13 14; do echo '{}' >"$bk/2026-01-$d.json"; done
echo '{}' >"$bk/latest.json"
touch -d '2026-01-01' "$bk"/*.json
for i in 1 2 3 4 5 6 7 8; do setup drop off --quiet; setup drop on --quiet; done
eq "prune: settings backups untouched"       "$(ls -1 "$bk" | grep -c '\.json$')" 15
(( $(ls -1 "$bk" | grep -c '\.lua\.') <= 24 )) && ok "prune: last 20 config copies kept (plus each file's first)" || bad "prune: last 20 config copies kept (plus each file's first)"
[[ -e $bk/$first_copy ]] && ok "prune: the first copy of a file is never dropped" || bad "prune: the first copy of a file is never dropped"
# A symlinked config (dotfiles manager) keeps its link.
mv "$cfg/hypr/hud_workspaces.lua" "$tmp/dotfiles-gen.lua"
ln -s "$tmp/dotfiles-gen.lua" "$cfg/hypr/hud_workspaces.lua"
setup drop off --quiet
[[ -L $cfg/hypr/hud_workspaces.lua ]] && eq "symlinked file stays a link" "$(st .drop)/$(st .ok)" false/true || bad "symlinked file stays a link"
rm -f "$cfg/hypr/hud_workspaces.lua"; mv "$tmp/dotfiles-gen.lua" "$cfg/hypr/hud_workspaces.lua"
setup drop on --quiet
setup remove --quiet
eq "removed"                                 "$?/$(st .installed)/$(st .active)" 0/false/true
setup drop off --quiet 2>/dev/null
eq "drop refuses when not installed" "$?/$(st .installed)" 3/false
[[ -e $cfg/hypr/hud_workspaces.lua ]] && bad "drop installs nothing" || ok "drop installs nothing"
diff -q "$tmp/orig/hyprland.lua" "$cfg/hypr/hyprland.lua" >/dev/null && ok "drop: hyprland.lua as before" ||
  bad "drop: hyprland.lua as before" "$(diff "$tmp/orig/hyprland.lua" "$cfg/hypr/hyprland.lua")"
# The widget's toggle uses that, and only Install installs.
toggle=$(awk '/label: "Window drop"/,/^      }$/' "$src/Workspaces.qml")
grep -q '"install"' <<<"$toggle" && bad "widget: window drop toggle never installs" || ok "widget: window drop toggle never installs"

echo "ws-room capture (stubbed Hyprland)"
mkdir -p "$tmp/bin"
cat >"$tmp/bin/hyprctl" <<'STUB'
#!/usr/bin/env bash
[[ ${HUD_STUB_FAIL:-} == 1 ]] && exit 1
[[ ${HUD_STUB_FAIL:-} == junk ]] && { echo 'not json'; exit 0; }
[[ $1 == clients ]] && echo '[]'
exit 0
STUB
printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/gdbus"
chmod +x "$tmp/bin/hyprctl" "$tmp/bin/gdbus"
cap() { PATH=$tmp/bin:$PATH "$src/ws-room" capture-deck "$@"; }
out=$(cap 3 4); eq "capture-deck: empty workspaces" "$?:$out" '0:{"3":[],"4":[]}'
out=$(HUD_STUB_FAIL=1 cap 3 4); eq "capture-deck: Hyprland unreachable fails" "$?:$out" "1:"
out=$(HUD_STUB_FAIL=junk cap 3); eq "capture-deck: bad window list fails" "$?:$out" "1:"
out=$(cap 3 x); eq "capture-deck: bad id fails" "$?:$out" "1:"
# A failed capture must never be saved as "no apps".
grep -q 'finishProfileSave(String(profileCaptureOut.text), code)' "$src/Workspaces.qml" &&
  grep -q 'finishRoomSave(String(roomCaptureOut.text), code)' "$src/Workspaces.qml" &&
  ! grep -q 'onStreamFinished: root.finish\(Profile\|Room\)Save' "$src/Workspaces.qml" &&
  ok "widget: captures checked before saving" || bad "widget: captures checked before saving"

echo "ws-room: rooms outlive their apps"
# A file manager that is gone: the folder opens in the one that is here.
gone=""
for fm in caja nemo pcmanfm-qt thunar dolphin nautilus; do command -v "$fm" >/dev/null || { gone=$fm; break; }; done
mkdir -p "$tmp/fmbin" "$tmp/data/applications" "$tmp/some dir"
printf '#!/bin/sh\nexit 0\n' >"$tmp/fmbin/folio"
printf '#!/bin/sh\necho folio.desktop\n' >"$tmp/fmbin/xdg-mime"
chmod +x "$tmp/fmbin/folio" "$tmp/fmbin/xdg-mime"
fcheck() { PATH=$tmp/fmbin:$PATH XDG_DATA_HOME=$tmp/data "$src/ws-room" check "$1"; }
if [[ -n $gone ]]; then
  eq "missing file manager: folder kept" "$(fcheck '[{"class":"x","argv":["'"$gone"'","--new-window","'"$tmp"'/some dir"],"cwd":"/"}]')" "folio $(printf '%q' "$tmp/some dir")"
  eq "missing file manager: cwd as the folder" "$(fcheck '[{"class":"x","argv":["'"$gone"'"],"cwd":"'"$tmp"'/some dir"}]')" "folio $(printf '%q' "$tmp/some dir")"
  grep -q "$gone isn't installed, folder opened with folio instead" "$XDG_STATE_HOME/hud-workspaces/log" && ok "missing file manager: logged" || bad "missing file manager: logged"
fi
eq "other missing programs still skipped" "$(fcheck '[{"class":"x","argv":["/nonexistent/prog","/tmp"]}]')" skip
# An app saved as a bare runtime starts through its desktop entry.
printf '[Desktop Entry]\nName=T\nExec=sh -c "echo hi" %%U\nStartupWMClass=hudtest.App\n\n[Desktop Action x]\nExec=false\n' >"$tmp/data/applications/t.desktop"
eq "bare runtime: desktop entry by class"   "$(fcheck '[{"class":"hudtest.App","argv":["/nonexistent/electron43"]}]')" 'sh -c echo\ hi'
eq "bare runtime: no entry, skipped"        "$(fcheck '[{"class":"hudtest.None","argv":["/nonexistent/electron43"]}]')" skip
eq "bare runtime: odd class never looked up" "$(fcheck '[{"class":"../../x","argv":["/nonexistent/electron43"]}]')" skip
printf '[Desktop Entry]\nExec=sh -c "unterminated %%f\n' >"$tmp/data/applications/hudtest.Bad.desktop"
eq "bare runtime: broken entry, skipped"    "$(fcheck '[{"class":"hudtest.Bad","argv":["/nonexistent/electron43"]}]')" skip
# Every launch ends with counts, so the widget can say what didn't open.
deck() { PATH=$tmp/bin:$PATH "$src/ws-room" launch-deck "$1" 2>/dev/null | tail -1; }
eq "launch: empty deck summary"             "$(deck '[]')" '{"started":0,"skipped":0,"late":0}'
eq "launch: skipped apps counted"           "$(deck '[{"ws":3,"apps":[{"argv":["/nonexistent/a"]},{"argv":"bad"}]}]')" '{"started":0,"skipped":2,"late":0}'

echo "ws-settings import validation"
eq "rejects a non-object" "$("$src/ws-settings" import <(echo '[1]') 2>&1 | head -c 30)" "Not a HUD Workspaces settings "

# Import writes shell.json itself: known keys only, types checked, JSON kept
# as text, file stays private.
scfg=$tmp/scfg
mkdir -p "$scfg/omarchy"
echo '{"bar":{"layout":{"left":[{"id":"swordfish.workspaces","order":"[1,2]"}],"center":[],"right":[]}}}' >"$scfg/omarchy/shell.json"
chmod 600 "$scfg/omarchy/shell.json"
ws_settings() { XDG_CONFIG_HOME=$scfg XDG_STATE_HOME=$tmp/state "$src/ws-settings" "$@"; }
echo '{"rooms":[{"name":"A","apps":[]}],"profiles":"[{\"name\":\"P\",\"rooms\":[]}]","wrapSwipe":"yes","evil":1,"transitionDuration":600,"overflow":"shrink","stackAfter":"2"}' >"$tmp/imp.json"
ws_settings import "$tmp/imp.json" >/dev/null
e=$(jq -c '.bar.layout.left[0]' "$scfg/omarchy/shell.json")
eq "import: rooms stored as text"   "$(jq -r '.rooms | type' <<<"$e")" string
eq "import: profiles kept"          "$(jq -r '.profiles | fromjson | .[0].name' <<<"$e")" P
eq "import: wrong type dropped"     "$(jq -r 'has("wrapSwipe")' <<<"$e")" false
eq "import: unknown key dropped"    "$(jq -r 'has("evil")' <<<"$e")" false
eq "import: number kept"            "$(jq -r '.transitionDuration' <<<"$e")" 600
eq "import: overflow kept"          "$(jq -r '.overflow' <<<"$e")" shrink
eq "import: stackAfter as text dropped" "$(jq -r 'has("stackAfter")' <<<"$e")" false
eq "import: other keys kept"        "$(jq -r '.order' <<<"$e")" "[1,2]"
# An import names the programs its rooms would start.
echo '{"rooms":[{"name":"R","apps":[{"class":"x","argv":["bash","-c","echo hi"]},{"class":"foot","argv":["/usr/bin/foot"]}]}],"profiles":[{"name":"Q","rooms":[{"name":"r","apps":[{"argv":["firefox"]}]}]}]}' >"$tmp/imp2.json"
out=$(ws_settings import "$tmp/imp2.json")
[[ $out == *"Its rooms start: bash, firefox, foot "* ]] && ok "import: names the programs its rooms start" || bad "import: names the programs its rooms start" "$out"
# A cut-off or invalid line from the widget is not a save.
cp "$scfg/omarchy/shell.json" "$tmp/shell-before.json"
echo '{"transition":"fa' | ws_settings apply 2>/dev/null
eq "apply: invalid input fails" "$?" 1
cmp -s "$tmp/shell-before.json" "$scfg/omarchy/shell.json" && ok "apply: invalid input writes nothing" || bad "apply: invalid input writes nothing"
echo '[1,2]' | ws_settings apply 2>/dev/null
eq "apply: a non-object fails" "$?" 1
echo '{"evil":1,"wrapSwipe":"yes"}' | ws_settings apply 2>/dev/null
eq "apply: nothing it writes is not a save" "$?" 1
echo '{"lastBoot":"abc","fitReserve":12}' | ws_settings apply
eq "apply: the widget's own two keys are written" "$?/$(jq -r '.bar.layout.left[0] | "\(.lastBoot)/\(.fitReserve)"' "$scfg/omarchy/shell.json")" 0/abc/12
ws_settings export "$tmp/exp.json" >/dev/null
eq "export: leaves those two out" "$(jq -r 'has("lastBoot") or has("fitReserve")' "$tmp/exp.json")" false
echo '{"transition":"fade"}' | ws_settings apply
eq "apply: a settings object is written" "$?/$(jq -r '.bar.layout.left[0].transition' "$scfg/omarchy/shell.json")" 0/fade
# A linked shell.json keeps its link.
mv "$scfg/omarchy/shell.json" "$tmp/dot-shell.json"; ln -s "$tmp/dot-shell.json" "$scfg/omarchy/shell.json"
echo '{"transition":"glide"}' | ws_settings apply
[[ -L $scfg/omarchy/shell.json ]] && eq "apply: a linked shell.json stays a link" "$(jq -r '.bar.layout.left[0].transition' "$tmp/dot-shell.json")" glide || bad "apply: a linked shell.json stays a link"
rm -f "$scfg/omarchy/shell.json"; mv "$tmp/dot-shell.json" "$scfg/omarchy/shell.json"
grep -q '\[\[ \$target =~ \^\[0-9\]{1,2}\$ \]\]' "$src/ws-step" && ok "ws-step goto takes a number only" || bad "ws-step goto takes a number only"
eq "import: shell.json still 600"   "$(stat -c %a "$scfg/omarchy/shell.json")" 600
echo '{"hidden":"[3]"}' | ws_settings apply
eq "apply: reads stdin"             "$(jq -r '.bar.layout.left[0].hidden' "$scfg/omarchy/shell.json")" "[3]"
mkdir -p "$scfg/omarchy/hud-workspaces/backups"; chmod 755 "$scfg/omarchy/hud-workspaces/backups"
touch "$scfg/omarchy/hud-workspaces/backups/2026-01-01.json"; chmod 644 "$scfg/omarchy/hud-workspaces/backups/2026-01-01.json"
ws_settings backup
eq "backup: folder private"         "$(stat -c %a "$scfg/omarchy/hud-workspaces/backups")" 700
eq "backup: files private"          "$(stat -c %a "$scfg/omarchy/hud-workspaces/backups"/*.json | sort -u | tr '\n' ' ')" "600 "

# Import keeps what was there, and undo puts back exactly that.
entry_now() { jq -cS '.bar.layout.left[0]' "$scfg/omarchy/shell.json"; }
before=$(entry_now)
echo '{"labels":{"1":{"name":"Imported"}},"activeStyle":"outline"}' >"$tmp/imp2.json"
eq "import: says how many"          "$(ws_settings import "$tmp/imp2.json")" "Imported 2 settings."
eq "import: status offers undo"     "$(ws_settings status | jq -r .undo)" true
eq "undo: says how many"            "$(ws_settings undo | grep -c '^Put back [0-9]* settings\.$')" 1
eq "undo: entry exactly as before"  "$(entry_now)" "$before"
ws_settings undo >/dev/null
eq "undo twice: the import again"   "$(jq -r '.bar.layout.left[0].activeStyle' "$scfg/omarchy/shell.json")" outline
ws_settings undo >/dev/null
# No copy of the current settings, no import.
mkdir "$scfg/omarchy/hud-workspaces/backups/before-import.json.tmp"
msg=$(ws_settings import "$tmp/imp2.json" 2>&1); rc=$?
rmdir "$scfg/omarchy/hud-workspaces/backups/before-import.json.tmp"
eq "import: no copy, no import"     "$rc/$(entry_now)" "1/$before"
[[ $msg == *"nothing was imported"* ]] && ok "import: says nothing was imported" || bad "import: says nothing was imported" "$msg"
msg=$(ws_settings import "$tmp/nope.json" 2>&1); eq "import: missing file fails" "$?/$(entry_now)" "1/$before"
# A reboot's fresh start empties the cards; the named ones stay restorable.
bdir=$scfg/omarchy/hud-workspaces/backups
echo '{"labels":"{\"1\":{\"name\":\"Mail\"}}","rooms":"[{\"name\":\"R\",\"apps\":[]}]"}' | ws_settings apply
ws_settings backup
echo '{"labels":"{}"}' | ws_settings apply
ws_settings backup
eq "backup: named cards kept aside"  "$(jq -r '.labels | fromjson | .["1"].name' "$bdir/before-reset.json")" Mail
ws_settings restore >/dev/null
eq "restore: brings the names back"  "$(jq -r '.bar.layout.left[0].labels | fromjson | .["1"].name' "$scfg/omarchy/shell.json")" Mail
# The widget reports how these really ended, and asks before a restore.
grep -q 'root.settingsReplaced("Import")' "$src/Workspaces.qml" && grep -q 'root.settingsReplaced("Restore")' "$src/Workspaces.qml" &&
  ok "widget: import and restore report their result" || bad "widget: import and restore report their result"
grep -q 'if (!root.restoreArmed) {' "$src/Workspaces.qml" && ok "widget: restore asks first" || bad "widget: restore asks first"
grep -q 'IpcHandler' "$src/Workspaces.qml" && bad "widget: no test hook left in" || ok "widget: no test hook left in"
grep -q 'var here = root.dropPointHere(dropX, dropY)' "$src/Workspaces.qml" && ok "widget: drop tested in its screen's coordinates" || bad "widget: drop tested in its screen's coordinates"
grep -q 'id: writeWatch' "$src/Workspaces.qml" && grep -q 'if (root.writeSettings(sets) !== "later") root.runCmds(true)' "$src/Workspaces.qml" &&
  ok "widget: the save queue waits for its writer and can't hang" || bad "widget: the save queue waits for its writer and can't hang"
grep -q 'root.persistAll(order, hidden, labels, \[id\])' "$src/Workspaces.qml" && grep -q 'root.persistAll(order, hidden, labels, ids)' "$src/Workspaces.qml" &&
  ok "widget: room and profile cards stay on the bar" || bad "widget: room and profile cards stay on the bar"
grep -q 'root.freshStartCleared = cleared' "$src/Workspaces.qml" && ok "widget: fresh start says what it cleared" || bad "widget: fresh start says what it cleared"
grep -q 'omarchy-file-select --title "Import' "$src/Workspaces.qml" && bad "widget: chooser outside the write queue" || ok "widget: chooser outside the write queue"
grep -q 'root.launchDone(code, report(), kind)' "$src/Workspaces.qml" && ok "widget: launches report what didn't open" || bad "widget: launches report what didn't open"
grep -q 'root.draftLoadedFor !== root.editingId) renamePopup.loadDraft()' "$src/Workspaces.qml" && ok "widget: editor reloads for the card it edits" || bad "widget: editor reloads for the card it edits"

echo "no stored data on command lines"
for f in ws-room ws-settings; do
  grep -qE 'omarchy bar set|hyprctl eval' "$src/$f" && bad "$f: no omarchy bar set / hyprctl eval" || ok "$f: no omarchy bar set / hyprctl eval"
done
grep -q '"omarchy bar set ' "$src/Workspaces.qml" && bad "widget: writes settings in the shell" || ok "widget: writes settings in the shell"
grep -qE 'roomScript, "launch(-deck)?", String|JSON.stringify\(deck\)\]' "$src/Workspaces.qml" &&
  bad "widget: rooms launched via stdin" || ok "widget: rooms launched via stdin"
# External text (window titles, app and card names) must never be read as
# rich text: Qt's default AutoText would load <img src=...> URLs.
for f in Workspaces.qml DropIndicator.qml; do
  missing=$(python3 -I - "$src/$f" <<'PY'
import re, sys
lines = open(sys.argv[1]).read().split("\n")
bad = []
for i, l in enumerate(lines):
    if re.match(r"^\s*(?:[\w.]+:\s*)?(?:component \w+: )?Text \{\s*$", l):
        depth, j, ok = 0, i, False
        while j < len(lines):
            depth += lines[j].count("{") - lines[j].count("}")
            if "textFormat: Text.PlainText" in lines[j]:
                ok = True
            if depth == 0:
                break
            j += 1
        if not ok:
            bad.append(str(i + 1))
print(" ".join(bad))
PY
)
  eq "$f: every Text is plain text" "$missing" ""
done
# Qt 6.12 has its own Color type: the theme's colours are Commons.Color.
for f in Workspaces.qml DropIndicator.qml; do
  eq "$f: theme colours are Commons.Color" "$(grep -nP '(?<![.\w$])Color\.' "$src/$f" | head -3)" ""
  grep -q '^import qs.Commons as Commons$' "$src/$f" && ok "$f: imports qs.Commons as Commons" || bad "$f: imports qs.Commons as Commons"
done
# Omarchy plugin motion rules: every duration through Style.duration (so
# `omarchy toggle animations` turns it off), ease-out only, no bounce or
# overshoot. A PauseAnimation is a hold, not motion.
for f in Workspaces.qml DropIndicator.qml; do
  eq "$f: durations via Style.duration" "$(grep -n 'duration:' "$src/$f" | grep -v 'Style.duration' | grep -v PauseAnimation)" ""
  eq "$f: ease-out curves only" "$(grep -noE 'Easing\.(In[A-Za-z]*|OutBack|OutElastic|OutBounce|OutInBack|Linear)' "$src/$f")" ""
done
eq "check: reads stdin"             "$(echo '[{"argv":["ls","-la"]}]' | "$src/ws-room" check -)" "ls -la"

echo
echo "$pass passed, $fail failed"
(( fail == 0 ))
