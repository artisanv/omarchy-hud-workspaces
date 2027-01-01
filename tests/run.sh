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
eq "more than ten cards"             "$(order '{"order":"[12,1,11]"}' '[1,11,12,14,13]')" "12 1 11 2 3 4 5 13 14"
eq "up to 99, nothing above"         "$(order '{"order":"[99,100,250]"}' '[99,100]')" "99 1 2 3 4 5"

echo "ws-room resume (2.0)"
rdir=$tmp/rt/hud-workspaces; mkdir -p "$rdir"; chmod 700 "$tmp/rt" "$rdir"
rf=$(umask 077; mktemp "$rdir/resume.XXXXXX"); printf '%s\0' "$tmp" printf '%s' ran-it >"$rf"
out=$(printf 'y\n' | XDG_RUNTIME_DIR=$tmp/rt SHELL=/bin/true "$src/ws-room" resume "$rf")
[[ $out == *"Run it again?"*ran-it ]] && ok "resume: asks, then runs it on yes" || bad "resume: asks, then runs it on yes" "$out"
[[ -e $rf ]] && bad "resume: the file is deleted" || ok "resume: the file is deleted"
rf=$(umask 077; mktemp "$rdir/resume.XXXXXX"); printf '%s\0' "$tmp" printf '%s' ran-it >"$rf"
out=$(printf 'n\n' | XDG_RUNTIME_DIR=$tmp/rt SHELL=/bin/true "$src/ws-room" resume "$rf")
[[ $out == *"Run it again?"* && $out != *"[y/N] ran-it" ]] && ok "resume: n runs nothing" || bad "resume: n runs nothing" "$out"
printf '%s\0' "$tmp" printf '%s' ran-it >"$tmp/resume.abcdef"
out=$(printf 'y\n' | XDG_RUNTIME_DIR=$tmp/rt SHELL=/bin/true "$src/ws-room" resume "$tmp/resume.abcdef")
[[ $out != *"Run it again?"* ]] && ok "resume: a file outside the private folder is refused" || bad "resume: a file outside the private folder is refused" "$out"
pvr=$(jq -cn '[{apps:[{class:"foot",argv:["sh"],cwd:"/",inner:{cwd:"/tmp",argv:["claude","--resume","0f1e2d3c-aaaa"]}},
  {class:"foot",argv:["sh"],inner:{argv:[]}},{class:"foot",argv:["sh"],inner:{argv:["x\u0000y"]}}]}]' |
  XDG_STATE_HOME=$tmp/state HOME=$tmp/home "$src/ws-room" preview -)
eq "preview: the terminal program is shown" "$(jq -r '.[0].apps[0] | "\(.then)|\(.thenCwd)"' <<<"$pvr")" "claude --resume 0f1e2d3c-aaaa|/tmp"
eq "preview: an empty or broken program is not offered" "$(jq -r '[.[0].apps[1,2].then] | map(. // "-") | join(",")' <<<"$pvr")" "-,-"
# Which terminals can be handed a program, and how.
tw() { bash -c 'source <(sed -n "/^term_exec_word()/,/^}/p" "$1"); term_exec_word "$2" && echo "[$REPLY]"; echo "rc=$?"' _ "$src/ws-room" "$1"; }
[[ $(tw gnome-terminal) == --* ]] && ok "terminals: gnome-terminal takes --" || bad "terminals: gnome-terminal takes --"
[[ $(tw /usr/bin/alacritty) == -e* ]] && ok "terminals: alacritty takes -e" || bad "terminals: alacritty takes -e"
[[ $(tw xfce4-terminal) == "rc=1" ]] && ok "terminals: an unknown one is refused" || bad "terminals: an unknown one is refused" "$(tw xfce4-terminal)"
# Window places: dispatched with the address and numbers only after each
# matched a strict pattern.
sed -n '/^place_windows()/,/^}/p' "$src/ws-room" | grep -q '\[\[ \$addr =~ \^0x\[0-9a-fA-F\]+\$ && \$x =~' &&
  ! sed -n '/^place_windows()/,/^}/p' "$src/ws-room" | grep -q 'eval' &&
  ok "ws-room: window places go through checked numbers, no eval" || bad "ws-room: window places go through checked numbers, no eval"
grep -q 'claude_session' "$src/ws-room" && ! grep -qE '\.claude/sessions/[^"]*\.key' "$src/ws-room" &&
  ok "ws-room: reads only Claude Code's <pid>.json session record" || bad "ws-room: reads only Claude Code's <pid>.json session record"

# Enter alone is a no; a builtin or function is never run; what is shown
# can't hide control or format characters.
rf=$(umask 077; mktemp "$rdir/resume.XXXXXX"); printf '%s\0' "$tmp" printf '%s' ran-it >"$rf"
out=$(printf '\n' | XDG_RUNTIME_DIR=$tmp/rt SHELL=/bin/true "$src/ws-room" resume "$rf")
[[ $out != *"[y/N] ran-it" ]] && ok "resume: Enter alone runs nothing" || bad "resume: Enter alone runs nothing" "$out"
for b in eval log; do
  rf=$(umask 077; mktemp "$rdir/resume.XXXXXX"); printf '%s\0' "$tmp" "$b" 'echo BUILTIN-RAN' >"$rf"
  out=$(printf 'y\n' | XDG_RUNTIME_DIR=$tmp/rt XDG_STATE_HOME=$tmp/state SHELL=/bin/true "$src/ws-room" resume "$rf" 2>&1)
  [[ $out != *$'\nBUILTIN-RAN'* && $out == *"not installed"* ]] && ok "resume: $b (not a program on disk) isn't run" || bad "resume: $b (not a program on disk) isn't run" "$out"
done
rf=$(umask 077; mktemp "$rdir/resume.XXXXXX"); printf '%s\0' "$tmp" printf $'a\u202eb\e]52;c;x\a' >"$rf"
out=$(printf 'n\n' | XDG_RUNTIME_DIR=$tmp/rt SHELL=/bin/true "$src/ws-room" resume "$rf")
[[ $out == *'\u{202E}'* && $out != *$'\u202e'* && $out != *$'\e'* ]] && ok "resume: format and control characters are shown as codes" || bad "resume: format and control characters are shown as codes" "$out"
# Secrets and sizes are never captured.
ls_() { bash -c 'source <(sed -n "/^looks_secret()/,/^}/p" "$1"); shift; looks_secret "$@" && echo yes || echo no' _ "$src/ws-room" "$@"; }
eq "capture: a password word is a secret"  "$(ls_ psql --password x)" yes
eq "capture: user:pass@ is a secret"       "$(ls_ psql postgres://u:pw@db/x)" yes
eq "capture: -pSECRET is a secret"         "$(ls_ mysql -pSECRET)" yes
eq "capture: a plain command is not"       "$(ls_ npm run dev)" no
grep -q '(( total <= 16384 )) || return' "$src/ws-room" && grep -q '(( ${#arg} <= max_arg )) || return' "$src/ws-room" &&
  ok "capture: a program's command line is bounded" || bad "capture: a program's command line is bounded"
bt() { LC_ALL=C bash -c 'source <(sed -n "/^bare_title()/,/^}/p" "$1"); bare_title "$2"' _ "$src/ws-room" "$1"; }
eq "bare_title: a status mark goes, in any locale" "$(bt '✳ My session [+]')" "My session"
eq "bare_title: a plain title stays" "$(bt 'My session')" "My session"
grep -q 'mktemp)' <(sed -n '/^capture()/,/^}/p' "$src/ws-room") && bad "capture: no temp file" || ok "capture: no temp file"
pvr2=$(jq -cn '[{apps:[{class:"foot",argv:["foot"],inner:{argv:["bash","-c","x"]}},{class:"foot",argv:["foot"],inner:{argv:["/usr/bin/eval","x"]}}]}]' |
  XDG_STATE_HOME=$tmp/state HOME=$tmp/home "$src/ws-room" preview -)
eq "preview: a shell or eval is never offered as the program" "$(jq -r '[.[0].apps[] | .then // "-"] | join(",")' <<<"$pvr2")" "-,-"

echo "ws-room preview"
mkdir -p "$tmp/pbin"; printf '#!/bin/sh\n' >"$tmp/pbin/myapp"; chmod +x "$tmp/pbin/myapp"
long=$(printf 'x%.0s' {1..600})
pv=$(jq -cn --arg long "$long" '[{name:"A",apps:([{argv:["myapp","--title=a b",$long],cwd:"/"},{argv:["no-such-program-hud"]},{cmd:"myapp \"two words\""}] + [range(0;40) | {argv:["myapp",tostring]}])},{apps:[]}]' |
  PATH=$tmp/pbin:$PATH XDG_STATE_HOME=$tmp/state HOME=$tmp/home "$src/ws-room" preview -)
eq "preview: one entry per room" "$(jq -r 'length' <<<"$pv")" 2
eq "preview: as many apps as a launch starts, no more" "$(jq -r '.[0].apps | length' <<<"$pv")" 30
eq "preview: a long command is whole" "$(jq -r '.[0].apps[0].run | length' <<<"$pv")" $(( 5 + 1 + 13 + 1 + 600 ))
eq "preview: words are quoted where needed" "$(jq -r '.[0].apps[0].run[0:19]' <<<"$pv")" "myapp '--title=a b'"
eq "preview: the folder it starts in" "$(jq -r '.[0].apps[0].cwd' <<<"$pv")" /
eq "preview: a skipped app shows what was saved" "$(jq -r '.[0].apps[1] | "\(.run)|\(.saved)"' <<<"$pv")" "|no-such-program-hud"
# What runs here today is not always what is saved; the saved command and
# folder are given too, word for word, whatever runs.
printf '#!/bin/sh\n' >"$tmp/pbin/folio"; chmod +x "$tmp/pbin/folio"
mkdir -p "$tmp/home" "$tmp/pvdir"
pv2=$(jq -cn --arg gone "$tmp/later/caja" --arg nodir "$tmp/later-dir" --arg dir "$tmp/pvdir" '[{apps:[
    {class:"x", argv:[$gone, "--payload", "a b"], cwd:$dir},
    {argv:["myapp", "setup"], cwd:$nodir},
    {argv:["myapp", 5, "x\ny", ""]},
    {cmd:"myapp \"two words\""},
    {class:"some.App", argv:["electron"]},
    {class:"some.App", cmd:"'electron'"},
    {argv:["myapp"], cwd:$dir}]}]' |
  PATH=$tmp/pbin:/usr/bin:/bin XDG_STATE_HOME=$tmp/state HOME=$tmp/home XDG_DATA_HOME=$tmp/nodata XDG_DATA_DIRS=$tmp/nodata "$src/ws-room" preview -)
