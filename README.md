# tomlcheck

Validate TOML files before a SQLite backup job reads them. The checker reports duplicate keys with file and line context and exits non-zero on malformed input.

```sh
bin/tomlcheck config/backup.toml
```

Run the shell tests with:

```sh
tests/run.sh
```
