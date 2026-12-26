<img src="cover.png" alt="A locked computer at night, with orange screens floating behind it, each with its own cursor" width="100%">

# agent-screens

Give every Claude Code and Codex session its own private screen on your Linux PC.

Agents that use a browser or a desktop app normally share your screen and your mouse. With
agent-screens, each session gets an invisible desktop of its own:

- its own pointer, keyboard and windows, so agents do not disturb you or each other
- it works while your real desktop is locked, or on a PC with no monitor
- it starts when the agent first needs it, and is gone when the session ends
- you can watch it, or take over, also from another computer

## Set it up

You do not install this by hand. Open Claude Code or Codex on the Linux PC and paste:

```text
Clone https://github.com/ajanraj/agent-screens, read SETUP.md and set it up with me.
Check my system first, and ask me about each choice before you change anything.
```

Your agent looks at what you have, asks which agents, browser and options you want, and shows
you the plan. You type your password yourself when packages are needed.

Then open a new session and ask, for example:

```text
Open example.com on your desktop and show me a screenshot.
```

## Watch an agent

```sh
agent-screens list      # live screens and their ports
agent-screens view 1    # watch screen 1 on this PC
```

From another computer, open `vnc://your-pc:5911` for screen 1, `:5912` for screen 2 and so on.
That needs [Tailscale](https://tailscale.com), or an SSH tunnel. macOS has a viewer built in.

## Before you install

- **Separate screens are not a sandbox.** Agents still run as you, with your files, and can read
  each other's screens. The `launch` tool runs commands outside the sandbox of the agent.
- **Setup recommends approving the screen tools automatically,** because each click is a tool
  call. That includes `launch`. You can say no.
- **Each screen may use 6 GB of memory,** for apps opened with the tools.
- **It needs systemd.** It runs on a real Fedora 45 PC. On Ubuntu 24.04 and Debian 13 it was
  tested only in containers, without a real agent or browser. On Arch only the package names were
  checked. Please open an issue if something is wrong.

To remove it, ask your agent to follow "Uninstall" in [SETUP.md](SETUP.md).

## How it works

A small daemon starts an [Xvnc](https://tigervnc.org) display with Openbox for each session, in
its own systemd slice. An MCP server gives the agent tools for it, such as `screenshot`, `click`,
`type_text`, `open_url` and `launch`. A shell hook sets `DISPLAY`, so apps that the agent starts
from its own shell open there too. When the session ends, everything on the screen stops.

It is one Python file with no dependencies: [bin/agent-screens](bin/agent-screens).

## Credits

The idea and parts of the code come from [t3os](https://github.com/pingdotgg/t3os) by Theo and
T3 Tools, a whole operating system for agents. Use that if you have a spare PC. agent-screens is
for the Linux PC that you already use. [MIT](LICENSE), like t3os.