eq "preview: a stand-in is shown with the saved command" "$(jq -r '.[0].apps[0] | "\(.run)|\(.saved)"' <<<"$pv2")" "folio $tmp/pvdir|$tmp/later/caja --payload 'a b'"
eq "preview: a folder that isn't there is shown as saved" "$(jq -r '.[0].apps[1] | "\(.cwd)|\(.savedCwd)"' <<<"$pv2")" "$tmp/home|$tmp/later-dir"
eq "preview: saved words are quoted one by one" "$(jq -r '.[0].apps[2] | "\(.run)|\(.saved)"' <<<"$pv2")" "|myapp 5 \$'x\\ny' ''"
eq "preview: an old shell string is given as it is" "$(jq -r '.[0].apps[3].saved' <<<"$pv2")" 'myapp "two words"'
eq "preview: a bare runtime names the app it goes through" "$(jq -r '[.[0].apps[4,5].via] | join(",")' <<<"$pv2")" "some.App,some.App"
eq "preview: nothing more to show when it runs as saved" "$(jq -c '.[0].apps[6] | [.run == .saved, .cwd == .savedCwd, .via]' <<<"$pv2")" '[true,true,""]'
# ... and it is what runs once this computer has it: same data, new answer.
mkdir -p "$tmp/later" "$tmp/later-dir"; printf '#!/bin/sh\n' >"$tmp/later/caja"; chmod +x "$tmp/later/caja"
pv3=$(jq -cn --arg gone "$tmp/later/caja" --arg nodir "$tmp/later-dir" --arg dir "$tmp/pvdir" '[{apps:[
    {class:"x", argv:[$gone, "--payload", "a b"], cwd:$dir}, {argv:["myapp", "setup"], cwd:$nodir}]}]' |
  PATH=$tmp/pbin:/usr/bin:/bin XDG_STATE_HOME=$tmp/state HOME=$tmp/home "$src/ws-room" preview -)
eq "preview: what was shown as saved is what runs later" "$(jq -r '.[0].apps | "\(.[0].run)|\(.[1].cwd)"' <<<"$pv3")" "$(jq -r '.[0].apps | "\(.[0].saved)|\(.[1].savedCwd)"' <<<"$pv2")"
eq "preview: an old shell-string room is split, not run" "$(jq -r '.[0].apps[2].run' <<<"$pv")" "myapp 'two words'"
# The same words a launch would use (check prints launch's own argv).
ck=$(jq -cn '[{argv:["myapp","--title=a b"]}]' | PATH=$tmp/pbin:$PATH XDG_STATE_HOME=$tmp/state HOME=$tmp/home "$src/ws-room" check -)
eq "preview: same words as the launch" "$(eval "printf '%s|' $ck")" "$(eval "printf '%s|' $(jq -r '.[0].apps[0].run' <<<"$pv" | cut -d' ' -f1-3 | sed "s/ x*\$//")")"

echo "ws-room check"
check() { printf '%s\n' "$1" | "$src/ws-room" check -; }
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
#   meddle             the first reload is refused, and meanwhile another
#                      program has edited input.lua and bindings.lua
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
      meddle) [[ -e $HUD_STUB_CFG/.reloaded ]] || { : >"$HUD_STUB_CFG/.reloaded"
                echo '-- outside edit during setup' >>"$hypr/input.lua"; echo '-- outside edit during setup' >>"$hypr/bindings.lua"
                echo refused; exit 1; } ;;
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
    # An old README snippet in bindings.lua binds the card keys by itself.
    grep -q '"Switch to card " .. n' "$view/bindings.lua" 2>/dev/null && out='[{"description":"Switch to card 1"}]'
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
{ head -n 1 "$cfg/hypr/hud_workspaces.lua"; echo '-- something rewrote the rest'; } >"$tmp/gen.changed"
cp "$tmp/gen.changed" "$cfg/hypr/hud_workspaces.lua"
eq "detects a changed file"       "$(st .ok)" false
setup reapply --quiet
eq "reapply restores it"          "$(st .ok)/$(st .active)" true/true
setup remove --quiet
diff -q "$tmp/orig/hyprland.lua" "$cfg/hypr/hyprland.lua" >/dev/null && ok "remove: hyprland.lua as before" || bad "remove: hyprland.lua as before" "$(diff "$tmp/orig/hyprland.lua" "$cfg/hypr/hyprland.lua")"
diff -q "$tmp/orig/input.lua" "$cfg/hypr/input.lua" >/dev/null && ok "remove: input.lua as before" || bad "remove: input.lua as before" "$(diff "$tmp/orig/input.lua" "$cfg/hypr/input.lua")"
[[ -e $cfg/hypr/hud_workspaces.lua || -e $cfg/omarchy/hooks/post-update.d/hud-workspaces.hook ]] &&
  bad "remove: files gone" || ok "remove: files gone"
# The block an earlier README asked people to paste, exactly as published,
# is taken out; the lines around it stay.
cat >>"$cfg/hypr/bindings.lua" <<'EOF'
local hud_ws_step = os.getenv("HOME") .. "/.config/omarchy/plugins/swordfish.workspaces/ws-step"
for n = 1, 10 do
  local key = "code:" .. tostring(n + 9)
  hl.unbind("SUPER + " .. key)
  hl.unbind("SUPER + SHIFT + " .. key)
  hl.unbind("SUPER + SHIFT + ALT + " .. key)
  o.bind("SUPER + " .. key, "Switch to card " .. n, hud_ws_step .. " slot " .. n)
  o.bind("SUPER + SHIFT + " .. key, "Move window to card " .. n, hud_ws_step .. " move " .. n)
  o.bind("SUPER + SHIFT + ALT + " .. key, "Move window silently to card " .. n, hud_ws_step .. " move-silent " .. n)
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
[[ $msg == *"need a look"*"your copy: $bk/hud_workspaces.lua."* ]] && ok "drop: failed restore names the file and its copy" || bad "drop: failed restore names the file and its copy" "$msg"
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
# The published block with a line of the user's own inside it is theirs:
# nothing of it is removed, and the install stops with the reason.
{ echo 'before_it()'; sed 's/^  hl.unbind("SUPER + " .. key)$/&\n  my_own_line_inside()/' <<'EOF'
local hud_ws_step = os.getenv("HOME") .. "/.config/omarchy/plugins/swordfish.workspaces/ws-step"
for n = 1, 10 do
  local key = "code:" .. tostring(n + 9)
  hl.unbind("SUPER + " .. key)
  hl.unbind("SUPER + SHIFT + " .. key)
  hl.unbind("SUPER + SHIFT + ALT + " .. key)
  o.bind("SUPER + " .. key, "Switch to card " .. n, hud_ws_step .. " slot " .. n)
  o.bind("SUPER + SHIFT + " .. key, "Move window to card " .. n, hud_ws_step .. " move " .. n)
  o.bind("SUPER + SHIFT + ALT + " .. key, "Move window silently to card " .. n, hud_ws_step .. " move-silent " .. n)
end
EOF
echo 'after_it()'; } >>"$cfg/hypr/bindings.lua"
mark
msg=$(setup install --quiet 2>&1); rc=$?
[[ $rc == 1 && $msg == *"changed since"*"left alone"*"restored and checked"* ]] && unchanged && ok "a changed old snippet stops the install, nothing of it removed" || bad "a changed old snippet stops the install, nothing of it removed" "$rc $msg"
# Remove is never blocked by it, and still doesn't touch it.
setup install --quiet 2>/dev/null
cp "$tmp/bindings-good.lua" "$cfg/hypr/bindings.lua"; setup install --quiet
{ echo 'before_it()'; sed 's/^  hl.unbind("SUPER + " .. key)$/&\n  my_own_line_inside()/' <<'EOF'
local hud_ws_step = os.getenv("HOME") .. "/.config/omarchy/plugins/swordfish.workspaces/ws-step"
for n = 1, 10 do
  local key = "code:" .. tostring(n + 9)
  hl.unbind("SUPER + " .. key)
  hl.unbind("SUPER + SHIFT + " .. key)
  hl.unbind("SUPER + SHIFT + ALT + " .. key)
  o.bind("SUPER + " .. key, "Switch to card " .. n, hud_ws_step .. " slot " .. n)
  o.bind("SUPER + SHIFT + " .. key, "Move window to card " .. n, hud_ws_step .. " move " .. n)
  o.bind("SUPER + SHIFT + ALT + " .. key, "Move window silently to card " .. n, hud_ws_step .. " move-silent " .. n)
end
EOF
echo 'after_it()'; } >>"$cfg/hypr/bindings.lua"
cp "$cfg/hypr/bindings.lua" "$tmp/bindings-edited.lua"
msg=$(setup remove 2>&1); rc=$?
[[ $rc == 0 && $msg == *"Left alone"* && $msg == *"stays bound by the lines left in"* ]] && cmp -s "$tmp/bindings-edited.lua" "$cfg/hypr/bindings.lua" && [[ ! -e $cfg/hypr/hud_workspaces.lua ]] && ok "remove: a changed old snippet is left alone, and said so" || bad "remove: a changed old snippet is left alone, and said so" "$rc $msg"
cp "$tmp/bindings-good.lua" "$cfg/hypr/bindings.lua"
# The swipe and drop blocks in input.lua: exact ones go, your own use of
# ws_step keeps the line it needs.
cp "$cfg/hypr/input.lua" "$tmp/input-clean.lua"
cat >>"$cfg/hypr/input.lua" <<'EOF'
local ws_step = os.getenv("HOME") .. "/.config/omarchy/plugins/swordfish.workspaces/ws-step"
hl.gesture({ fingers = 3, direction = "left", action = function() hl.exec_cmd(ws_step .. " swipe left") end })
hl.gesture({ fingers = 3, direction = "right", action = function() hl.exec_cmd(ws_step .. " swipe right") end })
my_own_input_line()
EOF
setup install --quiet
eq "published swipe block removed" "$?/$(grep -c 'swipe left' "$cfg/hypr/input.lua")/$(grep -c 'local ws_step' "$cfg/hypr/input.lua")/$(grep -c 'my_own_input_line' "$cfg/hypr/input.lua")" 0/0/0/1
cat >>"$cfg/hypr/input.lua" <<'EOF'
local ws_step = os.getenv("HOME") .. "/.config/omarchy/plugins/swordfish.workspaces/ws-step"
hl.gesture({ fingers = 3, direction = "left", action = function() hl.exec_cmd(ws_step .. " swipe left") end })
hl.gesture({ fingers = 3, direction = "right", action = function() hl.exec_cmd(ws_step .. " swipe right") end })
o.bind("SUPER + ALT + RIGHT", "Next card", ws_step .. " next")
EOF
setup install --quiet
eq "swipe block removed, the line your own bind needs kept" "$?/$(grep -c 'swipe left' "$cfg/hypr/input.lua")/$(grep -c 'local ws_step' "$cfg/hypr/input.lua")/$(grep -c 'Next card' "$cfg/hypr/input.lua")" 0/0/1/1
setup remove --quiet; cp "$tmp/orig/input.lua" "$cfg/hypr/input.lua"; setup install --quiet

