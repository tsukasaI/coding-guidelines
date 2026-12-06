---
paths:
  - "**/*.go"
  - "**/go.mod"
---

# Go

Specializes `principles.md` for Go. Baseline: current stable Go, modules only.

## Project layout

- Follow go.dev/doc/modules/layout. Start flat: a small module SHOULD be a
  single package at the repo root. Split packages only when a boundary is real.
- Binaries live in `cmd/<name>/main.go`; one directory per binary. A module
  with a single binary and little shared code MAY keep `main.go` at the root.
- Code that must not be imported by other modules goes in `internal/`. Default
  new packages to `internal/` and promote them deliberately.
- NEVER create a `pkg/` directory. It is not part of the official layout and
  adds a meaningless path segment. (enforced: `go-layout-ban` lefthook job on
  the `pkg/**` glob; `depguard` bans import paths, not directory names, so it
  cannot catch this. See `templates/lefthook.yaml.example`.)
- Package names MUST be short, lower-case, singular nouns (`order`, not
  `orders`, `orderutils`, `common`, `helpers`). Name packages after what they
  provide, not what they contain.
- NEVER stutter: `order.Service`, not `order.OrderService`. (enforced:
  `revive.exported`)

Ref: Organizing a Go module (https://go.dev/doc/modules/layout); Google Go
Style Guide, package names
(https://google.github.io/styleguide/go/decisions#package-names).

## Composition and dependency injection

- Per principles.md "Composition root": constructors are plain functions,
  `NewServer(cfg Config, store OrderStore) *Server`, and wiring happens in
  `main` (or a `run(ctx, args)` it delegates to). NEVER wire in `init` either.
- Code-generated wiring (`google/wire`) MAY be considered only when the
  dependency graph is too large to wire by hand (say, `run` constructs 30+
  dependencies and their ordering is a recurring source of edits), and note that
  google/wire itself is archived and unmaintained (`patterns/tooling.md`
  "Tool status"). In practice: restructure the graph before reaching for a
  tool.
- NEVER use package-level mutable state (global `var db *sql.DB`, registries
  mutated in `init`). Pass dependencies explicitly. Why: globals create hidden
  coupling and order-dependent bugs, and make parallel tests impossible.
  (enforced: `gochecknoglobals`, `gochecknoinits`)
- `context.Context` MUST be the first parameter of any function that does I/O
  or can block: `func (s *Server) Get(ctx context.Context, id ID)`. NEVER
  store a context in a struct field. (enforced: `revive.context-as-argument`,
  `containedctx`)

```go
// Bad: hidden global, wired nowhere
var store = postgres.NewStore(os.Getenv("DSN"))

// Good: composition root wires everything explicitly
func main() {
    if err := run(context.Background()); err != nil {
        log.Fatal(err)
    }
}

func run(ctx context.Context) (err error) {
    ctx, stop := signal.NotifyContext(ctx, os.Interrupt, syscall.SIGTERM)
    defer stop()

    cfg, err := config.Load() // parse env once, here
    if err != nil {
        return fmt.Errorf("load config: %w", err)
    }
    store, err := postgres.NewStore(ctx, cfg.DSN)
    if err != nil {
        return fmt.Errorf("open store: %w", err)
    }
    defer func() { err = errors.Join(err, store.Close()) }()
    srv := &http.Server{
        Addr:              cfg.Addr,
        Handler:           http.TimeoutHandler(api.NewServer(cfg.API, store), 25*time.Second, "request timed out"),
        ReadHeaderTimeout: 5 * time.Second,
        ReadTimeout:       10 * time.Second,
        WriteTimeout:      30 * time.Second,
        IdleTimeout:       2 * time.Minute,
    }

    errc := make(chan error, 1)
    go func() { errc <- srv.ListenAndServe() }()
    select {
    case err := <-errc:
        return fmt.Errorf("serve: %w", err)
    case <-ctx.Done():
        stop() // a second signal now kills the process instead of waiting
    }
    shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
    defer cancel()
    if err := srv.Shutdown(shutdownCtx); err != nil { // timeouts and drain: patterns/http.md
        return fmt.Errorf("shutdown: %w", err)
    }
    return nil
}
```

Do not wrap streaming routes (SSE, `http.Flusher`, WebSocket) in
`http.TimeoutHandler`: it buffers the response. Give them a middleware that
applies `context.WithTimeout(r.Context(), d)` instead.

Ref: Google Go Style Guide, "Global state"
(https://google.github.io/styleguide/go/best-practices); Go Code Review
Comments, contexts (https://go.dev/wiki/CodeReviewComments).

## Interfaces (ports)

- Interfaces MUST be defined in the package that *consumes* them, not the
  package that implements them. The implementing package returns concrete
  types (usually pointers to structs); callers narrow to the interface they
  need. This is the Go form of "consumer owns the port".
- Keep interfaces small — one to three methods. Compose small interfaces
  rather than growing one.
- NEVER define an interface before there is a consumer that needs the
  abstraction (a second implementation, or a test fake at a genuine seam).
  "Might need to mock it later" is not a consumer.

```go
// Bad: producer-side, exhaustive interface next to the implementation
package postgres
type Store interface { /* 14 methods mirroring the struct */ }

// Good: consumer defines exactly what it uses
package api
type OrderStore interface {
    Order(ctx context.Context, id order.ID) (order.Order, error)
    Save(ctx context.Context, o order.Order) error
}
func NewServer(cfg Config, store OrderStore) *Server { ... }
```

Ref: Go Code Review Comments, interfaces
(https://go.dev/wiki/CodeReviewComments); Google Go Style Guide, interfaces
(https://google.github.io/styleguide/go/decisions).

## Domain modelling

- Wrap boundary primitives in defined types: `type UserID string`,
  `type Cents int64`. Conversions are explicit, so mixed-up arguments become
  compile errors.
- Per principles.md "Parse, don't validate": enforce invariants in
  constructors that return `(T, error)`; unexported fields keep other
  packages from forging values. The zero value stays
  obtainable regardless (`var e Email`, zero-valued struct fields) — make it
  valid, or treat zero as invalid and check for it where zeros can leak in
  (decoding, forgotten field initialization).

```go
// Good: parse once at the boundary, trust the type afterwards
type Email struct{ s string }

func ParseEmail(raw string) (Email, error) {
    if !strings.Contains(raw, "@") {
        return Email{}, fmt.Errorf("parse email %q: missing @", raw)
    }
    return Email{s: raw}, nil
}
```

- Go has no sum types. Model closed variants with a small sealed interface
  (unexported method) and a type switch, or a defined constant type with
  `iota`. Do not simulate inheritance with struct embedding.

```go
// Good: sealed — only this package can add variants
type OrderState interface{ orderState() }

type Pending struct{}
type Shipped struct{ At time.Time }

func (Pending) orderState() {}
func (Shipped) orderState() {}

// Bad: exported marker method — any package can implement it,
// so a type switch over the variants can never be exhaustive
type OrderState interface{ OrderState() }
```
- Domain packages MUST NOT import `net/http`, `database/sql`, or any driver;
  adapters convert between wire/storage representations and domain types.
  (enforced: `depguard`; the `files:` glob in
  `templates/golangci.yaml.example` is a starting point that must be
  customized to this project's real adapter/transport package names,
  depguard scopes by path pattern, not by architectural role)

Ref: Go spec, type definitions (https://go.dev/ref/spec#Type_definitions);
Effective Go, embedding (https://go.dev/doc/effective_go#embedding); Parse,
don't validate (https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/).
The sealed-interface pattern and the `depguard` scoping are house rules.

## Error handling

- Errors are values. Handle every error: return it, act on it, or — rarely
  and with a comment — explicitly discard with `_`. NEVER silently drop one.
- Wrap with `%w` when adding context, so callers can use `errors.Is`/`errors.As`:
  `fmt.Errorf("load order %s: %w", id, err)`. Add context that the caller
  doesn't already have; do not repeat the callee's words. (enforced:
  `errorlint`)
- Error strings MUST be lower-case and unpunctuated (they get wrapped).
  (enforced: `revive.error-strings`)
- Expected, branchable failures get sentinel errors (`var ErrNotFound =
  errors.New("not found")`) or dedicated error types; callers branch with
  `errors.Is`/`errors.As`, NEVER by string matching. (enforced, partial:
  `errname` covers sentinel naming; `errorlint` (above) also flags `==`
  comparisons and type assertions against wrapped errors. Neither catches a
  stray `strings.Contains(err.Error(), ...)`, code review still has to.)
- Per principles.md "Errors as values" (translate at boundaries): adapters
  map `sql.ErrNoRows` to `order.ErrNotFound`; driver errors MUST NOT escape
  the adapter.
- Handle an error exactly once: return it and log at the top, NEVER
  log-and-return (see anti-pattern 3).
- `panic` is for programmer errors only (broken invariant, impossible branch).
  NEVER panic on bad input or I/O failure. Do not use `recover` as a general
  try/catch; a top-level HTTP handler recovery middleware is the exception.

```go
// Bad: log-and-return, no wrapping, string branching upstream
if err != nil {
    log.Printf("db error: %v", err)
    return err
}

// Good — service: wrap with context, pass the error up
func (s *Service) Get(ctx context.Context, id order.ID) (order.Order, error) {
    o, err := s.store.Order(ctx, id)
    if err != nil {
        return order.Order{}, fmt.Errorf("get order %s: %w", id, err)
    }
    return o, nil
}

// Good — HTTP handler: translate the known domain error to the protocol
o, err := svc.Get(r.Context(), id)
if errors.Is(err, order.ErrNotFound) {
    http.Error(w, "order not found", http.StatusNotFound)
    return
}
```

Ref: Working with Errors in Go 1.13 (https://go.dev/blog/go1.13-errors); Go
Code Review Comments, error strings and handle errors
(https://go.dev/wiki/CodeReviewComments); Google Go Style Guide, errors
(https://google.github.io/styleguide/go/decisions#errors).

## Testing

- Test files live next to the code. Prefer the external test package
  (`package order_test`) so tests exercise only the exported API. Use the
  internal package form only for genuinely unexported algorithms, named
  `<name>_internal_test.go` so `testpackage` recognizes the exception (its
  default `skip-regexp` matches `(export|internal)_test\.go`). (enforced:
  `testpackage`)
- Use table-driven tests with subtests for input/output matrices. Call
  `t.Parallel()` in the outer test and in each subtest closure unless a test
  genuinely can't run concurrently (say why in a comment). (enforced,
  partial: `paralleltest`/`tparallel` flag a missing call, not whether
  concurrency is actually safe)

```go
func TestParseEmail(t *testing.T) {
    t.Parallel()
    tests := []struct {
        name    string
        in      string
        wantErr bool
    }{
        {"valid", "a@b.co", false},
        {"missing at", "abc", true},
    }
    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            t.Parallel()
            _, err := ParseEmail(tt.in)
            if gotErr := err != nil; gotErr != tt.wantErr {
                t.Fatalf("ParseEmail(%q) error = %v, wantErr %v", tt.in, err, tt.wantErr)
            }
        })
    }
}
```

- Per principles.md "Testing policy": fakes are an in-memory `OrderStore`
  with real map-backed behavior; prefer real implementations over fakes when
  cheap (real `bytes.Buffer`, real filesystem via `t.TempDir()`).
- Mark helpers with `t.Helper()`. (enforced: `thelper`) Use `t.Cleanup` over
  deferred teardown in helpers. Use `t.Context()` for test-scoped contexts.
- On failure, report the input, got, and want (`got X, want Y`). Test failures
  are for humans debugging; make them self-explanatory.
- NEVER make test order matter, and NEVER share mutable package-level state
  between tests — that is the other reason globals are banned. (enforced,
  partial: `paralleltest` and `tparallel` catch missing `t.Parallel()`, not
  the shared-state case itself; code review still has to catch that.)

Ref: Google Go Style Guide, best practices, test doubles
(https://google.github.io/styleguide/go/best-practices); Go Test Comments
(https://go.dev/wiki/TestComments).

## Tooling

- `gofumpt` MUST replace `gofmt`: a strict superset (20+ extra rules) that
  stays backwards-compatible — a `gofumpt`-formatted file always passes
  plain `gofmt` too, so adopting it is a one-time no-churn switch.
- `golangci-lint` v2 config MUST use `linters.default: none` with an
  explicit `enable:` list, not `default: all` with disables. An explicit
  list is auditable; a broad default with exclusions silently changes scope
  on every golangci-lint upgrade. `gofumpt` is a *formatter* in v2
  (`formatters.enable`), not a linter, it cannot appear in `linters.enable`.
  The full current list, including the architectural-rule linters below, is
  `templates/golangci.yaml.example`.
- v2 merged `gosimple` and `stylecheck` into `staticcheck`; do not enable
  them separately. `staticcheck` does NOT default to its full check set,
  `settings.staticcheck.checks: ["all"]` must be explicit (the template
  subtracts only ST1000, see next bullet).
- A doc comment goes on an exported name only when its signature doesn't
  already tell the caller what they need; no lint requires one. The template
  excludes only the missing-comment findings (revive's "should have comment
  ... or be unexported" and "should have a package comment" texts,
  staticcheck ST1000), not golangci-lint's whole `comments` preset:
  a comment that exists is still checked for form. General comment policy:
  `comments.md`.
- `linters.settings.govet.enable: [shadow]` catches shadowed variables. Keep it
  enabled per the maximal-strictness stance; suppress a single case with
  `//nolint:govet` plus a reason (see `nolintlint` below), don't disable
  the check.
- The pre-commit hook fails on any reported issue, not just ones above a
  severity threshold, see "Maximal strictness stance" in
  `patterns/tooling.md`.
- Suppressions (`//nolint:...`) MUST carry a reason
  (`//nolint:errcheck // reason`). Why: a suppression without a readable
  reason cannot be reviewed or expired. (enforced: `nolintlint` with
  `require-explanation: true` set; the linter's default is false, so
  enabling `nolintlint` alone does not require a reason)

Ref: golangci-lint configuration, v2 configuration model
(https://golangci-lint.run/docs/configuration/); gofumpt
(https://github.com/mvdan/gofumpt).

## Anti-patterns AI agents produce in Go

1. **Interface-first cargo cult**: an interface for every struct, defined
   producer-side, with one implementation and a generated mock. Delete the
   interface; depend on the concrete type until a consumer needs a seam.
2. **Java-shaped layouts**: `pkg/`, `models/`, `services/`, `controllers/`,
   `utils/`. Go packages are named by what they provide (`order`, `postgres`,
   `api`), not by structural role.
3. **Log-and-return** (often at every layer): each error appears N times in
   logs with no decision made anywhere. Wrap with `%w` and return; log once
   at the top of the call chain.
4. **Goroutines without lifecycle**: `go func(){...}()` with no context
   cancellation, no way to wait, no error path. Every goroutine needs an
   owner: pass `ctx`, wait via `sync.WaitGroup`/`errgroup.Group`, and return
   its error.
5. **Premature `%v`/`interface{}`/`any` generics**: reaching for `any` and
   reflection (or type parameters) where a concrete type or a small interface
   works. Write the concrete version first.
6. **Dropping the error of a deferred `Close`/`Flush` on a write path**:
   `defer f.Close()` on a file or buffered writer discards the error that
   reports the data never reached disk. On write paths, close explicitly and
   return its error (or join it into the named return in the defer).
