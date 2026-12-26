# agent-screens

**Did your user ask you to set this up, change it or remove it on their PC? Follow
[SETUP.md](SETUP.md).** The rest of this file is for changes to this repo.

- `bin/agent-screens`: the daemon, the MCP server and the command. Python 3.10, standard library only.
- `share/shell.sh`: the shell hook. It must work in bash and zsh and print nothing.
- `share/bus.conf`: the message bus of a screen.
- `systemd/agent-screens.service`: the user service.
- Test with `bash tests/test.sh`. Keep SETUP.md and README.md in step with the code.
- Never commit names, addresses, passwords or paths from a real PC.
