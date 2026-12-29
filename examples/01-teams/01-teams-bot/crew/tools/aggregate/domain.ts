// aggregate — pure domain: CSV text in, aggregate value out.
//
// No I/O, no clock, no Node API (no fs, fetch, process, console): the runtime is Jint, and the
// unit test of `tests/assistant-teams/unit/aggregate.test.ts` imports this module alone. Every figure
// the assistant shows an employee comes from here, never from the model's own arithmetic (R-05).

export type Aggregate = 'sum' | 'mean' | 'count' | 'min' | 'max';

export interface GroupBy {
    /** The column whose value keys the group. */
    column: string;
    /** Group by the first `prefix` characters of the column — how a `date` column is read by month. */
    prefix?: number;
}

export interface Filter {
    column: string;
    /** Keep the rows whose column equals this value (compared after trimming). */
    equals?: string;
    /** Keep the rows whose column starts with this text. */
    starts_with?: string;
    /** Keep the rows whose column, read as a number, is at least this (inclusive). */
    min?: number;
    /** Keep the rows whose column, read as a number, is at most this (inclusive). */
    max?: number;
}

export interface Take {
    from: 'first' | 'last';
    count: number;
}

export interface AggregateRequest {
    /** The CSV text: first line is the header, a line starting with `#` is a comment, an empty line is no row. */
    csv: string;
    aggregate: Aggregate;
    /** The column aggregated — required for sum, mean, min and max; ignored by count. */
    value?: string;
    group_by?: GroupBy;
    filter?: Filter;
    /** A second filter: the result then carries `gap` and `percentage` between the two. */
    compare_filter?: Filter;
    /** A second file (same columns): the result then carries `gap` and `percentage` against it. */
    compare_csv?: string;
    sort?: 'asc' | 'desc';
    take?: Take;
}

export interface AggregateGroup {
    key: string;
    value: number;
    count: number;
}

export interface AggregateResult {
    groups: AggregateGroup[];
    value: number;
    count: number;
    gap?: number;
    percentage?: number;
}

/** Split one CSV line, honouring double quotes and the doubled quote escape. */
function splitCsvLine(line: string): string[] {
    const fields: string[] = [];
    let current = '';
    let inQuotes = false;
    for (let i = 0; i < line.length; i++) {
        const ch = line[i];
        if (inQuotes) {
            if (ch === '"') {
                if (line[i + 1] === '"') {
                    current += '"';
                    i++;
                } else {
                    inQuotes = false;
                }
            } else {
                current += ch;
            }
        } else if (ch === '"') {
            inQuotes = true;
        } else if (ch === ',') {
            fields.push(current);
            current = '';
        } else {
            current += ch;
        }
    }
    fields.push(current);
    return fields;
}

interface ParsedCsv {
    header: string[];
    rows: string[][];
}

function parseCsv(csv: string): ParsedCsv {
    const header: string[] = [];
    const rows: string[][] = [];
    const lines = String(csv ?? '').split(/\r?\n/);
    for (const raw of lines) {
        const firstNonBlank = raw.replace(/^\s+/, '');
        if (firstNonBlank === '') continue;
        if (firstNonBlank.startsWith('#')) continue;
        const fields = splitCsvLine(raw);
        if (header.length === 0) {
            for (const field of fields) header.push(field.trim());
            continue;
        }
        rows.push(fields);
    }
    return { header, rows };
}

/**
 * Read a number where a space separates the thousands: `12 400` (space, including a non-breaking
 * space), `12400`, `12,5` and a trailing `€` or `%` are all read as numbers. A comma followed by groups
 * of exactly three digits separates thousands (`12,400`, `1,234,567.50`); any other comma, `0,125`
 * included, is a decimal one. Anything unreadable is `NaN`.
 */
