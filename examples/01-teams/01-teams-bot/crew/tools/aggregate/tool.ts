// aggregate — the toolBuilder adapter. All the work is in ./domain.ts; this file only frames it for
// the model: name, description, schema, and the mapping to the pure function. No I/O, no Node API.
//
// FLAT, NEVER NESTED. This post's model (deepseek-v4.1-flash) cannot serialize an
// argument that is an object: it writes it as a string — `group_by="{"column":"status"}"` —, the
// quotes are not escaped, the argument parsing breaks, and Orkeon returns the WHOLE call under
// the key `_raw`. It is that `_raw` that this tool's unit test has described since 2026-12-10; we had
// then taught the tool to REFUSE rather than return a plausible zero, without removing the cause.
// Since 2026-12-11 it no longer merely refuses: `unwrap` rereads `_raw` and replays the call,
// which is the same, in its text form. A badly serialized call therefore no longer costs the model a turn
// — and it is the returned turn that lets the assistant write its history before answering.
// Measurement of 2026-12-11: three `aggregate` calls in a row thus broken tripped Orkeon's
// circuit breaker — "3 consecutive identical tool call errors" — and the run failed, the employee without
// an answer. The schema therefore now carries ONLY scalars; `nest` recomposes the objects
// expected by domain.ts, which does not change — neither it, nor its tests.

import { aggregateCsv } from "./domain.ts";
import type { AggregateRequest, AggregateResult } from "./domain.ts";

/** The schema as the model sees it: scalars, and nothing else. */
interface FlatRequest {
    csv: string;
    aggregate: AggregateRequest["aggregate"];
    value?: string;
    group_by_column?: string;
    group_by_prefix?: number;
    filter_column?: string;
    filter_equals?: string;
    filter_starts_with?: string;
    filter_min?: number;
    filter_max?: number;
    compare_filter_column?: string;
    compare_filter_equals?: string;
    compare_filter_starts_with?: string;
    compare_filter_min?: number;
    compare_filter_max?: number;
    compare_csv?: string;
    sort?: "asc" | "desc";
    take_from?: "first" | "last";
    take_count?: number;
}

/**
 * Gathers the scalars `<prefix><field>` into the object domain.ts expects.
 *
 * Returns `undefined` when none of the fields is provided — that is the nominal case, and domain.ts must
 * not see an empty object. When a single field is provided, the object is built anyway, incomplete:
 * domain.ts then refuses it by naming the missing column, which is more useful to the model than a
 * silent give-up.
 */
function subObject(
    prefix: string,
    fields: readonly string[],
    flat: Record<string, unknown>,
): Record<string, unknown> | undefined {
    const object: Record<string, unknown> = {};
    let present = false;
    for (const field of fields) {
        const value = flat[prefix + field];
        if (value !== undefined) {
            object[field] = value;
            present = true;
        }
    }
    return present ? object : undefined;
}

/**
 * Rereads the call when Orkeon has returned it whole under the key `_raw` — which it does as soon as the
 * model's arguments could not be parsed. Measurement of 2026-12-10: `csv` was `undefined` and
 * the tool returned a total of zero, without error: the worst case, a wrong figure that nothing
 * signals. `_raw` carries the same call, in its text form: we replay it.
 *
 * A scalar sent cleanly always wins over what `_raw` contains, and `_raw` itself
 * never descends back into the request.
 */
function unwrap(entry: Record<string, unknown>): Record<string, unknown> {
    const clean: Record<string, unknown> = {};
    for (const key of Object.keys(entry)) {
        if (key !== "_raw") clean[key] = entry[key];
    }
    const packet = entry._raw;
    if (typeof packet !== "string") return clean;
    const start = packet.indexOf("{");
    const end = packet.lastIndexOf("}");
    if (start < 0 || end <= start) return clean;
    try {
        const reread: unknown = JSON.parse(packet.slice(start, end + 1));
        if (reread === null || typeof reread !== "object" || Array.isArray(reread)) return clean;
        return { ...(reread as Record<string, unknown>), ...clean };
    } catch {
        return clean;
    }
}

/**
 * The nested object, when it arrived in clear — that is the case of a call replayed from `_raw`,
 * where the model had written `group_by` as an object. Returns `undefined` for any other value: a
 * string or an array must never pass for a group.
 */
function directObject(name: string, flat: Record<string, unknown>): Record<string, unknown> | undefined {
    const value = flat[name];
    if (value === null || typeof value !== "object" || Array.isArray(value)) return undefined;
    return value as Record<string, unknown>;
}

