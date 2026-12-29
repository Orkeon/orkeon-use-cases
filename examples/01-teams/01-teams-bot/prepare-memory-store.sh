#!/usr/bin/env bash
# Prepares (or resets) the per-person memory of the crew.
#
# TO RUN ONCE, before the first run. Without it, the crew starts but each person's record
# has nowhere to be written.
#
# TWO STORES, AND WHY :
#   * the RECORD, in a SQLite database: one row per person, key = badge, the working context
#     re-read on every message. `CREATE` is refused by Orkeon's guard
#     (`DefaultDatabaseSecurityPolicy`), so the `relational_database_query` tool cannot create
#     its own schema: the database is prepared here, once, outside the run — checked on 2026-12-10 by
#     calling the tool directly, `CREATE TABLE` and `DROP TABLE` are refused, `INSERT` and `SELECT`
#     go through.
#   * the HISTORY, in one-day files under journal/memory/<badge>/history/. It has no
#     table, and that is deliberate: `rag_ingest` only ingests files — virtual paths,
#     globs, addresses —, never a table. A history table would be a second copy of the
#     same thing, which the RAG would not be able to read.
#
# The history folder is created here so that the first file_write does not have to invent its
# path. Erasing a person's memory remains a `rm -rf` of their folder, plus a
# `DELETE FROM sheet WHERE badge = ...`: nothing else is to be done.
#
# Idempotent: re-run without risk. It destroys nothing as long as --reset is not given, and --reset
# touches ONLY the database: the history is never erased, an exchange is not thrown away.
#
#   prepare-memory-store.sh                    creates the schema and the folder in the team folder
#   prepare-memory-store.sh <path>             elsewhere, if you moved the journal
#   prepare-memory-store.sh <path> --reset     erases the database and recreates it empty
#
# THE PATH MUST BE THE SAME AS THE ONE IN crew/tools/memory/domain.ts (MEMORY_STORE). It is a
# REAL path, not a virtual path: measurement of 2026-12-10, `Data Source=/journal/memory.db` returns
# "SQLite Error 14: unable to open database file", whereas the filesystem path
# opens the database and returns its rows. The relational tool does not go through Orkeon's
# virtual filesystem, unlike file_read and file_write.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
BASE="${1:-$DIR/journal/memory.db}"
RESET="${2:-}"
HISTORY="$(dirname "$BASE")/memory"

python3 -I - "$BASE" "$RESET" "$HISTORY" <<'PY'
import os, sqlite3, sys

base, reset, history = sys.argv[1], sys.argv[2], sys.argv[3]

if reset == "--reset" and os.path.exists(base):
    os.remove(base)
    print(f"database erased: {base}")

os.makedirs(os.path.dirname(base), exist_ok=True)
os.makedirs(history, exist_ok=True)
c = sqlite3.connect(base)
c.execute("""CREATE TABLE IF NOT EXISTS sheet (
    badge   TEXT PRIMARY KEY,
    content TEXT NOT NULL,
    updated TEXT NOT NULL)""")
c.commit()
print(f"database ready: {base} ({os.path.getsize(base)} bytes)")
print("tables:", [r[0] for r in c.execute(
    "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name")])
c.close()
print(f"history: {history}")
print()
print("Report this path in crew/tools/memory/domain.ts, constant MEMORY_STORE:")
print(f'    "Data Source={base}"')
PY
