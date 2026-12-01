# The cloud environment

Every cloud session on this repository, both label routines'
(`docs/agents/label-routine.md`) included, starts in the claude.ai cloud
environment "parun" (`env_01NJhY7oBkWmf9enJzj655dH`). Its setup script is the
bootstrap below, which runs `script/cloud-setup.sh` from the checkout of the
default branch: change that script by PR alone. A change to the bootstrap
changes the environment, through the `update_environment` tool (or its
settings page on claude.ai), and the text below verbatim, in the same PR.

The script's result is kept as a snapshot for about a week, and only when the
script finishes within about five minutes: a session's toolchain can be that
old, and its checkout is still current. An edit to either takes effect the
next time a container is built fresh.

## The bootstrap

```bash
#!/usr/bin/env bash
exec bash parun/script/cloud-setup.sh
```
