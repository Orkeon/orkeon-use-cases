// memory — the pure computation of per-person memory. Two layers, two media, and that is no
// accident:
//
//   * the SHEET, the working context, lives in a SQLite database: one row per person, key =
//     badge. It is short, reread at every message, and a dedicated agent keeps it within its budget.
//   * the HISTORY, complete and never compacted, lives in per-day FILES. It is the RAG that
//     exploits it, and the RAG ingests only files: `rag_ingest` takes virtual paths, globs
//     or addresses, never a table (measurement of 2026-12-10, cf. MEMORY-PER-USER.md § 5).
//     One file per day, because a modified source is re-ingested IN FULL: measurement of 2026-12-10,
//     a line added to a file redid "4 chunks created, 4 embedded". A single file that
//     grew would therefore make every message pay for the whole history.
//
// No input/output, no Node API: the engine is Jint. Reading and writing the database remains the
// work of `relational_database_query`, writing the history that of `file_write`, ingesting it
// that of `rag_ingest`, querying it that of `rag_search`.
//
// The three budget constants are the only ones of the budget: they are measured, not chosen, and
// each carries its measurement above it.

/**
 * The sheet's budget, in tokens. Measurement of 2026-12-10 over 32 archived runs: beyond it, the sheet
 * returned on every call of the run costs more than 10% of the exchange.
 */
export const BUDGET_TOKENS = 600;

/**
 * The share of the budget at which compaction starts — the same principle as Orkeon's autocompact
 * (`Orkeon:Compaction:TriggerShare`, 0.75). We keep the shape, not the figure: Orkeon's applies
 * to a run's conversation, ours to a sheet reread at every message.
 */
export const TRIGGER_SHARE = 0.75;

/** The French text of the campaign held about 4 characters per token (2 500 characters ~ 600 tokens, measurement of 2026-12-10). */
export const CHARACTERS_PER_TOKEN = 4;

/**
 * An Entra identifier: 8-4-4-4-12, hexadecimal. It is the FIRST LINE of the message, set by
 * the host. Nothing else is accepted: this badge is the primary key of the sheet AND the name of
 * the RAG collection, and a free value would let anything in. A refused badge reads and
 * writes no memory.
 */
const GUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

/** A day: YYYY-MM-DD, and a real date — 2026-13-45 is refused. */
const DAY = /^(\d{4})-(\d{2})-(\d{2})$/;

/**
 * The memory's SQLite database, as an ADO.NET connection string.
 *
 * It is a REAL PATH, not a virtual path — and that is measured, not assumed: on 2026-12-10,
 * `Data Source=/journal/memory.db` returned "SQLite Error 14: unable to open database file", while
 * the file-system path opens the database and returns its rows. The relational tool does not
 * go through Orkeon's virtual file system, unlike file_read and file_write.
 *
 * TO REPLACE: the path below is that of the workshop where the campaign was run. Put in
 * yours — `<your workshop>/teams/<slug>/journal/memory.db` — otherwise the memory tool fails to
 * open the database (SQLite Error 14).
 */
export const MEMORY_STORE =
    "Data Source=<your workshop>/teams/<slug>/journal/memory.db";

/** The ADO.NET provider name, as the tool's schema gives it: "Microsoft.Data.Sqlite". */
export const PROVIDER = "Microsoft.Data.Sqlite";

/**
 * The sheet's table. It is created OUTSIDE the crew, by the preparation script: Orkeon's guard
 * refuses `CREATE` to the relational tool, so the crew cannot create its own schema.
 *
 * There is no history table, and that is deliberate: the history is in files, without which the
 * RAG could not ingest it. One more table would be a second copy of the same thing.
 */
export const SHEET_TABLE = "sheet";

/**
 * The sheet's queries. They live here, in the tested domain, and not in a backstory: the
 * model receives them in clear from the tool and copies them as they are. It therefore never composes
 * SQL itself, and an injected message cannot make it write another one.
 *
 * The three pass Orkeon's guard (`DefaultDatabaseSecurityPolicy`, verified on 2026-12-10 by
 * calling the tool: `SELECT` and `INSERT OR REPLACE` are free — the latter is an INSERT —,
 * while `CREATE`, `DROP` and a `DELETE` without `WHERE` are refused). The schema is therefore created
 * OUTSIDE the crew, by the database preparation script.
 */