export function parseNumber(text: string): number {
    if (text === undefined || text === null) return NaN;
    let s = String(text).trim();
    if (s === '') return NaN;
    s = s.replace(/[€%]/g, '');
    s = s.replace(/[\s  ]/g, '');
    s = /^-?[^0-9-]*[1-9]\d{0,2}(,\d{3})+(\.\d+)?[^0-9]*$/.test(s) ? s.replace(/,/g, '') : s.replace(/,/g, '.');
    s = s.replace(/[^0-9.\-]/g, '');
    if (s === '' || s === '-' || s === '.' || s === '-.') return NaN;
    const n = Number(s);
    return Number.isFinite(n) ? n : NaN;
}

function cell(row: string[], header: string[], column: string): string {
    const idx = header.indexOf(column);
    if (idx < 0) return '';
    return String(row[idx] ?? '').trim();
}

function matches(row: string[], header: string[], filter: Filter): boolean {
    const raw = cell(row, header, filter.column);
    if (filter.equals !== undefined && raw !== String(filter.equals).trim()) return false;
    if (filter.starts_with !== undefined && !raw.startsWith(String(filter.starts_with))) return false;
    if (filter.min !== undefined) {
        const n = parseNumber(raw);
        if (!(n >= filter.min)) return false;
    }
    if (filter.max !== undefined) {
        const n = parseNumber(raw);
        if (!(n <= filter.max)) return false;
    }
    return true;
}

function aggregateRows(rows: string[][], header: string[], aggregate: Aggregate, value?: string): number {
    if (aggregate === 'count') return rows.length;
    const idx = value !== undefined ? header.indexOf(value) : -1;
    const numbers: number[] = [];
    for (const row of rows) {
        const n = parseNumber(idx >= 0 ? String(row[idx] ?? '') : '');
        if (Number.isFinite(n)) numbers.push(n);
    }
    if (numbers.length === 0) return 0;
    switch (aggregate) {
        case 'sum':
            return numbers.reduce((a, b) => a + b, 0);
        case 'mean':
            return numbers.reduce((a, b) => a + b, 0) / numbers.length;
        case 'min':
            return Math.min(...numbers);
        case 'max':
            return Math.max(...numbers);
        default:
            return 0;
    }
}

function round2(n: number): number {
    return Math.round(n * 100) / 100;
}

const AGGREGATES: Aggregate[] = ['sum', 'mean', 'count', 'min', 'max'];

/**
 * Refuse a request the tool cannot honour, instead of answering it anyway.
 *
 * Measurement of 2026-12-10: the model had sent its arguments badly encoded; Orkeon put them back under
 * the key `_raw`, `request.csv` was `undefined`, and the tool returned
 * `{"groups":[],"value":0,"count":0}` — a plausible zero, not an error. The assistant could have
 * announced it to the employee. The team's rule is "no invented figure"; a tool that returns 0
 * on an input it did not understand breaks it in the model's place, and without saying so.
 *
 * An exception is the intended mechanism: Orkeon catches it, logs "Tool execution failed for
 * aggregate" and returns the message to the model, which sees that its call was malformed and redoes it.
 * The silence, for its part, is never caught.
 *
 * What is NOT refused: a legitimate zero. A filter that keeps no row returns 0 without
 * any fault, and a column that exists but carries no number too. We therefore check the
 * FORM of the input — is the CSV there, do the named columns exist — never the value of the
 * result.
 */
