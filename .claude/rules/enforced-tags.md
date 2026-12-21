# `(enforced: ...)` tags

`scripts/check-enforced-tags.sh` reads the tags in `languages/`, `frontend/`,
`patterns/` and `principles.md`. It treats each backticked, identifier-shaped
token inside an `(enforced: ...)` tag as a rule name that must exist in a
template. A rule whose only oxlint, ESLint or cargo entries are off or allow
counts as missing. `templates/...` paths are skipped, and the script's comments
list the other exceptions.

In a tag you add, put only the enforcing rule names inside the parentheses;
write any explanation, and any name that is deliberately NOT enforced, after
the closing parenthesis. For example, a tag that names
`clippy::missing_errors_doc` to explain why it stays off fails pre-commit with
"missing: clippy::missing_errors_doc". Existing tags with an explanation or a
`templates/...` path inside are valid; leave them as they are.
