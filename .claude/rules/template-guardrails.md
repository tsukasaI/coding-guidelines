# Editing lefthook config files

On the owner's machine, Claude cannot write `templates/lefthook.yaml.example`
or `lefthook.yaml`: a PreToolUse hook blocks Edit/Write on lefthook config
files, matched by file name in any directory, and the Bash sandbox, `!`
commands included, denies writing them.

To change one, write the complete new file under the scratchpad, with a name
that does not contain `lefthook`, and have the owner copy it over the original
with `cp` in a terminal outside Claude Code. Then stage it with
`git add <file>` and check that `git diff --cached <file>` shows the intended
change; empty output means nothing is staged.

Don't hand over a unified diff: miscounted hunks fail with "corrupt patch", and
a diff whose hunks match the file can still fail with "patch does not apply".
