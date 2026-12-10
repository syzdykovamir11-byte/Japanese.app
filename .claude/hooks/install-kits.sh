#!/usr/bin/env bash
# install-claude-kits.sh
#
# Installs 12 skill packages for Claude Code at user level (every session, every project)
# and creates two agents in ~/.claude/agents:
#   builder  - Matt Pocock skills, Superpowers, Ponytail, gstack, BMAD Method, GSD
#   designer - UI UX Pro Max, Taste, Impeccable, Archify, Understand Anything, Diagram Design
#
# Run:      bash install-claude-kits.sh
# Preview:  DRY_RUN=1 bash install-claude-kits.sh      (prints commands, changes nothing)
# GSD size: GSD_PROFILE=full bash install-claude-kits.sh   (core | standard | full, default standard)
# Safe to re-run. A failed step is reported at the end and does not stop the others.
#
# What it changes on this machine (read before running):
#   * claude plugin install ... --scope user   -> ~/.claude/plugins, enabledPlugins in ~/.claude/settings.json
#   * gstack: git clone into ~/.claude/skills/gstack and run its ./setup (compiles tools, adds hooks to
#             ~/.claude/settings.json; offers to install Bun if missing)
#   * GSD:    npx get-shit-done-cc --claude --global (adds commands, ~30 gsd-* agents and hooks under ~/.claude)
#   * Archify: copied into ~/.claude/skills/archify
#   * Two agent files: ~/.claude/agents/builder.md and designer.md (existing files are backed up as .bak)
# Some plugins run hooks in every session (Superpowers loads its workflow at session start, Ponytail
# trims code output by default). Turn them off in /plugin if you do not want that.

DRY_RUN="${DRY_RUN:-0}"
GSD_PROFILE="${GSD_PROFILE:-standard}"
CLAUDE_HOME="${CLAUDE_HOME:-$HOME/.claude}"

OK=(); FAIL=(); SKIP=()
say()  { printf '\n\033[1m== %s\033[0m\n' "$*"; }
note() { printf '   %s\n' "$*"; }
x()    { printf '   + %s\n' "$*"; [ "$DRY_RUN" = "1" ] && return 0; "$@"; }
have() { command -v "$1" >/dev/null 2>&1; }
record() { # name status
  case "$2" in 0) OK+=("$1");; *) FAIL+=("$1");; esac
}

# add_plugin <marketplace-source> <marketplace-name> <plugin> [<plugin>...]
add_plugin() {
  local src="$1" mkt="$2"; shift 2
  x claude plugin marketplace add "$src" || note "(marketplace add returned non-zero; it may already be added, continuing)"
  local rc=0 p
  for p in "$@"; do
    x claude plugin install "${p}@${mkt}" --scope user || rc=1
  done
  return $rc
}

say "Checks"
have git    || { echo "git is required"; exit 1; }
if have claude; then note "claude: $(claude --version 2>/dev/null | head -1)"; else
  if [ "$DRY_RUN" = "1" ]; then note "claude CLI not found (ignored in dry run)"; else
    echo "The 'claude' command is not on PATH. Install Claude Code first."; exit 1; fi
fi
have node || note "node not found: GSD step will fail (install Node 20+)"
have uv   || note "uv not found: BMAD scripts need it (brew install uv)"
mkdir -p "$CLAUDE_HOME/agents" "$CLAUDE_HOME/skills"

# ---------------------------------------------------------------- builder kit
say "Builder 1/6  Matt Pocock skills"
# Official marketplace first (comes with Claude Code); fall back to the author's own marketplace.
x claude plugin install mattpocock-skills@claude-plugins-official --scope user \
  || add_plugin mattpocock/skills mattpocock mattpocock-skills
record "mattpocock-skills" $?

say "Builder 2/6  Superpowers"
x claude plugin install superpowers@claude-plugins-official --scope user \
  || add_plugin obra/superpowers-marketplace superpowers-marketplace superpowers
record "superpowers" $?

say "Builder 3/6  Ponytail"
add_plugin DietrichGebert/ponytail ponytail ponytail
record "ponytail" $?

say "Builder 4/6  gstack"
GSTACK_DIR="$CLAUDE_HOME/skills/gstack"
if [ -d "$GSTACK_DIR/.git" ]; then
  note "already cloned, updating"
  ( { [ "$DRY_RUN" = "1" ] || cd "$GSTACK_DIR"; } && x git pull --ff-only -q && x ./setup --no-plan-tune-hooks )
elif [ -e "$GSTACK_DIR" ]; then
  note "$GSTACK_DIR exists but is not a git checkout, leaving it alone"; false
else
  x git clone --single-branch --depth 1 https://github.com/garrytan/gstack.git "$GSTACK_DIR" \
    && ( { [ "$DRY_RUN" = "1" ] || cd "$GSTACK_DIR"; } && x ./setup --no-plan-tune-hooks )
fi
record "gstack" $?

say "Builder 5/6  BMAD Method"
add_plugin bmad-code-org/bmad-plugins bmad bmad-core-tools bmad-method
record "bmad" $?

say "Builder 6/6  GSD (profile: $GSD_PROFILE)"
if have npx || [ "$DRY_RUN" = "1" ]; then
  x npx -y get-shit-done-cc@latest --claude --global --profile="$GSD_PROFILE"
  record "gsd" $?
else note "npx missing"; record "gsd" 1; fi

# ---------------------------------------------------------------- designer kit
say "Designer 1/6  UI UX Pro Max"
add_plugin nextlevelbuilder/ui-ux-pro-max-skill ui-ux-pro-max-skill ui-ux-pro-max
record "ui-ux-pro-max" $?

say "Designer 2/6  Taste"
add_plugin Leonxlnx/taste-skill taste-skill taste-skill
record "taste-skill" $?

say "Designer 3/6  Impeccable"
add_plugin pbakaus/impeccable impeccable impeccable
record "impeccable" $?

say "Designer 4/6  Archify"
ARCH_DIR="$CLAUDE_HOME/skills/archify"
if [ -e "$ARCH_DIR" ]; then
  note "$ARCH_DIR already exists, skipping (delete it to reinstall)"; SKIP+=("archify (already there)")
else
  TMP="$(mktemp -d)"
  x git clone --depth 1 -q https://github.com/tt-a1i/archify "$TMP/archify" \
    && x cp -R "$TMP/archify/archify" "$ARCH_DIR"
  record "archify" $?
  rm -rf "$TMP"
fi

say "Designer 5/6  Understand Anything"
add_plugin Egonex-AI/Understand-Anything understand-anything understand-anything
record "understand-anything" $?

say "Designer 6/6  Diagram Design"
add_plugin cathrynlavery/diagram-design diagram-design diagram-design
record "diagram-design" $?

# ---------------------------------------------------------------- summary
say "Summary"
printf '   OK:      %s\n' "${OK[*]:-none}"
printf '   FAILED:  %s\n' "${FAIL[*]:-none}"
[ "${#FAIL[@]}" -eq 0 ]
