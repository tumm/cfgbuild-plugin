#!/bin/sh
# Reports that Claude's turn ended, and whether Claude asked the user something, so cfgbuild can
# remind Claude to leave a card. Prints the server's answer for Claude Code to apply.

# Claude Code reads the hook's stdout as JSON, so nothing else may go there.
exec 2>/dev/null
command -v curl >/dev/null 2>&1 || exit 0

# Kept from the programs this starts.
unset token
token=$CLAUDE_PLUGIN_OPTION_TOKEN
unset CLAUDE_PLUGIN_OPTION_TOKEN

# So that patterns mean the same everywhere, and match any bytes.
LC_ALL=C
export LC_ALL

# The value of field $1 in the JSON $2, quoted or not, if it is a plain word.
word_field() {
  printf '%s' "$2" | awk -v key="\"$1\"" '
    { s = s $0 "\n" }
    END {
      start = 1
      while (1) {
        i = index(substr(s, start), key)
        if (i == 0) exit
        i = start + i - 1
        j = i + length(key)
        while (j <= length(s) && substr(s, j, 1) ~ /[ \t\r\n]/) j++
        if (substr(s, j, 1) == ":") break
        start = i + length(key)
      }
      i = j + 1
      while (i <= length(s) && substr(s, i, 1) ~ /[ \t\r\n]/) i++
      if (substr(s, i, 1) == "\"") i++
      out = ""
      while (i <= length(s)) {
        c = substr(s, i, 1)
        if (c ~ /[A-Za-z0-9_-]/) { out = out c; i++ }
        else break
      }
      printf "%s", out
    }'
}

# The value of a JSON string field, with escapes resolved. With $3, only after that key.
string_field() {
  printf '%s' "$2" | awk -v key="\"$1\"" -v after="${3:-}" '
    { s = s $0 "\n" }
    END {
      if (after != "") {
        a = index(s, "\"" after "\"")
        if (a == 0) exit
        s = substr(s, a)
      }
      start = 1
      while (1) {
        i = index(substr(s, start), key)
        if (i == 0) exit
        i = start + i - 1
        j = i + length(key)
        while (j <= length(s) && substr(s, j, 1) ~ /[ \t\r\n]/) j++
        if (substr(s, j, 1) == ":") break
        start = i + length(key)
      }
      i = j + 1
      while (i <= length(s) && substr(s, i, 1) ~ /[ \t\r\n]/) i++
      if (substr(s, i, 1) != "\"") exit
      i++
      n = length(s)
      out = ""
      esc = 0
      while (i <= n) {
        c = substr(s, i, 1)
        if (esc) {
          if (c == "n") out = out "\n"
          else if (c == "r") out = out "\r"
          else if (c == "t") out = out "\t"
          else if (c == "u") {
            hex = substr(s, i + 1, 4)
            i += 4
            code = 0
            ok = 1
            for (k = 1; k <= 4; k++) {
              d = index("0123456789abcdef", tolower(substr(hex, k, 1)))
              if (d == 0) { ok = 0; break }
              code = code * 16 + d - 1
            }
            if (ok) {
              if (code < 128) out = out sprintf("%c", code)
              else if (code < 2048) out = out sprintf("%c%c", 192 + int(code / 64), 128 + code % 64)
              else out = out sprintf("%c%c%c", 224 + int(code / 4096), 128 + int(code / 64) % 64, 128 + code % 64)
            }
          }
          else out = out c
          esc = 0
          i++
          continue
        }
        if (c == "\\") { esc = 1; i++; continue }
        if (c == "\"") break
        rest = substr(s, i)
        if (match(rest, /^[^"\\]+/)) {
          out = out substr(rest, 1, RLENGTH)
          i += RLENGTH
        } else {
          out = out c
          i++
        }
      }
      printf "%s", out
    }'
}

# The first background task's type, if any.
background_type() {
  printf '%s' "$1" | awk '
    { s = s $0 "\n" }
    END {
      b = index(s, "\"background_tasks\"")
      if (b == 0) exit
      i = b + length("\"background_tasks\"")
      while (i <= length(s) && substr(s, i, 1) ~ /[ \t\r\n]/) i++
      if (substr(s, i, 1) != ":") exit
      i++
      while (i <= length(s) && substr(s, i, 1) ~ /[ \t\r\n]/) i++
      if (substr(s, i, 1) != "[") exit
      i++
      depth = 1
      in_str = 0
      esc = 0
      n = length(s)
      while (i <= n && depth > 0) {
        c = substr(s, i, 1)
        if (in_str) {
          if (esc) esc = 0
          else if (c == "\\") esc = 1
          else if (c == "\"") in_str = 0
        } else if (c == "\"") {
          if (substr(s, i, 6) == "\"type\"") {
            j = i + 6
            while (j <= n && substr(s, j, 1) ~ /[ \t\r\n]/) j++
            if (substr(s, j, 1) == ":") {
              j++
              while (j <= n && substr(s, j, 1) ~ /[ \t\r\n]/) j++
              if (substr(s, j, 1) == "\"") {
                j++
                out = ""
                while (j <= n) {
                  c2 = substr(s, j, 1)
                  if (c2 ~ /[A-Za-z0-9_-]/) { out = out c2; j++ } else break
                }
                printf "%s", out
                exit
              }
            }
          }
          in_str = 1
        } else if (c == "[") depth++
        else if (c == "]") depth--
        i++
      }
    }'
}

input=$(cat)
session=$(word_field session_id "$input")
[ -n "$session" ] && [ -n "$token" ] || exit 0

last=$(string_field last_assistant_message "$input")
active=$(word_field stop_hook_active "$input")
asks=false
case $active in true) ;; *)
  # LC_ALL=C is intentional: index() compares bytes, and the UTF-8 bytes of ？ are unique.
  asks=$(printf '%s' "$last" | awk '
    BEGIN { code = 0; found = 0 }
    {
      line = $0
      if (line ~ /^[ \t]*```/ && line !~ /^[ \t]*```.*```/) { code = !code; next }
      if (line ~ /^[ \t]*~~~/ && line !~ /^[ \t]*~~~.*~~~/) { code = !code; next }
      if (code) next
      gsub(/`[^`]*`/, "", line)
      gsub(/https?:\/\/[^ \t]*[^ \t?]/, "", line)
      if (index(line, "?") > 0 || index(line, "？") > 0) found = 1
    }
    END { print found ? "true" : "false" }')
  ;;
esac
background=$(background_type "$input")

answer=$(printf 'Authorization: Bearer %s\n' "$token" |
  curl --silent --max-time 4 --header @- \
    --header 'Content-Type: application/json' \
    --header 'Accept: application/json, text/event-stream' \
    --data '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"report_run","arguments":{"session":"'"$session"'","event":"stop","messages":true,"background":"'"$background"'","asks":'"$asks"'}}}' \
    https://cfgbuild.com/mcp) || exit 0
result=$(printf '%s\n' "$answer" | sed -n 's/^data: *\({.*"result":{.*}}\)$/\1/p' | tail -n 1)
[ -n "$result" ] || result=$answer
text=$(string_field text "$result" content)
[ -n "$text" ] || exit 0
case $text in '{'*) printf '%s\n' "$text" ;; esac
exit 0