export const SQL_READ_SHEET = "SELECT content FROM sheet WHERE badge = @badge";
export const SQL_MEASURE_SHEET = "SELECT LENGTH(content) FROM sheet WHERE badge = @badge";
export const SQL_WRITE_SHEET =
    "INSERT OR REPLACE INTO sheet (badge, content, updated) VALUES (@badge, @content, @updated)";

/**
 * The day, asked of the DATABASE and never of the model. Measurement of 2026-12-10: the assistant had deduced
 * "2026-12-09" from the name of a file it had just read (`bot-discussion-2026-12-09.txt`) whereas
 * the day was 2026-12-10 — and it made the same deduction again at the next message. A wrong day
 * but a plausible one triggers no fallback: it simply names the wrong file, silently, and
 * all of a day's exchanges end up in another day's file — that one grows endlessly and
 * is re-ingested in full at every message, which the day-by-day split exists precisely to avoid.
 * The database, for its part, does not guess: `date('now','localtime')`.
 */
export const SQL_DAY = "SELECT date('now','localtime') AS day";

/** The queries, as the tool returns them to the model. */
export interface MemoryQueries {
    readSheet: string;
    measureSheet: string;
    writeSheet: string;
    /** The current day, read from the database: the model never guesses it. */
    readDay: string;
}

const QUERIES: MemoryQueries = {
    readSheet: SQL_READ_SHEET,
    measureSheet: SQL_MEASURE_SHEET,
    writeSheet: SQL_WRITE_SHEET,
    readDay: SQL_DAY,
};

/**
 * The history, in VIRTUAL PATHS: it is file_write and rag_ingest that read them, and they
 * go through Orkeon's virtual file system, mounted on /journal (rw, role state).
 */
export const MEMORY_ROOT = "/journal/memory";

export const HISTORY_FOLDER = "history";

/**
 * The fallback name, when the received day is not a date. An exchange is not lost because the
 * model got the date wrong: it lands in that file, which is ingested like the others.
 */
export const FALLBACK_FILE = "history.md";

/**
 * One RAG collection PER PERSON, never a shared collection: it is the only way for
 * `rag_search` not to return to someone a passage from another's history. The
 * search does not filter by source, it filters by collection — so the collection is the
 * boundary, and it carries the badge.
 */
export const COLLECTION_PREFIX = "memory-";

export interface MemoryRequest {
    action: "base" | "state" | "history";
    badge?: string;
    /** For "state": the length returned by `SELECT LENGTH(content) …`, without reading the sheet. */
    characters?: number;
    /** For "state": failing a length, the content itself (the agent then has it at hand). */
    content?: string;
    /**
     * For "history": the day of the exchange, YYYY-MM-DD, as the "readDay" query returned
     * it. The model never deduces it from a file it has just read.
     */
    day?: string;
}

export interface MemoryResult {
    /** false: nothing was named, nothing must be read or written. The reason says why. */
    valid: boolean;
    reason: string;
    badge?: string;
    connection?: string;
    provider?: string;
    sheetTable?: string;
    queries?: MemoryQueries;
    /** This person's RAG collection: `memory-<badge>`. */
    collection?: string;
    /** This person's history folder (virtual path). */
    historyFolder?: string;
    /** The day's file (virtual path), or the fallback file if the day is unusable. */
    historyFile?: string;
    /** The glob to ingest: this person's whole history, and only it. */
    historySource?: string;
    /** true: the received day was not a date, the returned path is the fallback file. */
    fallback?: boolean;
    day?: string;
    characters?: number;
    tokens?: number;
    threshold?: number;
    needsCompacting?: boolean;
}

/** Is the badge an Entra identifier, and nothing else? */
export function validBadge(badge: string): boolean {
    return GUID.test((badge ?? "").trim());
}

/** Is the day a real YYYY-MM-DD date? A month 13 or a day 45 are refused. */
export function validDay(day: string): boolean {
    const m = DAY.exec((day ?? "").trim());
    if (!m) return false;
    const month = Number(m[2]);
    const d = Number(m[3]);
    return month >= 1 && month <= 12 && d >= 1 && d <= 31;
}