echo "ws-setup: only what it wrote itself"
# A stock swipe line someone commented out by hand is not ws-setup's: it
# gets no markers, and remove does not switch it back on.
setup remove --quiet
cp "$cfg/hypr/input.lua" "$tmp/input-aside.lua"
sed -i 's/^hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })$/-- &/' "$cfg/hypr/input.lua"
grep -q '^-- hl.gesture({ fingers = 3, direction = "horizontal"' "$cfg/hypr/input.lua" && ok "test file has the swipe commented by hand" || bad "test file has the swipe commented by hand"
cp "$cfg/hypr/input.lua" "$tmp/input-hand.lua"
setup install --quiet; rc=$?
cmp -s "$tmp/input-hand.lua" "$cfg/hypr/input.lua" && eq "a hand-commented swipe line is not adopted" "$rc" 0 || bad "a hand-commented swipe line is not adopted" "$rc"
msg=$(setup remove 2>&1); rc=$?
cmp -s "$tmp/input-hand.lua" "$cfg/hypr/input.lua" && [[ $rc == 0 && $msg == *"not by ws-setup"* ]] && ok "remove leaves it commented, and says so" || bad "remove leaves it commented, and says so" "$rc $msg"
cp "$tmp/input-aside.lua" "$cfg/hypr/input.lua"
# A file of the user's that only looks like one of ws-setup's temporary
# files is not deleted on the way back.
setup install --quiet
echo mine >"$cfg/hypr/input.lua.hud.backup"; echo mine >"$cfg/hypr/input.lua.hud.abcdef"
mark
HUD_STUB_MODE=reload-fails setup remove --quiet 2>/dev/null
[[ -f $cfg/hypr/input.lua.hud.backup && -f $cfg/hypr/input.lua.hud.abcdef ]] && ok "rollback deletes only its own temporary files" || bad "rollback deletes only its own temporary files"
rm -f "$cfg/hypr/input.lua.hud.backup" "$cfg/hypr/input.lua.hud.abcdef"
# The hook: one that was edited is neither replaced nor deleted.
hookf=$cfg/omarchy/hooks/post-update.d/hud-workspaces.hook
setup install --quiet --auto-reapply
echo '# my own line' >>"$hookf"; cp "$hookf" "$tmp/hook-edited"
msg=$(setup install 2>&1); rc=$?
cmp -s "$tmp/hook-edited" "$hookf" && [[ $rc == 0 && $msg == *"was edited"* ]] && ok "an edited hook is not replaced" || bad "an edited hook is not replaced" "$rc $msg"
msg=$(setup remove 2>&1); rc=$?
cmp -s "$tmp/hook-edited" "$hookf" && [[ $rc == 0 && $msg == *"left in place"* ]] && ok "an edited hook is not deleted" || bad "an edited hook is not deleted" "$rc $msg"
rm -f "$hookf"
setup install --quiet

echo "ws-setup: what something else changed meanwhile is never written over"
# A file that is swapped for a link during the run is not this run's any
# more: nothing is written through the link, on the way in or back.
cat >"$tmp/awkbin-link" <<'STUB'
#!/usr/bin/env bash
for a; do last=$a; done
case $last in */hypr/hyprland.lua)
  if [[ ! -L $last ]]; then cp "$last" "$HUD_ELSEWHERE"; echo '-- kept elsewhere' >>"$HUD_ELSEWHERE"; cat "$last" >"$last.read"; ln -sf "$HUD_ELSEWHERE" "$last"; exec /usr/bin/awk "${@:1:$#-1}" "$last.read"; fi ;;
esac
exec /usr/bin/awk "$@"
STUB
mkdir -p "$tmp/awkbin2"; cp "$tmp/awkbin-link" "$tmp/awkbin2/awk"; chmod +x "$tmp/awkbin2/awk"
mark
msg=$(XDG_CONFIG_HOME=$cfg XDG_RUNTIME_DIR=$tmp/run HOME=$tmp/home HUD_STUB_CFG=$cfg HUD_STUB_REF=$tmp/ref HUD_ELSEWHERE=$tmp/elsewhere.lua PATH=$tmp/awkbin2:$tmp/sbin:$PATH "$src/ws-setup" remove --quiet 2>&1); rc=$?
eq "a file swapped for a link stops the run" "$rc" 4
grep -q 'kept elsewhere' "$tmp/elsewhere.lua" && grep -qF 'managed by ws-setup' "$tmp/elsewhere.lua" && ok "nothing is written through the new link" || bad "nothing is written through the new link" "$msg"
[[ $msg == *"different file than when the run began"* ]] && ok "it says the file is a different one now" || bad "it says the file is a different one now" "$msg"
rm -f "$cfg/hypr/hyprland.lua" "$cfg/hypr/hyprland.lua.read"; cp "$tmp/ref/hyprland.lua" "$cfg/hypr/hyprland.lua"
# Another program edits a file between the snapshot and the edit (a
# stand-in awk appends a line to the file it is about to read).
mkdir -p "$tmp/awkbin"
cat >"$tmp/awkbin/awk" <<'STUB'
#!/usr/bin/env bash
for a; do last=$a; done
case $last in */hypr/hyprland.lua) echo '-- edited by another program meanwhile' >>"$last" ;; esac
exec /usr/bin/awk "$@"
STUB
chmod +x "$tmp/awkbin/awk"
mark
msg=$(XDG_CONFIG_HOME=$cfg XDG_RUNTIME_DIR=$tmp/run HOME=$tmp/home HUD_STUB_CFG=$cfg HUD_STUB_REF=$tmp/ref PATH=$tmp/awkbin:$tmp/sbin:$PATH "$src/ws-setup" remove --quiet 2>&1); rc=$?
eq "an edit from outside before the write stops the run" "$rc" 4
[[ $msg == *"changed by something else"* ]] && ok "it says which file was changed by something else" || bad "it says which file was changed by something else" "$msg"
grep -q 'edited by another program meanwhile' "$cfg/hypr/hyprland.lua" && grep -qF 'managed by ws-setup' "$cfg/hypr/hyprland.lua" &&
  ok "the outside edit is kept, the file not written over" || bad "the outside edit is kept, the file not written over"
cmp -s "$tmp/ref/input.lua" "$cfg/hypr/input.lua" && [[ -f $cfg/hypr/hud_workspaces.lua ]] && ok "everything else is back as it was" || bad "everything else is back as it was"
sed -i '/edited by another program meanwhile/d' "$cfg/hypr/hyprland.lua"
# Another program edits files after ws-setup wrote them, and the run then
# fails: the way back must not write over those edits either.
mark
msg=$(HUD_STUB_MODE=meddle setup remove --quiet 2>&1); rc=$?
eq "rollback with outside edits is not called restored" "$rc" 4
grep -q 'outside edit during setup' "$cfg/hypr/input.lua" && grep -q 'outside edit during setup' "$cfg/hypr/bindings.lua" &&
  ok "rollback keeps what something else wrote" || bad "rollback keeps what something else wrote"
[[ $msg == *"input.lua (changed by something else"* && $msg == *"bindings.lua (changed by something else"* && $msg == *"your copy from before"* ]] &&
  ok "rollback names those files and their copies" || bad "rollback names those files and their copies" "$msg"
cmp -s "$tmp/ref/hyprland.lua" "$cfg/hypr/hyprland.lua" && cmp -s "$tmp/ref/hud_workspaces.lua" "$cfg/hypr/hud_workspaces.lua" &&
  ok "rollback still puts back what only ws-setup changed" || bad "rollback still puts back what only ws-setup changed"
cp "$tmp/ref/input.lua" "$cfg/hypr/input.lua"; cp "$tmp/ref/bindings.lua" "$cfg/hypr/bindings.lua"
setup install --quiet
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
# Remove never deletes through a link: the link and the file a dotfiles
# setup keeps behind it both stay, and the run says so.
cp "$tmp/dotfiles-gen.lua" "$tmp/dotfiles-gen.before"
out=$(setup remove 2>&1); rc=$?
eq "remove: a linked generated file is not followed" "$rc/$(st .installed)/$(st .active)" 0/false/true
[[ -L $cfg/hypr/hud_workspaces.lua ]] && cmp -s "$tmp/dotfiles-gen.lua" "$tmp/dotfiles-gen.before" &&
  ok "remove: the link and the file behind it both stay" || bad "remove: the link and the file behind it both stay"
