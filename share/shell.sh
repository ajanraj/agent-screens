# shellcheck shell=bash
# Points an agent's shell commands at its session's private screen (see agent-screens), once
# the session has one. Runs before every command: for Claude Code from the SessionStart hook
# in ~/.claude/settings.json, which sets AGENT_SCREEN_KEY, and for Codex from BASH_ENV in
# ~/.codex/config.toml. Works in bash and zsh, with builtins only, and prints nothing.
_as_key=${AGENT_SCREEN_KEY:-${CODEX_THREAD_ID:-}}
_as_file=/run/user/$UID/agent-screens/by-key/$_as_key
if [[ -n $_as_key && -r $_as_file ]] && read -r _as_display <"$_as_file" &&
  # Only once per command: a script in it may choose another display, such as xvfb-run.
  [[ ${AGENT_SCREEN:-} != "$_as_key $_as_display" ]]; then
  export DISPLAY=$_as_display AGENT_SCREEN="$_as_key $_as_display"
  export XDG_SESSION_TYPE=x11 GDK_BACKEND=x11 QT_QPA_PLATFORM=xcb SDL_VIDEODRIVER=x11
  export MOZ_ENABLE_WAYLAND=0 ELECTRON_OZONE_PLATFORM_HINT=x11
  unset WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET XAUTHORITY
fi
unset _as_key _as_file _as_display AGENT_SCREEN_KEY
