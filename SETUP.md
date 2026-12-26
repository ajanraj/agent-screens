# Setup guide for agents

You are a coding agent, and your user wants agent-screens on this Linux PC. Go through this file
with them. There is no install script: you check the system, ask, and do the steps in the way
that fits this PC.

**Rules**

- Ask about each choice in step 2 and wait for the answer. Say what you recommend and why.
- Change nothing before the user agrees to the plan in step 3.
- Do not run `sudo`. Give the user the command to run, unless they tell you to run it yourself.
- Read a config file before you edit it. Add to it, keep everything else, and back it up first.
  If a value that you need is already set to something else, stop and ask.
- If a file is a symlink, for example into a dotfiles repo, tell the user and ask where to edit.
- If a step fails, find out why. Do not turn off a security feature to get past it.

## 1. Check the system (read only)

| Check | How |
|---|---|
| Linux with systemd | `systemctl --user show-environment` works. If not, stop: this needs a systemd user session. |
| Distribution | `/etc/os-release` |
| Python | `/usr/bin/python3 --version` is 3.10 or newer |
| Already installed | `agent-screens list`, `~/.config/agent-screens` |
| Claude Code | `claude --version` |
| Codex | `codex --version` |
| A `desktop` MCP server | `claude mcp get desktop`, `codex mcp get desktop`. If it is something else, ask before you replace it. |
| Browsers | `xdg-settings get default-web-browser`, and which of `helium`, `google-chrome-stable`, `chromium`, `chromium-browser`, `brave-browser`, `firefox` exist |
| Snap or Flatpak browsers | `readlink -f "$(command -v firefox)"` and so on. On Ubuntu, `firefox` and `chromium` are often snaps, also when they look like normal commands. |
| Tailscale | `tailscale status`, `tailscale serve status` |
| Programs | `Xvnc vncpasswd openbox xdotool xprop import dbus-daemon`, and `vncviewer` to watch on this PC |

Tell the user in a few lines what you found.

## 2. Ask the user

**Which agents?** Offer Claude Code, Codex or both, from what is installed. If neither is, stop
and help them to install one first.

**Which browser for the agents?** Show their default browser and what else is installed.