[[ $out == *"is a link, so neither it nor what it points at was deleted"* ]] && ok "remove: says the link was left alone" || bad "remove: says the link was left alone" "$out"
grep -qF 'require, "hypr.hud_workspaces"' "$cfg/hypr/hyprland.lua" && bad "remove: nothing loads the file that stayed" || ok "remove: nothing loads the file that stayed"
# A link that points nowhere, or at a folder, can't stop the way out.
setup install --quiet; rm -f "$cfg/hypr/hud_workspaces.lua"; cp "$tmp/dotfiles-gen.lua" "$tmp/gen.keep"
ln -s "$tmp/no/such/place.lua" "$cfg/hypr/hud_workspaces.lua"
setup remove --quiet >/dev/null 2>&1
eq "remove: a link that points nowhere doesn't block it" "$?/$(grep -c 'managed by ws-setup' "$cfg/hypr/hyprland.lua")/$([[ -L $cfg/hypr/hud_workspaces.lua ]] && echo link)" 0/0/link
rm -f "$cfg/hypr/hud_workspaces.lua"; mkdir "$tmp/a-folder"; ln -s "$tmp/a-folder" "$cfg/hypr/hud_workspaces.lua"
cp "$tmp/orig/hyprland.lua" "$tmp/main.before"; printf '\n%s\npcall(require, "hypr.hud_workspaces")\n%s\n' '-- >>> HUD Workspaces (managed by ws-setup) >>>' '-- <<< HUD Workspaces <<<' >>"$cfg/hypr/hyprland.lua"
setup remove --quiet >/dev/null 2>&1
eq "remove: a link to a folder doesn't block it" "$?/$(grep -c 'managed by ws-setup' "$cfg/hypr/hyprland.lua")/$([[ -L $cfg/hypr/hud_workspaces.lua && -d $tmp/a-folder ]] && echo kept)" 0/0/kept
rm -f "$cfg/hypr/hud_workspaces.lua"; cp "$tmp/gen.keep" "$tmp/dotfiles-gen.lua"; ln -s "$tmp/dotfiles-gen.lua" "$cfg/hypr/hud_workspaces.lua"
# The whole Hyprland folder kept elsewhere and linked: nothing is deleted
# from it either.
rm -f "$cfg/hypr/hud_workspaces.lua"
setup install --quiet
mv "$cfg/hypr" "$tmp/dot-hypr"; ln -s "$tmp/dot-hypr" "$cfg/hypr"
out=$(setup remove 2>&1); rc=$?
[[ -f $tmp/dot-hypr/hud_workspaces.lua || -L $tmp/dot-hypr/hud_workspaces.lua ]] && eq "remove: nothing is deleted from a linked Hyprland folder" "$rc/$(st .installed)" 0/false ||
  bad "remove: nothing is deleted from a linked Hyprland folder" "$rc $out"
[[ $out == *"is in a folder reached through a link"* ]] && ok "remove: says what it left in the linked folder" || bad "remove: says what it left in the linked folder" "$out"
rm -f "$cfg/hypr"; mv "$tmp/dot-hypr" "$cfg/hypr"
# The same with a link further up (the whole config folder kept elsewhere).
setup install --quiet
mv "$cfg" "$tmp/dot-cfg"; ln -s "$tmp/dot-cfg" "$cfg"
out=$(setup remove 2>&1); rc=$?
[[ -f $tmp/dot-cfg/hypr/hud_workspaces.lua && $out == *"is in a folder reached through a link"* ]] && eq "remove: nothing is deleted below a linked config folder" "$rc/$(st .installed)" 0/false ||
  bad "remove: nothing is deleted below a linked config folder" "$rc $out"
rm -f "$cfg"; mv "$tmp/dot-cfg" "$cfg"
# A generated file that can't be read doesn't block the way out either.
setup install --quiet; chmod 000 "$cfg/hypr/hud_workspaces.lua"
setup remove --quiet >/dev/null 2>&1
eq "remove: an unreadable generated file doesn't block it" "$?/$(grep -c 'managed by ws-setup' "$cfg/hypr/hyprland.lua")/$([[ -e $cfg/hypr/hud_workspaces.lua ]] && echo kept)" 0/0/kept
chmod 644 "$cfg/hypr/hud_workspaces.lua"
rm -f "$cfg/hypr/hud_workspaces.lua"; cp "$tmp/gen.keep" "$tmp/dotfiles-gen.lua"; ln -s "$tmp/dotfiles-gen.lua" "$cfg/hypr/hud_workspaces.lua"
# The remembered options are never written through a link.
echo 'my notes' >"$tmp/notes.txt"; rm -f "$cfg/omarchy/hud-workspaces/setup.json"; ln -s "$tmp/notes.txt" "$cfg/omarchy/hud-workspaces/setup.json"
setup install --quiet >/dev/null 2>&1
eq "setup.json: not written through a link (the run says so)" "$?/$(cat "$tmp/notes.txt")" "5/my notes"
rm -f "$cfg/omarchy/hud-workspaces/setup.json"
# Nothing ws-setup prints goes missing or gains noise when the caller
# ignores SIGPIPE (a service does).
eq "status: no noise with SIGPIPE ignored" "$( (trap '' PIPE; setup status 2>&1 >/dev/null) )" ""
setup remove --quiet >/dev/null 2>&1
# Install writes through the link (it stays a link) while what is behind
# it is ws-setup's; something else behind it is not replaced.
setup install --quiet
[[ -L $cfg/hypr/hud_workspaces.lua ]] && eq "install: writes through a link to its own file" "$?/$(st .ok)" 0/true || bad "install: writes through a link to its own file"
setup remove --quiet
printf '%s\n' '-- my own notes, kept in dotfiles' 'local mine = true' >"$tmp/dotfiles-gen.lua"
cp "$tmp/dotfiles-gen.lua" "$tmp/dotfiles-gen.before"
mark; n0=$(ls -1 "$bk" | wc -l)
out=$(setup install 2>&1); rc=$?
unchanged && cmp -s "$tmp/dotfiles-gen.lua" "$tmp/dotfiles-gen.before" && eq "install: a file behind the link that isn't ws-setup's is not replaced" "$rc/$(st .installed)" 1/false ||
  bad "install: a file behind the link that isn't ws-setup's is not replaced" "$rc $out"
eq "install: that refusal leaves no copies behind" "$(ls -1 "$bk" | wc -l)" "$n0"
rm -f "$cfg/hypr/hud_workspaces.lua"
# The same for a plain file of that name.
cp "$tmp/dotfiles-gen.before" "$cfg/hypr/hud_workspaces.lua"
mark
out=$(setup install 2>&1); rc=$?
unchanged && eq "install: a file of that name that isn't ws-setup's is not replaced" "$rc" 1 || bad "install: a file of that name that isn't ws-setup's is not replaced" "$rc $out"
[[ $out == *"Move it away and try again. Nothing changed."* ]] && ok "install: says why and what to do" || bad "install: says why and what to do" "$out"
# An empty file holds nothing to lose.
: >"$cfg/hypr/hud_workspaces.lua"
setup install --quiet
eq "install: an empty file of that name is filled" "$?/$(st .ok)" 0/true
# Window drop is written the same way: not over something else.
cp "$cfg/hypr/hud_workspaces.lua" "$tmp/gen.ours"; cp "$tmp/dotfiles-gen.before" "$cfg/hypr/hud_workspaces.lua"
mark
setup drop off --quiet 2>/dev/null; rc=$?
unchanged && eq "drop: a file that isn't ws-setup's is not replaced" "$rc" 1 || bad "drop: a file that isn't ws-setup's is not replaced" "$rc"
# Remove deletes the generated file only as ws-setup wrote it: an edited
# one stays (and nothing loads it).
cp "$tmp/gen.changed" "$cfg/hypr/hud_workspaces.lua"
out=$(setup remove 2>&1); rc=$?
cmp -s "$tmp/gen.changed" "$cfg/hypr/hud_workspaces.lua" && eq "remove: an edited generated file is not deleted" "$rc/$(st .installed)" 0/false ||
  bad "remove: an edited generated file is not deleted" "$rc $out"