function rejectInput(request: AggregateRequest): void {
    if (request === null || typeof request !== 'object' || typeof request.csv !== 'string') {
        throw new Error(
            "aggregate: no CSV received. Pass the file's full content in \"csv\", as file_read or csv_reader returned it.",
        );
    }
    if (request.csv.trim() === '') {
        throw new Error('aggregate: the CSV received is empty.');
    }
    if (!AGGREGATES.includes(request.aggregate)) {
        throw new Error(
            `aggregate: "${String(request.aggregate)}" is not an aggregation. The five are: ${AGGREGATES.join(', ')}.`,
        );
    }

    const { header } = parseCsv(request.csv);
    if (header.length === 0) {
        throw new Error(
            "aggregate: the CSV has no readable header — its first non-empty line must carry the column names.",
        );
    }
    const columns = `The columns of this file are: ${header.join(', ')}.`;

    const requireColumn = (where: string, column: string | undefined): void => {
        if (column === undefined || column === '') {
            throw new Error(`aggregate: "${where}" asks for a column name. ${columns}`);
        }
        if (!header.includes(column)) {
            throw new Error(`aggregate: the column "${column}" (${where}) does not exist in this file. ${columns}`);
        }
    };

    // `count` counts the rows: it reads no column, and therefore requires none.
    if (request.aggregate !== 'count') requireColumn('value', request.value);
    if (request.group_by) requireColumn('group_by.column', request.group_by.column);
    if (request.filter) requireColumn('filter.column', request.filter.column);
    if (request.compare_filter) requireColumn('compare_filter.column', request.compare_filter.column);

    if (request.compare_csv !== undefined) {
        const second = parseCsv(request.compare_csv);
        if (second.header.length === 0) {
            throw new Error("aggregate: the second file (compare_csv) has no readable header.");
        }
        // A gap between two files only makes sense if both are read the same way: comparing two
        // different shapes would return a gap that is right only on columns that do not correspond.
        if (second.header.join('\u0000') !== header.join('\u0000')) {
            throw new Error(
                `aggregate: the two files do not have the same columns — the first: ${header.join(', ')}; the second: ${second.header.join(', ')}.`,
            );
        }
    }
}

/** Aggregate a CSV text as the request asks. Pure: same input, same output, always. */
export function aggregateCsv(request: AggregateRequest): AggregateResult {
    rejectInput(request);

    const { header, rows } = parseCsv(request.csv);
    const filter = request.filter;
    const kept = filter ? rows.filter((row) => matches(row, header, filter)) : rows;

    const value = aggregateRows(kept, header, request.aggregate, request.value);
    const result: AggregateResult = { groups: [], value, count: kept.length };

    const groupBy = request.group_by;
    if (groupBy) {
        const order: string[] = [];
        const buckets = new Map<string, string[][]>();
        for (const row of kept) {
            let key = cell(row, header, groupBy.column);
            if (groupBy.prefix !== undefined) key = key.substring(0, groupBy.prefix);
            let bucket = buckets.get(key);
            if (!bucket) {
                bucket = [];
                buckets.set(key, bucket);
                order.push(key);
            }
            bucket.push(row);
        }
        let groups: AggregateGroup[] = order.map((key) => {
            const rowsIn = buckets.get(key) ?? [];
            return {
                key,
                value: aggregateRows(rowsIn, header, request.aggregate, request.value),
                count: rowsIn.length,
            };
        });
        if (request.sort) {
            const direction = request.sort === 'asc' ? 1 : -1;
            // A prefix grouping is a period (a month of a `date`): `sort` then orders the periods by
            // their key, chronologically. A plain grouping is a ranking: `sort` orders it by the
            // aggregated value of each group.
            groups =
                groupBy.prefix !== undefined
                    ? groups.slice().sort((a, b) => (a.key < b.key ? -1 : a.key > b.key ? 1 : 0) * direction)
                    : groups.slice().sort((a, b) => (a.value - b.value) * direction);
        }
        if (request.take) {
            const count = request.take.count;
            // `last` returns the tail in reverse, so the largest (the best day, the top seller) comes
            // first — a ranking read from the end.
            groups =
                request.take.from === 'first'
                    ? groups.slice(0, count)
                    : groups.slice(-count).reverse();
        }
        result.groups = groups;
    }

    const compare = request.compare_filter;
    if (compare || request.compare_csv !== undefined) {
        let compareHeader = header;
        let compareRows: string[][];
        if (request.compare_csv !== undefined) {
            const second = parseCsv(request.compare_csv);
            if (second.header.length > 0) compareHeader = second.header;
            compareRows = compare
                ? second.rows.filter((row) => matches(row, compareHeader, compare))
                : second.rows;
        } else {
            compareRows = rows.filter((row) => matches(row, header, compare as Filter));
        }
        const compareValue = aggregateRows(compareRows, compareHeader, request.aggregate, request.value);
        const gap = value - compareValue;
        result.gap = gap;
        result.percentage = compareValue === 0 ? 0 : round2((gap / compareValue) * 100);
    }

    return result;
}
