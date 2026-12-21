# `(enforced: ...)` tags

`scripts/check-enforced-tags.sh` treats each backticked, identifier-shaped token
inside an `(enforced: ...)` tag as a rule name that must exist in a template. An
oxlint, ESLint or cargo entry set to off or allow counts as missing;
`templates/...` paths are skipped, and the script's comments list the other
exceptions. Put only
the enforcing rule names inside the parentheses; write any explanation, and
any name that is deliberately NOT enforced, after the closing parenthesis.
For example, a tag that names `clippy::missing_errors_doc` to explain why it
stays off fails pre-commit with "missing: clippy::missing_errors_doc".
