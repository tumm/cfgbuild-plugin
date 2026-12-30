#!/bin/sh
# Waits, once Claude's turn has ended, for an answer to what Claude left in cfgbuild, or a message. It then
# writes one sentence and exits with code 2, which makes Claude Code wake the session. It sends
# the session's id and one of its own, and never says what was asked, answered or written.

# Claude Code shows Claude whatever stands on stderr, so nothing but the sentence may go there.
exec 3>&2 2>/dev/null

# `claude -p` and the like would not exit before this does. Waking isn't supported on Windows.
case $CLAUDE_CODE_ENTRYPOINT in sdk-*) exit 0 ;; esac
case $(uname -s) in MINGW* | MSYS* | CYGWIN*) exit 0 ;; esac
command -v curl >/dev/null || exit 0

# Kept from the programs this starts.
unset token
token=$CLAUDE_PLUGIN_OPTION_TOKEN
unset CLAUDE_PLUGIN_OPTION_TOKEN

# So that patterns mean the same everywhere, and match any bytes.
LC_ALL=C
export LC_ALL

# The value of field $1 in the JSON $2, if it is a plain word. Quotes inside a text are escaped
# there, so no text can pass for a value.
field() {
  printf '%s\n' "$2" | sed -n 's/.*"'"$1"'" *: *"\([A-Za-z0-9_-]*\)".*/\1/p' | head -n 1
}

input=$(cat)
session=$(field session_id "$input")
[ -n "$session" ] && [ -n "$token" ] || exit 0

waiter=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
[ "${#waiter}" -eq 32 ] || exit 0

# The server must hear once that this script is new, and takes over from an older one.
new=',"first":true'
case $(field source "$input") in
  resume | clear) new="$new"',"reopened":true' ;;
esac
input=

# Asks the server to wake this session when an issue is assigned to it. Older servers refuse
# the field with -32602, and then the script goes on without it.
pickup=',"pickup":true'

# Whether this script runs, and still under Claude Code, which started it. Not every system has a
# `ps` that can tell. It is needed for those that have ended and linger until they are collected:
# this script shows as Z then, and Claude Code's children have another parent.
here() {
  kill -0 "$PPID" && kill -0 "$$" || return 1
  set -- $(ps -o ppid= -o stat= -p "$$")
  case $2 in Z*) return 1 ;; esac
  [ -z "$1" ] || [ "$1" = "$PPID" ]
}

# Calls the server, and prints its answer and, on a line of its own, the status. The call ends
# within a few seconds of this script or Claude Code, however they end, as another process
# watches them. Neither needs a file.
call() {
  # The token goes in through a pipe, so it never shows in the list of running programs.
  printf 'Authorization: Bearer %s\n' "$token" |
    curl --silent --max-time 330 --header @- \
      --header 'Content-Type: application/json' \
      --header 'Accept: application/json, text/event-stream' \
      --data '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"wait_run","arguments":{"session":"'"$session"'","waiter":"'"$waiter"'"'"$new""$pickup"'}}}' \
      --write-out '\n%{http_code}' \
      https://cfgbuild.com/mcp &
  curl=$!
  while sleep 4 && kill -0 "$curl"; do
    here || { kill "$curl"; break; }
  done >/dev/null &
  watch=$!
  wait "$curl"
  status=$?
  kill "$watch"
  return "$status"
}

# One call, and what it means: 10 to end, 11 to call again, 12 that it failed, 13 that Claude
# has been told, and 14 to retry without `pickup` on an older server.
ask() {
  # An answer counts only if all of it came. Nothing that outlives the call may keep the
  # script's stderr open: Claude Code can wait for that before it wakes the session.
  answer=$(exec 3>&-; call) || return 12
  # A server that doesn't know this call never will: it is older than this script.
  error=$(printf '%s\n' "$answer" | sed -n 's/^\(data: *\)\{0,1\}{.*"error":{.*"code":\(-[0-9]*\).*}}$/\2/p' | tail -n 1)
  case $error in
    -32601) return 10 ;;
    # An older server doesn't take the pickup field. Call again without it, and not again.
    -32602) [ -n "$pickup" ] && return 14; return 10 ;;
  esac
  # The status is the last line.
  case $answer in
    *'
200') ;;
    *'
401' | *'
403') return 10 ;;
    *) return 12 ;;
  esac
  # An error has no result. The result is JSON inside a text, so its quotes are escaped.
  result=$(printf '%s\n' "$answer" | sed -n 's/^data: *\({.*"result":{.*}}\)$/\1/p' | tail -n 1 | sed 's/\\"/"/g')
  [ -n "$result" ] || return 12
  case $(field wait "$result") in
    again) return 11 ;;
    wake) ;;
    *) return 10 ;;
  esac
  issue=$(field issue "$result")
  read=$(field read "$result")
  printf '%s\n' "$issue" | grep -Eq '^[A-Za-z0-9]+-[0-9]+$' || return 10
  case $read in
    get_answers | get_document | get_messages)
      printf 'cfgbuild: %s has news for you. Read it with %s.\n' "$issue" "$read" >&3 ;;
    get_issue)
      printf 'cfgbuild: %s was assigned to you. Read it with get_issue, then move it to ' "$issue" >&3
      printf "In Progress or comment why you can't take it.\n" >&3 ;;
    *) return 10 ;;
  esac
  return 13
}

# Some shells put this signal off until what they wait for has ended, unless it is a `wait`.
trap 'exit 130' INT

# Waits before the next call. The first three times it is about 5 seconds, and then longer, up to
# about a minute, each a little different, so that not all scripts return at the same second.
rest() {
  rests=$((rests + 1))
  [ "$rests" -gt 3 ] && pause=$((pause * 2))
  [ "$pause" -gt 60 ] && pause=60
  random=$(od -An -N1 -tu1 /dev/urandom | tr -d ' \n')
  left=$((pause + ${random:-0} % (pause / 4 + 2)))
  while [ "$left" -gt 0 ] && here; do
    step=4
    [ "$left" -lt 4 ] && step=$left
    sleep "$step" >/dev/null 3>&-
    left=$((left - step))
  done
}

# The last call has ended by the time Claude Code would stop this, after 12 hours.
end=$(($(date +%s) + 43200 - 330))
rests=0
pause=5
while here && began=$(date +%s) && [ "$began" -lt "$end" ]; do
  ask >/dev/null &
  wait "$!"
  case $? in
    10) exit 0 ;;
    14) pickup= ;;
    11)
      new=
      if [ $(($(date +%s) - began)) -ge 30 ]; then
        rests=0
        pause=5
      else
        # The server waits for minutes before it says so. If it doesn't, something is wrong.
        rest
      fi
      ;;
    13) exit 2 ;;
    *)
      # Only the server ends older scripts, so without it they would pile up. Calls are counted
      # and not time, so that this goes on after the computer has slept.
      [ -n "$new" ] && [ "$rests" -ge 14 ] && exit 0
      rest
      ;;
  esac
done
exit 0
