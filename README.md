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
| You send a prompt, Claude uses a tool, asks for permission, fails or is interrupted, or the session closes | The session's id and which of these happened |
| Claude stops | The session's id, whether its last message asked you something, and what kind of background task still runs, if any |
| Claude is about to use `leave_for_user`, `get_answers`, `get_messages` or `save_document` | The session's id, the tool's name, the issue's key and, from a subagent, its id |
| Claude's turn has ended, or a session is opened again | From the script that waits for your answer or message: the session's id, a random id of its own, whether it has just started and whether the session was opened again |
| You send a prompt, Claude's turn or a batch of tools ends, or Claude changes an issue | That this plugin can pass messages on as well |
| Claude is about to run a command, change a file or start a subagent | The session's id, the tool's name and, from a subagent, its id |
| Claude has used a tool | The tool's name and, from a subagent, the subagent's id as well |
| The tools Claude called at once have all run or been refused | That this happened and, from a subagent, its id, but not which tools |
| Claude Code asks for permission, also for a question or a plan | The tool's name and its whole input, such as the command, the file edit, the plan or the question, and from a subagent its id |
| Claude changes an issue | The issue's key and new status as well |
| Claude stops while something still runs in the background | What kind of task it is as well |

Apart from what is part of a permission request, the hooks never send your prompts, commands, file
names, file contents or the conversation. Claude itself decides what it writes in an issue or a
comment, as you ask it to.

## What it changes

When you send a prompt, cfgbuild may answer with a name for the session: the key and title of the
issue Claude works on, such as `[ENG-12] Fix the parser`. It does so once for each issue the session
takes up, or leaves something on while it works on no other. When there is an answer, an approval or
a message that Claude hasn't read, it also tells Claude which issue has news and which tool reads it.
For messages it does so while Claude works, too. When Claude stops after asking you something without
leaving a card, cfgbuild reminds it to leave one with `leave_for_user`.

When you assign an issue to Claude in cfgbuild, the session that is told of it can't run commands,
change files or start subagents until Claude has moved the issue to In Progress, or commented on it
why it can't take it. This is from version 1.6.0. Other sessions are never held, and if cfgbuild
doesn't answer within two seconds, the tool runs.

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

## Answers after Claude has stopped

From version 1.2.0, Claude can leave a question, or tasks only a person can do, on the issue before
it ends its turn. Everyone in the workspace can read them. Those who can answer the connection answer
there. A script waits for that for up to 12 hours while Claude Code is open, and then wakes the
session. It does the same when a design or plan is approved by someone who can answer the
connection. It gets only the issue's key and the name of the tool to read the news with, never the
question or the answer.

If the session was closed, Claude is told when you open it again. If it is open but no script waits
any more, such as after the 12 hours, Claude is told at your next prompt. On Windows, and with
`claude -p` or the Agent SDK, it is always told at the next prompt.

When Claude Code asks about `leave_for_user` and `get_answers`, choose "always allow". Otherwise
Claude can't leave a question, or read your answer, until someone allows it.

Cards and answers are kept until the organization is deleted. Cards that ended without an answer are
deleted after a day.

## Messages while Claude works

From version 1.3.0, you can write to Claude on the issue it works on. Claude hears of it after the
tools it is using now, or is woken if its turn has ended, and reads it with `get_messages`: choose
"always allow" for that one too. A message never counts as an approval. Who can send follows the same
choice in **Settings → Agents**. If you let teammates answer before messages existed, they can't send
until you agree there. Everyone in the workspace can read messages, and they are kept until the
organization is deleted.

So that a message can wake it, a session that works on an issue waits after every turn, for up to 12
hours while Claude Code is open. A session without an issue doesn't.

## Update

In the repository where you installed it, run
`claude plugin update cfgbuild@cfgbuild --scope local`, then restart Claude Code. If the plugin was
installed without the marketplace, run the install command from **Settings → Agents** again.

## The files

- `.claude-plugin/plugin.json`: the plugin's name, version and the question for the token
- `.mcp.json`: the connection to cfgbuild
- `hooks/hooks.json`: what is sent, and when
- `hooks/end.sh`: reports that a session closed
- `hooks/stop.sh`: reports that a turn ended and whether Claude asked you something
- `hooks/wait.sh`: waits for an answer, an approval or a message, and wakes Claude
- `skills/issues/SKILL.md`: how Claude works on an issue