/** A person's history folder, as a virtual path. */
export function historyFolder(badge: string): string {
    return `${MEMORY_ROOT}/${badge}/${HISTORY_FOLDER}`;
}

/** A person's RAG collection. One per person: it is the boundary between memories. */
export function memoryCollection(badge: string): string {
    return `${COLLECTION_PREFIX}${badge}`;
}

/**
 * Where a person's memory lives. Refuses anything that is not an Entra identifier: it is the
 * only barrier between a received message and the database, and it must hold before everything else.
 */
export function memoryAddress(badge: string): MemoryResult {
    const b = (badge ?? "").trim().toLowerCase();
    if (!validBadge(b)) {
        return {
            valid: false,
            reason:
                `badge refused: "${(badge ?? "").slice(0, 60)}" is not an Entra identifier ` +
                `(8-4-4-4-12). No memory is read or written for this message.`,
        };
    }
    const folder = historyFolder(b);
    return {
        valid: true,
        reason: `memory of ${b}`,
        badge: b,
        connection: MEMORY_STORE,
        provider: PROVIDER,
        sheetTable: SHEET_TABLE,
        queries: QUERIES,
        collection: memoryCollection(b),
        historyFolder: folder,
        historySource: `${folder}/*.md`,
    };
}

/**
 * The day's history file. The model gives the day the database returned to it ("readDay");
 * if it is absent or malformed, we do not refuse the write — we return the fallback file, so
 * that no exchange is lost. The reason says which of the two was returned, and why.
 *
 * The fallback covers an ABSENT or MALFORMED day, not a plausible but wrong day: that one, only the
 * database can correct it, and that is why the "readDay" query exists.
 */
export function historyPath(badge: string, day: string): MemoryResult {
    const b = (badge ?? "").trim().toLowerCase();
    if (!validBadge(b)) {
        return {
            valid: false,
            reason:
                `badge refused: "${(badge ?? "").slice(0, 60)}" is not an Entra identifier ` +
                `(8-4-4-4-12). No history is named for this message.`,
        };
    }
    const folder = historyFolder(b);
    const clean = (day ?? "").trim();
    const isDate = validDay(clean);
    const file = isDate ? `${clean}.md` : FALLBACK_FILE;
    return {
        valid: true,
        reason: isDate
            ? `history of ${clean}`
            : `unusable day ("${clean.slice(0, 30)}"): written to the fallback file, ` +
              `the exchange is not lost`,
        badge: b,
        day: isDate ? clean : undefined,
        fallback: !isDate,
        historyFolder: folder,
        historyFile: `${folder}/${file}`,
        historySource: `${folder}/*.md`,
        collection: memoryCollection(b),
    };
}

/**
 * Does the sheet fit in its budget? The threshold is the budget times the trigger share: above
 * it, the dedicated agent rewrites it; below it, it touches nothing.
 *
 * The length comes preferably from `SELECT LENGTH(content) …` (query_type Scalar): measuring then
 * does not require reading the sheet, hence not bringing it into the model's context.
 */
export function sheetState(characters: number, content?: string): MemoryResult {
    const n = typeof characters === "number" && isFinite(characters)
        ? Math.max(0, Math.floor(characters))
        : (content ?? "").length;
    const tokens = Math.ceil(n / CHARACTERS_PER_TOKEN);
    const threshold = Math.floor(BUDGET_TOKENS * TRIGGER_SHARE);
    const needsCompacting = tokens > threshold;
    return {
        valid: true,
        reason: needsCompacting
            ? `over budget: ${tokens} tokens for a threshold of ${threshold} — compact it`
            : `within budget: ${tokens} tokens for a threshold of ${threshold} — change nothing`,
        characters: n,
        tokens,
        threshold,
        needsCompacting,
    };
}

/** The tool's entry point: one action, one result, never an exception. */
export function memory(input: MemoryRequest): MemoryResult {
    if (input.action === "base") {
        return memoryAddress(input.badge ?? "");
    }
    if (input.action === "state") {
        return sheetState(input.characters as number, input.content);
    }
    if (input.action === "history") {
        return historyPath(input.badge ?? "", input.day ?? "");
    }
    return {
        valid: false,
        reason: `unknown action: "${input.action}" (expected: base, state, history)`,
    };
}
