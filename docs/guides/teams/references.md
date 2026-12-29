# Orkeon's own documentation

This guide shows a use case; it does not re-explain Orkeon. A chapter that would explain what the
product already documents links here instead of restating it — the decision and its reason are
[ADR-002](../../adr/ADR-002-cite-do-not-restate.md).

## The addresses

| What | Where |
|------|-------|
| The product | <https://github.com/Orkeon/orkeon> |
| Its documentation | <https://orkeon.github.io/orkeon/> |
| The workshop this guide and its crew come from | <https://github.com/Orkeon/orkeon-workshop> |

> **`orkeon.org` is not a documentation site.** In the product's repository the name is an e-mail
> domain, and the base of the JSON Schema `$id` values Orkeon publishes. The documentation is the
> address above.

The citations below are the Markdown sources of that site, in the product's repository on its `main`
branch. The site renders the same tree at the address above; a page renamed there is corrected here,
once, rather than in every chapter.

## What this guide leans on

| The guide uses | Orkeon's page |
|----------------|---------------|
| What an agent, a task, a tool and a crew are | [Overview — the core concepts](https://github.com/Orkeon/orkeon/blob/main/docs/getting-started/overview.md) |
| The crew's files, and what a YAML crew can express | [YAML, Builders and CrewFactory](https://github.com/Orkeon/orkeon/blob/main/docs/getting-started/yaml-and-builders.md) |
| The crew written in TypeScript — `crew.ork.ts` | [Write a crew in TypeScript](https://github.com/Orkeon/orkeon/blob/main/docs/guides/write-a-crew-in-typescript.md) |
| The `chat_*` tools: the Entra application, `orkeon chat login`, the places closed by default | [Chat tools](https://github.com/Orkeon/orkeon/blob/main/docs/guides/chat.md) |
| `orkeon run`, `orkeon chat`, `orkeon typings` — every command and its options | [`orkeon` CLI reference](https://github.com/Orkeon/orkeon/blob/main/docs/reference/cli.md) |
| The memory system: the memory types and the providers behind them | [Memory system](https://github.com/Orkeon/orkeon/blob/main/docs/architecture/memory-system.md) |
| The store behind `rag_ingest` and `rag_search` | [RAG pipeline](https://github.com/Orkeon/orkeon/blob/main/docs/architecture/rag-pipeline.md) |
| The MCP server the host talks to | [MCP client & server](https://github.com/Orkeon/orkeon/blob/main/docs/architecture/mcp.md) |
| The daemon: a crew's `Mounts`, the folders of a conversation, the Teams channel, files in Teams and their certificate | [Service host](https://github.com/Orkeon/orkeon/blob/main/docs/architecture/service-host.md) |
| The settings file: `Llm`, the mounts, and every key | [Configuration reference](https://github.com/Orkeon/orkeon/blob/main/docs/reference/configuration.md) |
| Pointing `Llm` at an endpoint of your own | [Local models](https://github.com/Orkeon/orkeon/blob/main/docs/guides/local-models.md) |
| What each provider supports | [LLM provider comparison](https://github.com/Orkeon/orkeon/blob/main/docs/reference/llm-providers-comparison.md) |
| The tools a crew can be given | [Tool inventory](https://github.com/Orkeon/orkeon/blob/main/docs/tools/inventory.md) |
| Untrusted input, prompt injection, and what a key never reaches | [Security, resilience and plugins](https://github.com/Orkeon/orkeon/blob/main/docs/architecture/security.md) |
| What Orkeon does not do yet | [Limits and constraints](https://github.com/Orkeon/orkeon/blob/main/docs/reference/limitations.md) |

## Microsoft's page

One step of this guide rests on Microsoft's documentation and not on the campaign: restricting the
calendar permission to named mailboxes (03, step 24), after
[Role Based Access Control for Applications in Exchange Online](https://learn.microsoft.com/en-us/exchange/permissions-exo/application-rbac).

## The rest of the tree

[The documentation index](https://github.com/Orkeon/orkeon/blob/main/docs/INDEX.md) is the map of
everything above, plus the sections this guide never touches: e-mail, cloud drives, the browser, the
orchestration modes, and the reference pages.

> **See also**: [The guide](./README.md) · [The register of the decisions](../../adr/README.md) · [Back to index](../../INDEX.md)