/** Recomposes domain.ts's request: the flat schema, or the call replayed from `_raw`. */
function nest(entry: Record<string, unknown>): AggregateRequest {
    const flat = unwrap(entry);
    const group = (name: string, fields: readonly string[]): unknown =>
        directObject(name, flat) ?? subObject(name + "_", fields, flat);
    return {
        csv: flat.csv as string,
        aggregate: flat.aggregate as AggregateRequest["aggregate"],
        value: flat.value as string | undefined,
        group_by: group("group_by", ["column", "prefix"]) as AggregateRequest["group_by"],
        filter: group("filter", ["column", "equals", "starts_with", "min", "max"]) as AggregateRequest["filter"],
        compare_filter: group(
            "compare_filter",
            ["column", "equals", "starts_with", "min", "max"],
        ) as AggregateRequest["compare_filter"],
        compare_csv: flat.compare_csv as string | undefined,
        sort: flat.sort as AggregateRequest["sort"],
        take: group("take", ["from", "count"]) as AggregateRequest["take"],
    };
}

export const aggregate = toolBuilder<FlatRequest, AggregateResult>()
    .name("aggregate")
    .description(
        "Computes a figure over a CSV: group by a column or by its first N characters " +
        "(the month of a date), sum, average, count, take the minimum or the maximum, filter " +
        "on a value or a range, sort and return the first or the last N, and, with " +
        "a second filter, the absolute gap and the percentage between the two. Call this tool for " +
        "EVERY figure asked for; never compute in your head. Pass the content of the file read by " +
        "csv_reader or file_read, unmodified. Compare TWO FILES with the same columns (November and " +
        "October): put the first in csv, the second in compare_csv, the same aggregate and the same " +
        "value — the answer then carries gap (absolute gap) and percentage. Never compare two " +
        "files by subtracting two totals yourself. All the arguments are SCALARS: a " +
        "group is written group_by_column (and group_by_prefix), a filter filter_column and " +
        "filter_equals, never an object.",
    )
    .withSchema({
        type: "object",
        properties: {
            csv: {
                type: "string",
                description: "The full content of the CSV file, as read, unmodified",
            },
            aggregate: {
                type: "string",
                enum: ["sum", "mean", "count", "min", "max"],
                description: "The aggregation to apply",
            },
            value: {
                type: "string",
                description: "The column aggregated (required for sum, mean, min, max; ignored by count)",
            },
            group_by_column: {
                type: "string",
                description: "The column used as the group key — a single value, never an object",
            },
            group_by_prefix: {
                type: "number",
                description: "Group by the first N characters of group_by_column (e.g. 7 for the month of a date)",
            },
            filter_column: {
                type: "string",
                description: "The column on which to filter the rows before aggregating",
            },
            filter_equals: {
                type: "string",
                description: "Keep the rows whose filter_column is exactly this text",
            },
            filter_starts_with: {
                type: "string",
                description: "Keep the rows whose filter_column starts with this text",
            },
            filter_min: {
                type: "number",
                description: "Keep the rows whose filter_column, read as a number, is at least this",
            },
            filter_max: {
                type: "number",
                description: "Keep the rows whose filter_column, read as a number, is at most this",
            },
            compare_filter_column: {
                type: "string",
                description: "A second filter on the same file: its column. The answer then carries gap and percentage between the two",
            },
            compare_filter_equals: {
                type: "string",
                description: "Keep, for the second filter, the rows whose compare_filter_column is exactly this text",
            },
            compare_filter_starts_with: {
                type: "string",
                description: "Keep, for the second filter, the rows whose compare_filter_column starts with this text",
            },
            compare_filter_min: {
                type: "number",
                description: "Keep, for the second filter, the rows whose compare_filter_column is at least this",
            },
            compare_filter_max: {
                type: "number",
                description: "Keep, for the second filter, the rows whose compare_filter_column is at most this",
            },
            compare_csv: {
                type: "string",
                description: "The full content of a SECOND file with the same columns (e.g. the previous month): the answer then carries gap and percentage between the two files",
            },
            sort: {
                type: "string",
                enum: ["asc", "desc"],
                description: "Sort the groups on their aggregated value",
            },
            take_from: {
                type: "string",
                enum: ["first", "last"],
                description: "Keep the first or the last N groups, after the sort",
            },
            take_count: {
                type: "number",
                description: "The N of take_from: the number of groups to keep",
            },
        },
        required: ["csv", "aggregate"],
    })
    .execute((input) => aggregateCsv(nest(input as unknown as Record<string, unknown>)))
    .access("read")
    .build();
