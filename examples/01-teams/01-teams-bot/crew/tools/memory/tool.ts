// memory — the toolBuilder adapter. All the work is in ./domain.ts; this file only frames it for
// the model: name, description, schema, and the mapping to the pure function. No I/O, no Node API.

import { memory } from "./domain.ts";
import type { MemoryRequest, MemoryResult } from "./domain.ts";

export const memoryTool = toolBuilder<MemoryRequest, MemoryResult>()
    .name("memory")
    .description(
        "Addresses a person's memory: their sheet (in a SQLite database) and their history " +
        "(per-day files, ingested by the RAG). Three actions, and none of them reads or writes " +
        "by itself. " +
        "action \"base\" with the badge (the FIRST LINE of the received message, an Entra " +
        "identifier 8-4-4-4-12): returns the connection string, the provider name, the sheet table, the three " +
        "queries to copy as they are into relational_database_query, this person's RAG " +
        "collection and the glob of their history. " +
        "action \"history\" with the badge and the day (YYYY-MM-DD): returns the virtual path of the " +
        "day's file the exchange is appended to, and the collection to ingest it into. An absent or " +
        "malformed day refuses nothing: it returns a fallback file, so that no exchange is lost. " +
        "action \"state\" with the number of characters returned by SELECT LENGTH(content): says whether the " +
        "sheet fits in its budget of 600 tokens and whether it must be compacted. " +
        "A badge that is not an Entra identifier is refused, and nothing must then be read or " +
        "written. Call this tool BEFORE any reading or writing: it is what gives the connection " +
        "string and the paths, and never compose them yourself.",
    )
    .withSchema({
        type: "object",
        properties: {
            action: {
                type: "string",
                enum: ["base", "state", "history"],
                description:
                    "\"base\": the connection, the table, the queries, the collection and the glob, from " +
                    "the badge. \"history\": the day's file the exchange is appended to. " +
                    "\"state\": the measurement of the sheet, from its length in characters.",
            },
            badge: {
                type: "string",
                description:
                    "For \"base\" and \"history\": the first line of the received message, as it " +
                    "is. An Entra identifier, never a name nor an address.",
            },
            day: {
                type: "string",
                description:
                    "For \"history\": the day of the exchange, in the YYYY-MM-DD format. If it is " +
                    "absent or malformed, the tool returns a fallback file and says so in its reason.",
            },
            characters: {
                type: "integer",
                description:
                    "For \"state\": the number returned by \"SELECT LENGTH(content) FROM sheet " +
                    "WHERE badge = @badge\" with query_type Scalar. Reading the sheet is not " +
                    "necessary to measure it.",
            },
            content: {
                type: "string",
                description:
                    "For \"state\", only if the length is not available: the " +
                    "content of the sheet as a SELECT returned it, unmodified.",
            },
        },
        required: ["action"],
    })
    .execute((input) => memory(input))
    .access("read")
    .build();