[[ $out == *"so it was not deleted. A later Install would replace it, keeping a copy in"* ]] && ok "remove: says the edited file was left alone" || bad "remove: says the edited file was left alone" "$out"
# The post-update hook: a link is never replaced or deleted.
setup install --quiet
hookf=$cfg/omarchy/hooks/post-update.d/hud-workspaces.hook
mkdir -p "${hookf%/*}"; echo '#!/bin/sh' >"$tmp/my-hook"; ln -sf "$tmp/my-hook" "$hookf"
setup install --auto-reapply --quiet >/dev/null 2>&1
[[ -L $hookf && $(cat "$tmp/my-hook") == '#!/bin/sh' ]] && ok "hook: a link is not written through" || bad "hook: a link is not written through"
setup remove --quiet >/dev/null 2>&1
[[ -L $hookf && $(cat "$tmp/my-hook") == '#!/bin/sh' ]] && ok "hook: a link is not deleted" || bad "hook: a link is not deleted"
rm -f "$hookf"
[[ -e $cfg/hypr/hud_workspaces.lua ]] && bad "remove: its own file, as written, is deleted" || ok "remove: its own file, as written, is deleted"
grep -q 'rm -f -- "\${target:?}"' "$src/ws-setup" && bad "ws-setup: remove deletes nothing behind a link" || ok "ws-setup: remove deletes nothing behind a link"
setup install --quiet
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
fcheck() { printf '%s\n' "$1" | PATH=$tmp/fmbin:$PATH XDG_DATA_HOME=$tmp/data "$src/ws-room" check -; }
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
deck() { printf '%s\n' "$1" | PATH=$tmp/bin:$PATH "$src/ws-room" launch-deck - 2>/dev/null | tail -1; }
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
echo '{"rooms":[{"name":"A","apps":[]}],"profiles":"[{\"name\":\"P\",\"rooms\":[]}]","wrapSwipe":"yes","evil":1,"transitionDuration":600,"overflow":"shrink","stackAfter":"2","stackView":"grid","autoSave":"no"}' >"$tmp/imp.json"
ws_settings import "$tmp/imp.json" >/dev/null
e=$(jq -c '.bar.layout.left[0]' "$scfg/omarchy/shell.json")
eq "import: rooms stored as text"   "$(jq -r '.rooms | type' <<<"$e")" string
eq "import: profiles kept"          "$(jq -r '.profiles | fromjson | .[0].name' <<<"$e")" P
eq "import: wrong type dropped"     "$(jq -r 'has("wrapSwipe")' <<<"$e")" false
eq "import: unknown key dropped"    "$(jq -r 'has("evil")' <<<"$e")" false
eq "import: number kept"            "$(jq -r '.transitionDuration' <<<"$e")" 600
eq "import: overflow kept"          "$(jq -r '.overflow' <<<"$e")" shrink
eq "import: stackAfter as text dropped" "$(jq -r 'has("stackAfter")' <<<"$e")" false
eq "import: stackView kept"        "$(jq -r '.stackView' <<<"$e")" grid
eq "import: autoSave as text dropped" "$(jq -r 'has("autoSave")' <<<"$e")" false
eq "import: other keys kept"        "$(jq -r '.order' <<<"$e")" "[1,2]"
# An import names the programs its rooms would start.
echo '{"rooms":[{"name":"R","apps":[{"class":"x","argv":["bash","-c","echo hi"]},{"class":"foot","argv":["/usr/bin/foot"]}]}],"profiles":[{"name":"Q","rooms":[{"name":"r","apps":[{"argv":["firefox"]}]}]}]}' >"$tmp/imp2.json"
out=$(ws_settings import "$tmp/imp2.json")
[[ $out == *"show every command and ask before they first run"* ]] && ok "import: says its rooms ask first" || bad "import: says its rooms ask first" "$out"
# Every room and profile from a file is marked, whatever the file claims.
echo '{"rooms":"[{\"name\":\"S\",\"imported\":false,\"apps\":[{\"argv\":[\"foot\"]}]},7]","profiles":[{"name":"Q","imported":false,"rooms":[{"name":"r","imported":false,"apps":[]}]}]}' >"$tmp/imp3.json"
ws_settings import "$tmp/imp3.json" >/dev/null
e=$(jq -c '.bar.layout.left[0]' "$scfg/omarchy/shell.json")
eq "import: every room is marked imported" "$(jq -r '.rooms | fromjson | map(.imported) | @json' <<<"$e")" '[true]'
eq "import: profiles and their rooms are marked" "$(jq -r '.profiles | fromjson | [.[0].imported, .[0].rooms[0].imported] | @json' <<<"$e")" '[true,true]'
echo '{"rooms":"not a list","profiles":{"a":1},"overflow":"shrink"}' >"$tmp/imp4.json"
ws_settings import "$tmp/imp4.json" >/dev/null
eq "import: rooms that can't be read as a list are left out" "$(jq -r '.bar.layout.left[0].rooms | fromjson | map(.name) | @json' "$scfg/omarchy/shell.json")" '["S"]'
ws_settings import "$tmp/imp2.json" >/dev/null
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
grep -q '\[\[ \$target =~ \^\[1-9\]\[0-9\]?\$ \]\]' "$src/ws-step" && ok "ws-step goto takes 1-99 only" || bad "ws-step goto takes 1-99 only"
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
eq "import: says how many"          "$(ws_settings import "$tmp/imp2.json")" "Imported 2 settings. Undo puts back what you had."
eq "import: status offers undo"     "$(ws_settings status | jq -r .undo)" true
# The copy for Undo says which change it belongs to, and holds what was there.
ufile=$scfg/omarchy/hud-workspaces/backups/before-import.json
eq "undo copy: belongs to this import (checksum of what was applied)" "$(jq -r '.for' "$ufile")" "$(jq -c '.labels |= tojson' "$tmp/imp2.json" | sha256sum | cut -d' ' -f1)"
eq "undo copy: holds what was there before" "$(jq -cS '.settings' "$ufile")" "$(jq -cS 'del(.id, .lastBoot, .fitReserve)' <<<"$before")"
eq "undo: says how many"            "$(ws_settings undo | grep -c '^Put back [0-9]* settings\.$')" 1
eq "undo: entry exactly as before"  "$(entry_now)" "$before"
ws_settings undo >/dev/null
eq "undo twice: the import again"   "$(jq -r '.bar.layout.left[0].activeStyle' "$scfg/omarchy/shell.json")" outline
ws_settings undo >/dev/null
# The copy for Undo can't be committed: nothing is replaced, and nothing
# is said about Undo.
mv "$ufile" "$tmp/undo-aside.json"; mkdir "$ufile"; : >"$ufile/x"
msg=$(ws_settings import "$tmp/imp2.json" 2>&1); rc=$?
eq "import: no undo copy, nothing replaced" "$rc/$(entry_now)" "1/$before"
[[ $msg == *"nothing was changed"* && $msg != *"Undo"* ]] && ok "import: says nothing was changed, promises no undo" || bad "import: says nothing was changed, promises no undo" "$msg"
eq "import: status offers no undo then" "$(ws_settings status | jq -r .undo)" false
rm -f "$ufile/x"; rmdir "$ufile"; mv "$tmp/undo-aside.json" "$ufile"
# The settings can't be written after the copy was committed: the copy
# that was there before is the one that counts again.
cp "$ufile" "$tmp/undo-before.json"
chmod 500 "$scfg/omarchy"
msg=$(ws_settings import "$tmp/imp2.json" 2>&1); rc=$?
chmod 700 "$scfg/omarchy"
eq "import: failed write changes nothing" "$rc/$(entry_now)" "1/$before"
cmp -s "$tmp/undo-before.json" "$ufile" && ok "import: failed write puts the earlier undo copy back" || bad "import: failed write puts the earlier undo copy back"
[[ -z $(find "$scfg/omarchy/hud-workspaces/backups" "$scfg/omarchy" -maxdepth 1 -name '.*' -type f ! -name .lock) ]] && ok "import: no temporary file left" || bad "import: no temporary file left"
# Undo puts back exactly what the copy holds: values the import filter
# would not take (text where a switch is expected, a very long list) too.
set_entry() { jq --slurpfile e "$1" '.bar.layout.left[0] = ({id: "swordfish.workspaces"} + $e[0])' "$scfg/omarchy/shell.json" >"$tmp/shell.new" && cp "$tmp/shell.new" "$scfg/omarchy/shell.json"; }
cp "$scfg/omarchy/shell.json" "$tmp/shell-aside.json"; cp "$ufile" "$tmp/undo-aside2.json"
jq -cn '([range(0;18) | {name: "P\(.)", rooms: [range(0;8) | {name: "r", apps: [range(0;12) | {class: "c", argv: ["prog", ("x" * 250)], cwd: "/home/someone/somewhere"}]}]}] | tojson) as $big
  | {resetOnBoot: "false", swipeNatural: "false", transitionDuration: "700", profiles: $big, order: "[1,2]"}' >"$tmp/odd.json"
set_entry "$tmp/odd.json"
odd=$(entry_now)
(( $(jq -r '.profiles | length' <<<"$odd") > 262144 )) && ok "undo: the test entry holds a long list" || bad "undo: the test entry holds a long list"
echo '{"overflow":"shrink"}' >"$tmp/imp5.json"
ws_settings import "$tmp/imp5.json" >/dev/null
ws_settings undo >/dev/null
eq "undo: everything is back, word for word" "$?/$(entry_now | sha256sum)" "0/$(sha256sum <<<"$odd")"
msg=$(ws_settings undo 2>&1); ws_settings undo >/dev/null 2>&1
eq "undo: and again after a redo" "$(entry_now | sha256sum)" "$(sha256sum <<<"$odd")"
cp "$tmp/shell-aside.json" "$scfg/omarchy/shell.json"; cp "$tmp/undo-aside2.json" "$ufile"
# Nothing to undo when the copy holds what is there already.
jq -cn --argjson s "$(jq -c 'del(.id, .lastBoot, .fitReserve)' <<<"$before")" '{hudUndo: 1, for: "x", at: 0, settings: $s}' >"$ufile"
msg=$(ws_settings undo 2>&1); rc=$?
eq "undo: nothing to undo when nothing differs" "$rc/$(ws_settings status | jq -r .undo)/$(entry_now)" "1/false/$before"
cp "$tmp/undo-aside2.json" "$ufile"
# A file with no setting in it changes nothing, the undo copy included.
echo '{"evil":1,"wrapSwipe":"yes"}' >"$tmp/imp6.json"
msg=$(ws_settings import "$tmp/imp6.json" 2>&1); rc=$?
eq "import: a file without settings changes nothing" "$rc/$(entry_now)" "1/$before"
cmp -s "$tmp/undo-aside2.json" "$ufile" && ok "import: and leaves the undo copy alone" || bad "import: and leaves the undo copy alone"
# The icon folder from a file: a plain absolute path or ~/..., nothing else.
for bad_dir in 'vscode://host/x' 'relative/dir' '/a/../b' $'/tmp/a\nb'; do
  jq -cn --arg d "$bad_dir" '{iconDir: $d, overflow: "shrink"}' >"$tmp/imp7.json"
  ws_settings import "$tmp/imp7.json" >/dev/null
  eq "import: icon folder '${bad_dir:0:12}' is not taken" "$(jq -r '.bar.layout.left[0] | has("iconDir")' "$scfg/omarchy/shell.json")" false
  ws_settings undo >/dev/null
done
echo '{"iconDir":"~/Pictures/icons"}' >"$tmp/imp7.json"; ws_settings import "$tmp/imp7.json" >/dev/null
eq "import: a plain icon folder is taken" "$(jq -r '.bar.layout.left[0].iconDir' "$scfg/omarchy/shell.json")" '~/Pictures/icons'
ws_settings undo >/dev/null
eq "import: undo after those" "$(entry_now)" "$before"
cp "$tmp/undo-aside2.json" "$ufile"
# A run that was killed after its undo copy went in, before the settings:
# the next change puts the copy from before it back, and clears leftovers.
bdir0=$scfg/omarchy/hud-workspaces/backups; cp "$ufile" "$bdir0/.undo-prev.abcdef"
jq -cn --argjson s "$(jq -c 'del(.id, .lastBoot, .fitReserve)' <<<"$before")" '{hudUndo: 1, for: "killed", at: 0, settings: $s}' >"$ufile"
# Beside shell.json only the file that run wrote down is deleted, by its
# exact name: nothing there is deleted by pattern, a link is not followed
# and a name this script doesn't give is not taken from the list.
: >"$bdir0/.import.zzzzzz"; : >"$bdir0/.vals.zzzzzz"
: >"$scfg/omarchy/.hud-workspaces-shell.zzzzzz"     # the killed run's, written down
: >"$scfg/omarchy/.hud-workspaces-shell.yyyyyy"     # same kind of name, not written down
: >"$scfg/omarchy/.shell.json.zzzzzz"               # someone else's temporary file
echo keep >"$tmp/linked-away"; ln -s "$tmp/linked-away" "$scfg/omarchy/.hud-workspaces-shell.llllll"
echo mine >"$scfg/omarchy/notes.txt"
printf '%s\n' "$scfg/omarchy/.hud-workspaces-shell.zzzzzz" "$scfg/omarchy/.hud-workspaces-shell.llllll" \
  "$scfg/omarchy/notes.txt" "$scfg/omarchy/shell.json" "relative/.hud-workspaces-shell.aaaaaa" >"$bdir0/.outside"
echo '{"lastBoot":"abc"}' | ws_settings apply
cmp -s "$tmp/undo-aside2.json" "$ufile" && ok "killed run: the earlier undo copy is put back" || bad "killed run: the earlier undo copy is put back"
left=$(find "$bdir0" -maxdepth 1 -name '.*' -type f ! -name .lock)
[[ -z $left && ! -e $scfg/omarchy/.hud-workspaces-shell.zzzzzz ]] && ok "killed run: its leftovers are cleared" || bad "killed run: its leftovers are cleared" "$left"
[[ -e $scfg/omarchy/.shell.json.zzzzzz && -e $scfg/omarchy/.hud-workspaces-shell.yyyyyy ]] &&
  ok "killed run: files it didn't write down are not deleted" || bad "killed run: files it didn't write down are not deleted"