- Recommend [Helium](https://helium.computer): it is light, based on Chromium, and blocks ads
  and trackers from the start, so agents see cleaner pages. It is in beta.
- They can also use a browser that they have. Chromium-based browsers and Firefox work.
- Agents get a new empty profile for each session. The user's own profile, logins and default
  browser stay as they are.
- Snap and Flatpak browsers do not work here, because they cannot use that profile folder.
- If they want Helium and it is missing, follow the official instructions for their system in
  <https://github.com/imputnet/helium-linux#downloads>. Use only what is listed there. On Fedora
  that is `sudo dnf copr enable imput/helium` and `sudo dnf install helium-bin`. When dnf asks
  about vendor changes, `1` keeps the repo from replacing other packages. For the AppImage, use
  its full path as the browser.

**Watch from other computers?**

- Tailscale is installed and connected: recommend sharing the screens on their tailnet. Say that
  everyone who can reach this PC there can also *control* a screen, if they have the password.
- Tailscale is missing: ask if they want to install it (<https://tailscale.com/download/linux>),
  or go on without it. An SSH tunnel also works, and so does watching on this PC.

**Approve the screen tools automatically?** Recommend yes: each click and screenshot is a tool
call, so asking each time makes the screens hard to use. Say clearly that this includes `launch`,
which runs any command as the user and outside the agent's sandbox. If they say no, their agent
keeps its normal approval rules.

## 3. Show the plan

List the packages, the files that you will add or change, and their four answers. Wait for a yes.

## 4. Install the packages

| System | Packages |
|---|---|
| Fedora | `tigervnc-x11-server tigervnc openbox xdotool ImageMagick xprop dbus-daemon` |
| Debian, Ubuntu | `tigervnc-standalone-server tigervnc-tools tigervnc-viewer openbox xdotool imagemagick x11-utils dbus-daemon` |
| Arch | `tigervnc openbox xdotool imagemagick xorg-xprop dbus` |

Leave out what is there already. Names change: check them with the package manager first. On other
systems, find the packages that have the programs from step 1.

## 5. Install agent-screens

From this repo:

```sh
install -D -m 755 bin/agent-screens ~/.local/bin/agent-screens
install -D -m 644 -t ~/.local/share/agent-screens share/shell.sh share/bus.conf LICENSE
install -D -m 644 -t ~/.config/systemd/user systemd/agent-screens.service
```

Write their choices to `~/.config/agent-screens/config.json`. `browser` is a command or a full path:

```json
{ "browser": "helium", "tailscale": true }
```

For Tailscale, `tailscale serve` must work without root. If it does not, the user runs
`sudo tailscale set --operator=$USER` once.

Then start it:

```sh
systemctl --user daemon-reload
systemctl --user enable --now agent-screens
```

On a PC where nobody logs in at the desktop, the user also needs `sudo loginctl enable-linger $USER`.

If `~/.local/bin` is not in the user's `PATH`, tell them. The configs below use the full path.

## 6. Connect the agents

Replace `/home/USER` with the real home folder.

### Claude Code

```sh
claude mcp add --scope user desktop -- /home/USER/.local/bin/agent-screens mcp
```

Merge this into `~/.claude/settings.json`. Keep the hooks and permissions that are there. Leave
out `permissions` if they do not want automatic approval:

```json
{
  "permissions": { "allow": ["mcp__desktop"] },
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "[ -n \"$CLAUDE_ENV_FILE\" ] && echo '[ -r ~/.local/share/agent-screens/shell.sh ] && AGENT_SCREEN_KEY=$CLAUDE_CODE_SESSION_ID && . ~/.local/share/agent-screens/shell.sh' >> \"$CLAUDE_ENV_FILE\"; true",
            "timeout": 5
          }
        ]
      }
    ]
  }
}
```

### Codex

Merge this into `~/.codex/config.toml`. A table can be there only once, so add the keys to a table
that exists. Leave out `default_tools_approval_mode` if they do not want automatic approval:

```toml
[features]
# A snapshot restores the old DISPLAY after the hook has set the private one.
shell_snapshot = false

[shell_environment_policy.set]
BASH_ENV = "/home/USER/.local/share/agent-screens/shell.sh"

[mcp_servers.desktop]
command = "/home/USER/.local/bin/agent-screens"
args = ["mcp"]
default_tools_approval_mode = "approve"
```

Check it with `codex mcp get desktop`. `BASH_ENV` works only when Codex runs its commands in bash.
If it uses zsh here, `launch` and `open_url` still work. For apps from its shell, offer to add
this line to `~/.zshenv`:

```sh
[ -n "$CODEX_THREAD_ID" ] && . ~/.local/share/agent-screens/shell.sh
```

## 7. Test it

Agents load these settings when they start, so **your own session does not have them yet**.

1. `systemctl --user is-active agent-screens` prints `active`.
2. `(sleep 5) | agent-screens hold` prints a screen number and its `DISPLAY`. It ends with an
   `EOFError`, which is fine here. While it runs, `agent-screens list` shows the screen.
3. Ask the user to open a **new terminal**, start each agent that they chose, and paste:

   ```text
   Call screen_info. Then print $DISPLAY in your shell. Then open example.com with open_url and show me a screenshot.
   ```

   Both `DISPLAY` values must be the same, and the screenshot must show the page.
4. With Tailscale, ask them to open the `vnc://` address on another computer while that session is
   open. The password is in `~/.config/agent-screens/vnc-password`. Let them read it themselves.
   Do not print it in the chat.

Finish with a short summary: what you installed, which files you changed, where the backups are,
and how to watch a screen (`agent-screens list`, `agent-screens view 1`).

## Problems

| You see | Do |
|---|---|
| `programs missing` | Install the packages from step 4. |
| `agent-screens.service does not answer` | `systemctl --user status agent-screens` and `journalctl --user -u agent-screens` |
| A tool says `Xvnc` or `openbox did not start` | `journalctl --user -n 50` |
| `DISPLAY` in the shell differs | Was the session started after step 6? For Codex, is `shell_snapshot` off, and is its shell bash? |
| The browser does not open | Read the unit that `open_url` names. A snap or Flatpak browser does not work. |
| `No usable sandbox` from a Chromium browser on Ubuntu | AppArmor blocks it. Offer Google Chrome from Google's own package, which has a profile. Do not use `--no-sandbox`. |
| The screen is black | No window is open. Check with the `windows` tool. |
| Another computer cannot connect | Is the screen still in `agent-screens list`? Its port is there. Check the access rules of the tailnet. |

## Update

Pull this repo and read what changed. Do step 5 again, but keep `config.json`. Then restart the
service. That closes all agent screens, so check `agent-screens list` first and ask.

## Uninstall

1. `systemctl --user disable --now agent-screens`
2. `claude mcp remove --scope user desktop`, and take the entries of step 6 out of
   `~/.claude/settings.json`, `~/.codex/config.toml` and `~/.zshenv`. Take out only those.
3. Remove `~/.local/bin/agent-screens`, `~/.local/share/agent-screens`,
   `~/.config/systemd/user/agent-screens.service`, `~/.config/agent-screens` and
   `~/.cache/agent-screens`. Then run `systemctl --user daemon-reload`.
4. Ask before you remove packages, because other programs can use them.
