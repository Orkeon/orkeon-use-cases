// Custom tools of the team, handed to agents as instances (`.withAutonomousTools(pickTools(...))`).
// Pure JavaScript only: the runtime is Jint, so there is no fs, no fetch, no process — reading a
// file or the web is the built-in tools' job.

import { aggregate } from "./aggregate/tool.ts";
import { memoryTool } from "./memory/tool.ts";

const all = [aggregate, memoryTool];

/**
 * The named subset an agent carries. Throws on an unknown name rather than handing back a shorter
 * array: a silently missing tool is a bug found at run time, in a confused answer.
 */
export function pickTools(...names: string[]) {
    return names.map((name) => {
        const found = all.find((t) => t.name === name);
        if (!found) {
            throw new Error(`unknown team tool "${name}" — available: ${all.map((t) => t.name).join(", ")}`);
        }
        return found;
    });
}
