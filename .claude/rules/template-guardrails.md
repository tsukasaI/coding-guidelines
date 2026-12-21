# Editing `lefthook*` files

`templates/lefthook.yaml.example` and `lefthook.yaml` cannot be written from
Claude: a PreToolUse hook blocks Edit/Write on any `lefthook*` file, and the
Bash sandbox, `!` commands included, denies writing them. To change one,
write the complete new file under the scratchpad, with a name that does not
contain `lefthook` (the hook matches the file name in any directory), and have
the owner copy it
over the original with `cp` in a terminal outside Claude Code, then check
the staged result with `git diff --cached <file>`. Don't hand over a unified
diff: miscounted hunks fail with "corrupt patch", and a diff whose hunks match
the file can still fail with "patch does not apply".
