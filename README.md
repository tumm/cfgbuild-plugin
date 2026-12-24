# cfgbuild for Claude Code

The Claude Code plugin for [cfgbuild](https://cfgbuild.com), an issue tracker. With it, Claude can
read and update your issues, cfgbuild shows when Claude is working or waiting for you, and you can
answer Claude from the issue.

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
| Claude has used a tool | The tool's name and, from a subagent, the subagent's id as well |
| The tools Claude called at once have all run or been refused | That this happened and, from a subagent, its id, but not which tools |
| Claude Code asks for permission, also for a question or a plan | The tool's name and its whole input, such as the command, the file edit, the plan or the question, and from a subagent its id |
| Claude changes an issue | The issue's key and new status as well |
| Claude stops while something still runs in the background | What kind of task it is as well |

Apart from what is part of a permission request, the hooks never send your prompts, commands, file
names, file contents or the conversation. Claude itself decides what it writes in an issue or a
comment, as you ask it to.

## Permission requests

From version 1.1.0, commands that need permission reach cfgbuild, so that you can answer on the
issue Claude works on. The prompt in Claude Code stays. In **Settings → Agents** you choose who can
answer for each connection: Nobody, Only me or Teammates too.

The request is sent also in a session without an issue and with a connection set to Nobody. The
server then drops it without storing or logging it. Otherwise the server stores it. Only those who
may answer see what was asked. Once it is answered in cfgbuild, everyone in the workspace can see
the tool's name, who answered, how and when. What was asked never shows in the Inbox, the history or
the logs, and the apps don't get it in the background. What is approved, rejected or answered in
cfgbuild is kept for the run's record until the organization is deleted. A request that ends any
other way loses what was asked at once. A request waits for up to an hour. After that, or if
cfgbuild can't be reached, only the prompt in Claude Code is left. A request over 100 KB, or one
that cfgbuild can't show exactly, can only be answered in Claude Code.

## Update

In the repository where you installed it, run
`claude plugin update cfgbuild@cfgbuild --scope local`, then restart Claude Code.

## The files

- `.claude-plugin/plugin.json`: the plugin's name, version and the question for the token
- `.mcp.json`: the connection to cfgbuild
- `hooks/hooks.json`: what is sent, and when
- `hooks/end.sh`: reports that a session closed
- `skills/issues/SKILL.md`: how Claude works on an issue