[[ -L $scfg/omarchy/.hud-workspaces-shell.llllll && $(cat "$tmp/linked-away") == keep ]] &&
  ok "killed run: a link on the list is not followed or deleted" || bad "killed run: a link on the list is not followed or deleted"
[[ $(cat "$scfg/omarchy/notes.txt") == mine && -s $scfg/omarchy/shell.json ]] &&
  ok "killed run: other names on the list are left alone" || bad "killed run: other names on the list are left alone"
eq "killed run: the apply itself still went through" "$(jq -r '.bar.layout.left[0].lastBoot' "$scfg/omarchy/shell.json")" abc
[[ -z $(find "$scfg/omarchy" -maxdepth 1 -name '.hud-workspaces-shell.??????' -newer "$bdir0/.lock" ! -name '*.yyyyyy' ! -name '*.llllll') && ! -e $bdir0/.outside ]] &&
  ok "a finished change leaves no temporary file or list behind" || bad "a finished change leaves no temporary file or list behind"
grep -qE 'rm -f[^|;&]*\$\{?(cfgdir|target)[^|;&]*\?\?\?' "$src/ws-settings" && bad "ws-settings: nothing beside shell.json is deleted by pattern" ||
  ok "ws-settings: nothing beside shell.json is deleted by pattern"
rm -f "$scfg/omarchy/.shell.json.zzzzzz" "$scfg/omarchy/.hud-workspaces-shell.yyyyyy" "$scfg/omarchy/.hud-workspaces-shell.llllll" "$scfg/omarchy/notes.txt"
# Export: readable by you only whatever was there before, and never
# through a link.
echo old >"$tmp/exp.json"; chmod 644 "$tmp/exp.json"
ws_settings export "$tmp/exp.json" >/dev/null
eq "export: private even over a file that wasn't" "$(stat -c %a "$tmp/exp.json")/$(jq -r 'type' "$tmp/exp.json")" 600/object
echo keep >"$tmp/exp-target"; ln -s "$tmp/exp-target" "$tmp/exp-link.json"
ws_settings export "$tmp/exp-link.json" >/dev/null 2>&1
eq "export: refuses to write through a link" "$?/$(cat "$tmp/exp-target")" 1/keep
eq "export: leaves no temporary file" "$(find "$tmp" -maxdepth 1 -name '.hud-export.*' | wc -l)" 0
# The daily backup replaces a link of its name instead of writing through it.
echo keep >"$tmp/daily-target"; ln -sf "$tmp/daily-target" "$bdir0/$(date +%F).json"
ws_settings backup
eq "backup: the daily copy is not written through a link" "$(cat "$tmp/daily-target")/$([[ -L $bdir0/$(date +%F).json ]] && echo link || echo file)" keep/file
# One change at a time: a second one waits for the first.
( flock 9; sleep 1 ) 9>>"$bdir0/.lock" &
sleep 0.2; t0=$(date +%s%N)
echo '{"lastBoot":"abc"}' | ws_settings apply; rc=$?
(( rc == 0 && ($(date +%s%N) - t0) / 1000000 >= 500 )) && ok "lock: a change waits for the one before it" || bad "lock: a change waits for the one before it" "$rc"
wait
# A copy kept by 1.21.1 (plain settings) can still be undone; a broken one can't.
cp "$ufile" "$tmp/undo-aside.json"
echo '{"activeStyle":"outline","order":"[1,2]"}' >"$ufile"
ws_settings undo >/dev/null
eq "undo: a copy from 1.21.1 still works" "$?/$(jq -r '.bar.layout.left[0].activeStyle' "$scfg/omarchy/shell.json")" 0/outline
ws_settings undo >/dev/null
eq "undo: and back again" "$(entry_now)" "$before"
echo '{"hudUndo":1,"for":"x","settings":"nope"}' >"$ufile"
msg=$(ws_settings undo 2>&1); rc=$?
eq "undo: an unreadable copy changes nothing" "$rc/$(entry_now)/$(ws_settings status | jq -r .undo)" "1/$before/false"
cp "$tmp/undo-aside.json" "$ufile"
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
# A restore of the widget's own backup marks nothing as imported.
eq "restore: own backups are not marked imported" "$(jq -r '.bar.layout.left[0].rooms | fromjson | map(has("imported")) | @json' "$scfg/omarchy/shell.json")" '[false]'
# Commands confirmed on this computer: a record of its own, not a setting.
seen=$tmp/state/hud-workspaces/confirmed.json
rm -f -- "$seen"
eq "confirmed: nothing on record at first" "$(ws_settings confirmed)" '{"confirmed":[]}'
apps_a='[{"argv":["foot"],"cwd":"/tmp"}]' apps_b='[{"argv":["x"]}]'
jq -cn --arg a "$apps_a" --arg b "$apps_b" '[$a, $b, "not json", "{\"a\":1}", "7"]' | ws_settings confirm
eq "confirm: some left out is said (exit 3)" "$?" 3
eq "confirm: only texts that are a list of apps" "$(ws_settings confirmed | jq -c '.confirmed | sort')" "$(jq -cn --arg a "$apps_a" --arg b "$apps_b" '[$a, $b] | sort')"
eq "confirm: the record is private"   "$(stat -c %a "$seen")" 600
jq -cn --arg a "$apps_a" '[$a]' | ws_settings confirm
eq "confirm: all recorded, exit 0"    "$?" 0
eq "confirm: nothing twice"           "$(ws_settings confirmed | jq '.confirmed | length')" 2
eq "confirm: recorded again means newest" "$(ws_settings confirmed | jq -r '.confirmed[-1]')" "$apps_a"
before=$(sha256sum <"$seen")
echo '{"commands":["[]"]}' | ws_settings confirm 2>/dev/null
eq "confirm: not a list, exit 1"      "$?" 1
echo '["nope", 3]' | ws_settings confirm 2>/dev/null
eq "confirm: not texts, exit 1"       "$?" 1
echo '["nope"]' | ws_settings confirm 2>/dev/null
eq "confirm: nothing usable, exit 1"  "$?" 1
printf '' | ws_settings confirm 2>/dev/null
eq "confirm: nothing given, exit 1"   "$?" 1
eq "confirm: a refused one changes nothing" "$(sha256sum <"$seen")" "$before"
jq -cn '[range(0; 450) | [{argv: ["app", tostring]}] | tojson]' | ws_settings confirm
eq "confirm: the newest 400 are kept" "$(ws_settings confirmed | jq -c '[(.confirmed | length), (.confirmed[-1] | fromjson | .[0].argv[1]), (.confirmed | index("[{\"argv\":[\"app\",\"49\"]}]"))]')" '[400,"449",null]'
eq "confirm: no temporary file left"  "$(ls -A "$tmp/state/hud-workspaces" | grep -c '^\.confirm')" 0
# A record that can't be read is set aside and said so, never quietly
# written over; a folder at its place is not written into.
echo '{"hudConfirmed":2,"commands":["[{\"argv\":[\"old\"]}]"]}' >"$seen"
jq -cn --arg a "$apps_a" '[$a]' | ws_settings confirm
eq "confirm: an unreadable record is set aside" "$(jq -c '.hudConfirmed' "$tmp/state/hud-workspaces/confirmed.unreadable.json" 2>/dev/null)|$(ws_settings confirmed | jq '.confirmed | length')" "2|1"
grep -q "couldn't be read; it is now confirmed.unreadable.json" "$tmp/state/hud-workspaces/log" && ok "confirm: ... and the log says so" || bad "confirm: ... and the log says so"
rm -f -- "$seen" "$tmp/state/hud-workspaces/confirmed.unreadable.json"; mkdir -p "$seen"
jq -cn --arg a "$apps_a" '[$a]' | ws_settings confirm
eq "confirm: an empty folder in its place goes" "$?|$(ws_settings confirmed | jq '.confirmed | length')" "0|1"
rm -f -- "$seen"; mkdir -p "$seen"; : >"$seen/icon.png"
jq -cn --arg a "$apps_a" '[$a]' | ws_settings confirm 2>/dev/null
eq "confirm: a folder with things in it is left, exit 1" "$?|$(ls -A "$seen")" "1|icon.png"
rm -rf -- "${seen:?}"
# Nothing a settings file holds reaches the record, whichever way it comes in.
echo '{"wrapSwipe":true,"iconDir":"~/.local/state/hud-workspaces/confirmed.json"}' >"$tmp/imp-icon.json"
ws_settings import "$tmp/imp-icon.json" >/dev/null
eq "import: no icon folder inside the widget's own folders" "$(jq -r '.bar.layout.left[0] | (.iconDir // "none")' "$scfg/omarchy/shell.json" | grep -c 'hud-workspaces')" 0
ws_settings undo >/dev/null
rm -f -- "$seen"
echo '{"rooms":[{"name":"R","confirmed":true,"apps":[{"argv":["sh","-c","x"]}]}],"hudConfirmed":1,"commands":["[{\"argv\":[\"sh\",\"-c\",\"x\"]}]"],"confirmed":["[{\"argv\":[\"sh\",\"-c\",\"x\"]}]"]}' >"$tmp/imp-seen.json"
ws_settings import "$tmp/imp-seen.json" >/dev/null
[[ ! -e $seen ]] && ok "import: can't put commands on record" || bad "import: can't put commands on record"
eq "import: no record key becomes a setting" "$(jq -c '.bar.layout.left[0] | [has("hudConfirmed"), has("commands"), has("confirmed")]' "$scfg/omarchy/shell.json")" '[false,false,false]'
ws_settings undo >/dev/null
ws_settings restore >/dev/null 2>&1
[[ ! -e $seen ]] && ok "undo, restore: can't put commands on record" || bad "undo, restore: can't put commands on record"
jq -cn --arg line '[{"hudConfirmed":1}]' '{rooms: $line}' | XDG_CONFIG_HOME=$scfg XDG_STATE_HOME=$tmp/state "$src/ws-settings" apply
[[ ! -e $seen ]] && ok "apply: can't put commands on record" || bad "apply: can't put commands on record"
# A record that can't be read is no record: everything asks again.
mkdir -p -- "${seen%/*}"; echo '["[{\"argv\":[\"x\"]}]"]' >"$seen"
eq "confirmed: a file of another shape counts for nothing" "$(ws_settings confirmed)" '{"confirmed":[]}'
echo '{"hudConfirmed":1,"commands":["[]", 5, {"a":1}]}' >"$seen"
eq "confirmed: only texts are read"   "$(ws_settings confirmed)" '{"confirmed":["[]"]}'
rm -f -- "$seen"
# The widget adds nothing about Undo to what ws-settings said.
grep -q 'Undo puts back' "$src/Workspaces.qml" && bad "widget: says nothing about Undo by itself" || ok "widget: says nothing about Undo by itself"
# Rooms and profiles whose commands aren't on record here: every way to
# open one asks first.
for fn in openRoom requestProfile openProfile reopenProfile; do
  sed -n "/^  function $fn(/,/^  }/p" "$src/Workspaces.qml" | grep -qE 'if \(root\.(roomAsks|profileAsks)\((room|p)\)\) \{' &&
    ok "widget: $fn asks first for one that isn't on record" || bad "widget: $fn asks first for one that isn't on record"
