# Running the check scripts

On the owner's machine, `shguard` (a guard on Claude's Bash commands) refuses
`bash scripts/<name>.sh` from Claude, subagents included. Don't run the script
by its path (`scripts/<name>.sh`) instead: that is the same command routed
around the refusal.

The pre-commit hook runs each of the four scripts on a plain `git commit` only
when a staged file matches that job's `glob` in `lefthook.yaml`. The commit is
the check for the jobs that ran; report the hook's output and name any skipped
job. When the commit skips a script you need, or for a run outside a commit
such as a mutation trial, hand the user the command.
