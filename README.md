# cfgbuild for Claude Code

The Claude Code plugin for [cfgbuild](https://cfgbuild.com), an issue tracker. With it, Claude can
read and update your issues, and cfgbuild shows when Claude is working or waiting for you.

These are the files that cfgbuild.com hands out, shown here so that you can read them before you
install. Changes are copied here from cfgbuild's own repository. Other cfgbuild servers hand out
the same plugin with their own address in it.

## Install

In cfgbuild, open **Settings → Agents**, create a token and run the command shown there in the
repository Claude works in. It covers that repository and its worktrees, and nothing else. Claude
Code keeps the token in its credential store.

## What it sends

| When | What |
|---|---|
| Claude uses a cfgbuild tool | What Claude reads or writes there, such as a comment |
| You send a prompt, Claude uses a tool, asks for permission, stops, fails or is interrupted, or the session closes | The session's id and which of these happened |
| Claude changes an issue | The issue's key and new status as well |
| Claude stops while something still runs in the background | What kind of task it is as well |

The hooks never send your prompts, commands, file names, file contents or the conversation.
Claude itself decides what it writes in an issue or a comment, as you ask it to.

## The files

- `.claude-plugin/plugin.json`: the plugin's name, version and the question for the token
- `.mcp.json`: the connection to cfgbuild
- `hooks/hooks.json`: what is reported, and when
- `hooks/end.sh`: reports that a session closed
- `skills/issues/SKILL.md`: how Claude works on an issue