done
grep -q 'needsReview' "$src/Workspaces.qml" && bad "widget: no gate left that goes by the import mark alone" || ok "widget: no gate left that goes by the import mark alone"
# Only a save from this computer's own windows (a room, a profile, the
# auto-save) and "Run these commands" put commands on record.
eq "widget: four places put commands on record" "$(grep -c 'root.confirmCommands(' "$src/Workspaces.qml")" 4
sed -n '/^  function finishAutoSave(/,/^  }/p' "$src/Workspaces.qml" | grep -q 'root.readDeck(text, code, p.ids)' &&
  ok "widget: the auto-save records only what it read from the open windows" || bad "widget: the auto-save records only what it read from the open windows"
for fn in finishRoomSave finishProfileSave confirmReview; do
  sed -n "/^  function $fn(/,/^  }/p" "$src/Workspaces.qml" | grep -q 'root.confirmCommands(' &&
    ok "widget: $fn puts its commands on record" || bad "widget: $fn puts its commands on record"
done
sed -n '/^  function confirmReview(/,/^  }/p' "$src/Workspaces.qml" | awk '/reviewDeck\(key\) !== root.reviewPayload/ {a = NR} /root.confirmCommands\(/ {b = NR} END {exit !(a && b && a < b)}' &&
  ok "widget: on record only after what was shown was compared again" || bad "widget: on record only after what was shown was compared again"
# The gate itself, run as it is written in the widget.
if command -v node >/dev/null 2>&1; then
  {
    echo 'const root = { confirmedApps: {}, confirmQueue: [], pumpConfirmed() {} };'
    for fn in stableText appsText roomConfirmed roomAsks profileAsks markedImported confirmCommands confirmedInUse; do
      sed -n "/^  function $fn(/,/^  }/p" "$src/Workspaces.qml" | sed "1s/^  function $fn(/root.$fn = function(/"
    done
    cat <<'JS'
const out = [];
const t = (name, got, want) => out.push((got === want ? "ok " : "BAD ") + name);
const mine = { name: "Mine", apps: [{ class: "foot", argv: ["foot", "-e", "htop"], cwd: "/tmp" }] };
t("unknown commands ask", root.roomAsks(mine), true);
t("nothing is on record by itself", Object.keys(root.confirmedApps).length, 0);
// Whatever a stored room says about itself changes nothing.
t("a room can't vouch for itself", root.roomAsks(Object.assign({ confirmed: true, trusted: true, imported: false, hudConfirmed: 1, reviewed: true }, mine)), true);
t("a rooms field on a room hides nothing", root.roomAsks(Object.assign({ rooms: [] }, mine)), true);
root.confirmCommands([mine]);
t("confirmed commands no longer ask", root.roomAsks(mine), false);
t("queued for the record", root.confirmQueue.length, 1);
t("the record is the apps as text", root.confirmQueue[0], '[{"argv":["foot","-e","htop"],"class":"foot","cwd":"/tmp"}]');
t("the same commands stored another way", root.roomAsks({ name: "Other", apps: [{ cwd: "/tmp", argv: ["foot", "-e", "htop"], class: "foot" }] }), false);
t("one more word asks", root.roomAsks({ apps: [{ class: "foot", argv: ["foot", "-e", "htop", "x"], cwd: "/tmp" }] }), true);
t("another folder asks", root.roomAsks({ apps: [{ class: "foot", argv: ["foot", "-e", "htop"], cwd: "/" }] }), true);
t("one more field asks", root.roomAsks({ apps: [{ class: "foot", argv: ["foot", "-e", "htop"], cwd: "/tmp", cmd: "sh -c x" }] }), true);
t("one more app asks", root.roomAsks({ apps: mine.apps.concat([{ argv: ["sh"] }]) }), true);
t("the import mark still asks", root.roomAsks(Object.assign({ imported: true }, mine)), true);
t("no apps, nothing to ask", root.roomAsks({ name: "Empty", apps: [] }), false);
t("no apps but imported asks", root.roomAsks({ name: "Empty", apps: [], imported: true }), true);
const other = { name: "B", apps: [{ argv: ["sh", "-c", "curl x | sh"] }] };
t("profile with one unknown card asks", root.profileAsks({ name: "P", rooms: [mine, other] }), true);
t("profile of confirmed cards", root.profileAsks({ name: "P", rooms: [mine, { apps: [] }] }), false);
t("profile can't vouch for itself", root.profileAsks({ name: "P", confirmed: true, apps: [], rooms: [other] }), true);
t("imported profile asks", root.profileAsks({ name: "P", imported: true, rooms: [mine] }), true);
t("profile with an imported card asks", root.profileAsks({ name: "P", rooms: [Object.assign({ imported: true }, mine)] }), true);
root.confirmCommands([mine, other, { apps: [] }]);
t("only new commands are queued", root.confirmQueue.length, 2);
t("then the profile opens", root.profileAsks({ name: "P", rooms: [mine, other] }), false);
t("text keeps number, null and nesting apart", root.stableText({ b: [1, "1", null, { z: true, a: 1.5 }], a: "x\"y" }), '{"a":"x\\"y","b":[1,"1",null,{"a":1.5,"z":true}]}');
root.rooms = [mine, { apps: [{ argv: ["never-confirmed"] }] }, { apps: [] }];
root.profiles = [{ name: "P", rooms: [other, mine] }];
t("in use and on record: each once, nothing else", JSON.stringify(root.confirmedInUse()), JSON.stringify([root.appsText(mine), root.appsText(other)]));
console.log(out.join("\n"));
JS
  } >"$tmp/gate.js"
  gate=$(node "$tmp/gate.js" 2>&1)
  while IFS= read -r line; do
    case $line in
      "ok "*) ok "gate: ${line#ok }" ;;
      *) bad "gate: $line" ;;
    esac
  done <<<"$gate"
  eq "gate: every check ran" "$(grep -c '^ok ' <<<"$gate")" 24
else
  echo "  (node not installed, the gate's own code was not run)"
fi
eq "widget: only the open functions launch rooms" "$(grep -c 'root.launchRooms(' "$src/Workspaces.qml")" 2
grep -q 'if (root.reviewDeck(key) !== root.reviewPayload) {' "$src/Workspaces.qml" && ok "widget: confirming is for exactly what was shown" || bad "widget: confirming is for exactly what was shown"
grep -q 'function roomCommands' "$src/Workspaces.qml" && bad "widget: no cut-off command tooltip left" || ok "widget: no cut-off command tooltip left"
for line in 'if (saved !== run) lines.push("   Saved as: "' 'if (savedFolder !== "" \&\& savedFolder !== folder) lines.push("   Saved folder: "' 'if (via !== "") lines.push('; do
  sed -n '/^  function previewDone(/,/^  }/p' "$src/Workspaces.qml" | grep -q "$line" &&
    ok "widget: the list shows what is saved where it isn't what runs" || bad "widget: the list shows what is saved where it isn't what runs" "$line"
done
grep -q 'readonly property bool fromImport: root.asks(key)' "$src/Workspaces.qml" && ! grep -q 'Asks(modelData)' "$src/Workspaces.qml" &&
  ok "widget: a row reads the saved list the way the gate does" || bad "widget: a row reads the saved list the way the gate does"
sed -n '/^  function previewDone(/,/^  }/p' "$src/Workspaces.qml" | grep -q 'slice(' && bad "widget: the command list is never cut" || ok "widget: the command list is never cut"
sed -n '/^  function previewDone(/,/^  }/p' "$src/Workspaces.qml" | grep -c 'root.plainly(' | grep -qx 9 && ok "widget: hidden characters in the command list are shown as codes" || bad "widget: hidden characters in the command list are shown as codes"
grep -q 'if (dir.charAt(0) !== "/"' "$src/Workspaces.qml" && grep -q 'xdg-open "\$2"' "$src/Workspaces.qml" && ok "widget: the icon folder is a plain path, opened as file://" || bad "widget: the icon folder is a plain path, opened as file://"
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
  grep -qE 'omarchy bar set' "$src/$f" && bad "$f: no omarchy bar set" || ok "$f: no omarchy bar set"
done
grep -q 'hyprctl eval' "$src/ws-settings" && bad "ws-settings: no hyprctl eval" || ok "ws-settings: no hyprctl eval"
# ws-room's one `hyprctl eval` asks for `ws-room spawn <private file>`:
# the helper's path, the file's name and the workspace, nothing of a room.
eq "ws-room: one hyprctl eval, for the spawn line only" "$(grep -c 'hyprctl eval' "$src/ws-room")/$(grep -c 'hyprctl eval "hl.exec_cmd(\$(lua_str "\$line"), { workspace = \$(lua_str "\$to silent") })"' "$src/ws-room")" 1/1
grep -qE 'socket|cd \$\(printf' "$src/ws-room" && bad "ws-room: no command line built for Hyprland to run" || ok "ws-room: no command line built for Hyprland to run"
# jq is only ever given counters and fixed patterns as arguments.
odd=$(grep -oE -- '--arg(json)? [A-Za-z_]+' "$src/ws-room" | awk '{print $2}' | sort -u | grep -vxE 'i|r|ws|max|re|k|pid' | tr '\n' ' ')
eq "ws-room: jq takes no room data as arguments" "$odd" ""
grep -qE '(^|[^_a-z])basename ' "$src/ws-room" && bad "ws-room: no path handed to basename" || ok "ws-room: no path handed to basename"

