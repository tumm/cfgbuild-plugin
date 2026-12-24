#!/bin/sh
# Tells cfgbuild that this session closed. Claude Code has already disconnected from cfgbuild
# by then, so this sends the report itself. It sends the session's id and nothing else.
session=$(sed -n 's/.*"session_id" *: *"\([A-Za-z0-9_-]*\)".*/\1/p' | head -n 1)
[ -n "$session" ] && [ -n "$CLAUDE_PLUGIN_OPTION_TOKEN" ] || exit 0
command -v curl >/dev/null 2>&1 || exit 0

# The token goes in through a pipe, so it never shows in the list of running programs.
printf 'Authorization: Bearer %s\n' "$CLAUDE_PLUGIN_OPTION_TOKEN" |
  curl --silent --max-time 3 --output /dev/null --header @- \
    --header 'Content-Type: application/json' \
    --header 'Accept: application/json, text/event-stream' \
    --data '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"report_run","arguments":{"session":"'"$session"'","event":"end"}}}' \
    https://cfgbuild.com/mcp
exit 0
