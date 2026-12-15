# Validation notes

## Scope

The checker is a pre-flight guard for configuration that feeds SQLite backup
jobs. It is deliberately line-oriented: each non-empty line is either a table
header, a key/value pair, or a comment. The goal is fast rejection of malformed
profiles before a backup process starts.

## Duplicate key model

Keys are normalised per table. The root table is tracked separately from named
tables, and array tables receive an instance counter so repeated `[[job]]`
blocks may reuse the same keys.

- root keys use an empty table prefix
- `[table]` keys share one namespace
- `[[table]]` keys are scoped to each array element
- dotted keys are compared after normalising quoted and bare parts

Quoted and bare key parts are treated as equivalent after normalisation, so
`owner.name` and `owner."name"` collide in the same table.

The first occurrence is stored and later duplicates are reported with the file
and line number.

## Value grammar

Supported scalar forms include basic strings, literal strings, booleans,
integers, floats, dates, times, and datetimes. Arrays and inline tables are
checked for outer delimiters only; this is enough to catch truncated values in
hand-edited configuration.

## Failure policy

A file is rejected at the first structural error. This keeps output stable for
scripts and avoids cascading messages. Exit codes are 0 for valid input, 1 for
invalid or unreadable input, and 2 for usage errors.

## Test matrix

The shell test harness covers a valid fixture, duplicate root keys, invalid key
syntax, invalid scalar values, repeated array tables, quiet mode, and a missing
file. Run it with `tests/run.sh`.