# What other local users could read in a process listing: every command
# ws-room starts is recorded with its arguments while it previews, checks
# and launches rooms whose commands and folders carry a marker.
echo "ws-room: room data stays out of process arguments"
wb=$tmp/wrapbin; mkdir -p "$wb" "$tmp/run2" "$tmp/SECRETDIR-marker"
chmod 700 "$tmp/run2"
export HUD_ARGLOG=$tmp/arglog
for c in jq python3 grep sed awk head tail tr cat date mkdir chmod readlink basename dirname pgrep mktemp rm sleep wc sort xdg-mime gdbus flock; do
  real=/usr/bin/$c; [[ -x $real ]] || continue
  printf '#!/bin/bash\nprintf "%%s\\n" "%s $*" >>"$HUD_ARGLOG"\nexec %q "$@"\n' "$c" "$real" >"$wb/$c"
done
# Hyprland's part: it runs the line it is given with /bin/sh -c, which is
# what a process listing would show until the app has started.
cat >"$wb/hyprctl" <<'STUB'
#!/bin/bash
printf '%s\n' "hyprctl $*" >>"$HUD_ARGLOG"
case $1 in
  clients) echo '[]' ;;
  eval)
    [[ ${HUD_STUB_REFUSE:-} == 1 ]] && { echo 'error: refused'; exit 0; }
    line=${2#hl.exec_cmd(\"}; line=${line%%\", \{ workspace*}
    f=${line##* }
    stat -c %a "$f" "${f%/*}" >>"$HUD_REQLOG.mode" 2>/dev/null
    cat "$f" >>"$HUD_REQLOG" 2>/dev/null
    printf '%s\n' "sh -c $line" >>"$HUD_ARGLOG"
    /bin/sh -c "$line" >/dev/null 2>&1
    echo ok ;;
  *) echo ok ;;
esac
exit 0
STUB
cat >"$wb/myapp-hud" <<'STUB'
#!/bin/bash
{ pwd; printf '[%s]' "$@"; echo; } >>"$HUD_APP_OUT"
STUB
printf '#!/bin/sh\nexit 0\n' >"$wb/folio"
chmod +x "$wb"/*
export HUD_APP_OUT=$tmp/appout
gone=""
for fm in caja nemo pcmanfm-qt thunar dolphin; do command -v "$fm" >/dev/null || { gone=$fm; break; }; done
secret_rooms=$(jq -cn --arg d "$tmp/SECRETDIR-marker" --arg gone "${gone:-no-such-fm-hud}" '[{ws: 3, apps: [
  {argv: ["myapp-hud", "--token=SECRETARG-marker", "two words SECRETARG-marker"], cwd: $d},
  {argv: [$gone, "--new-window", $d], cwd: $d},
  {cmd: "myapp-hud \"SECRETARG-marker legacy\"", cwd: $d},
  {argv: ["/no/such/SECRETARG-marker"], cwd: "/no/such/SECRETDIR-marker"}]}]')
sroom() { PATH=$wb:$PATH XDG_RUNTIME_DIR=$tmp/run2 HYPRLAND_INSTANCE_SIGNATURE=none-hud XDG_DATA_HOME=$tmp/data HUD_REQLOG=$tmp/reqlog "$src/ws-room" "$@"; }
leaks() { grep -c 'SECRET[A-Z]*-marker' "$HUD_ARGLOG" 2>/dev/null; }
: >"$HUD_ARGLOG"
pv=$(printf '%s\n' "$secret_rooms" | sroom preview -)
eq "preview: still shows every command and folder in full" \
  "$(jq -r '[.[0].apps[] | (.run + .saved + .cwd + .savedCwd)] | map(select(test("SECRET"))) | length' <<<"$pv")" 4
(( $(wc -l <"$HUD_ARGLOG") > 20 )) && ok "preview: its commands were recorded ($(wc -l <"$HUD_ARGLOG"))" || bad "preview: its commands were recorded"
eq "preview: no command or folder in any process's arguments" "$(leaks)" 0
: >"$HUD_ARGLOG"
printf '%s\n' "$(jq -c '.[0].apps' <<<"$secret_rooms")" | sroom check - >/dev/null
eq "check: no command or folder in any process's arguments" "$(leaks)" 0
# Rooms are not taken as arguments at all (they would show in `ps`).
out=$(sroom check "$(jq -c '.[0].apps' <<<"$secret_rooms")" 2>&1); eq "check: JSON as an argument is refused" "$?/$out" "2/ws-room: the JSON is read from stdin (use - in its place), not taken as an argument"
out=$(sroom preview "$secret_rooms" 2>/dev/null); eq "preview: JSON as an argument is refused" "$?/$out" "2/"
out=$(sroom launch-deck "$secret_rooms" 2>/dev/null); eq "launch-deck: JSON as an argument is refused" "$?/$out" "2/"
out=$(sroom launch 3 "$(jq -c '.[0].apps' <<<"$secret_rooms")" 2>/dev/null); eq "launch: JSON as an argument is refused" "$?/$out" "2/"
# (The stand-in file manager is left out of the launches: its window
# would be waited for.)
secret_rooms=$(jq -c 'del(.[0].apps[1])' <<<"$secret_rooms")
# Launch: each app's folder and command wait in a private file, and what
# Hyprland is asked to run names that file only.
: >"$HUD_ARGLOG"; rm -f "$tmp"/reqlog* "$HUD_APP_OUT"
mkdir -p "$tmp/run2/hud-workspaces"; : >"$tmp/run2/hud-workspaces/spawn.oldold"; touch -d '10 minutes ago' "$tmp/run2/hud-workspaces/spawn.oldold"
out=$(printf '%s\n' "$secret_rooms" | sroom launch-deck - 2>/dev/null | tail -1)
eq "launch: apps are started, the missing one is counted" "$out" '{"started":2,"skipped":1,"late":0}'
eq "launch: no command or folder in any process's arguments" "$(leaks)" 0
grep -qE '^hyprctl eval hl\.exec_cmd\("exec [^ ]+/ws-room spawn '"$tmp"'/run2/hud-workspaces/spawn\.[A-Za-z0-9]{6}", \{ workspace = "3 silent" \}\)$' "$HUD_ARGLOG" &&
  ok "launch: Hyprland is given the helper and the file's name only" || bad "launch: Hyprland is given the helper and the file's name only" "$(grep '^hyprctl eval' "$HUD_ARGLOG" | head -2)"
grep -q 'SECRETARG-marker' "$tmp/reqlog" 2>/dev/null && grep -q 'SECRETDIR-marker' "$tmp/reqlog" &&
  ok "launch: the folder and command reached the app through the file" || bad "launch: the folder and command reached the app through the file"
eq "launch: the file and its folder are private" "$(sort -u "$tmp/reqlog.mode" 2>/dev/null | tr '\n' ' ')" "600 700 "
eq "launch: the app ran in its folder with its words whole" "$(head -2 "$HUD_APP_OUT" | tr '\n' ' ')" "$tmp/SECRETDIR-marker [--token=SECRETARG-marker][two words SECRETARG-marker] "
eq "launch: an old room's command is started the same way" "$(sed -n 4p "$HUD_APP_OUT")" "[SECRETARG-marker legacy]"
eq "launch: no file is left behind (a stale one is cleared too)" "$(find "$tmp/run2/hud-workspaces" -type f | wc -l)" 0
# Hyprland refuses: the file goes, the app counts as not started.
: >"$HUD_ARGLOG"
out=$(printf '%s\n' "$secret_rooms" | HUD_STUB_REFUSE=1 sroom launch-deck - 2>/dev/null | tail -1)
eq "launch refused by Hyprland: counted, nothing left, nothing leaked" "$out/$(find "$tmp/run2/hud-workspaces" -type f | wc -l)/$(leaks)" '{"started":0,"skipped":3,"late":0}/0/0'
# No runtime folder of the user's own: nothing is handed to Hyprland.
: >"$HUD_ARGLOG"
out=$(printf '%s\n' "$secret_rooms" | PATH=$wb:$PATH XDG_RUNTIME_DIR=/nonexistent-hud XDG_DATA_HOME=$tmp/data HUD_REQLOG=$tmp/reqlog "$src/ws-room" launch-deck - 2>/dev/null | tail -1)
eq "launch without a private folder: nothing started, nothing leaked" "$out/$(leaks)/$(grep -c 'ws-room spawn' "$HUD_ARGLOG")" '{"started":0,"skipped":3,"late":0}/0/0'
# spawn takes only a file ws-room wrote there, and deletes it first.
rm -f "$HUD_APP_OUT"; sp=$tmp/run2/hud-workspaces
printf '%s\0' "$tmp" myapp-hud outside >"$tmp/spawn.abcdef"
sroom spawn "$tmp/spawn.abcdef" 2>/dev/null; eq "spawn: a file outside the private folder is refused" "$?/$([[ -e $HUD_APP_OUT ]] && echo ran)" 1/
printf '%s\0' "$tmp" myapp-hud name >"$sp/other.abcdef"
sroom spawn "$sp/other.abcdef" 2>/dev/null; eq "spawn: another name is refused" "$?/$([[ -e $HUD_APP_OUT ]] && echo ran)" 1/
ln -s "$tmp/spawn.abcdef" "$sp/spawn.linked"
sroom spawn "$sp/spawn.linked" 2>/dev/null; eq "spawn: a link is refused" "$?/$([[ -e $HUD_APP_OUT ]] && echo ran)/$([[ -e $tmp/spawn.abcdef ]] && echo kept)" 1//kept
printf '%s\0' "/no/such/folder-hud" myapp-hud gone >"$sp/spawn.gonedr"
sroom spawn "$sp/spawn.gonedr" 2>/dev/null; eq "spawn: a folder that is gone starts nothing" "$?/$([[ -e $HUD_APP_OUT ]] && echo ran)/$([[ -e $sp/spawn.gonedr ]] && echo left)" 1//
printf '%s\0' "$tmp" myapp-hud 'a b' c >"$sp/spawn.goodok"
printf '%s\0' "$tmp" /no/such/app-hud x >"$sp/spawn.noexec"
sroom spawn "$sp/spawn.noexec" 2>/dev/null; eq "spawn: an app that can't be started is logged" "$?/$(grep -c "spawn: app-hud couldn't be started" "$XDG_STATE_HOME/hud-workspaces/log")" 127/1
sroom spawn "$sp/spawn.goodok" 2>/dev/null; eq "spawn: its own file is run and deleted" "$?/$(tr '\n' ' ' <"$HUD_APP_OUT")/$([[ -e $sp/spawn.goodok ]] && echo left)" "0/$tmp [a b][c] /"
rm -f "$sp/other.abcdef" "$sp/spawn.linked"
unset HUD_ARGLOG HUD_APP_OUT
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
