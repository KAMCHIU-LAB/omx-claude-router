# Engineering evolution

[简体中文](演进记录.md)

Each milestone records the problem or constraint and the engineering decision that followed. Dated evidence describes verification recorded at that version, with source commits for review.

## 2026-08-22 · Unify model routing and reproducible migration

Multiple model providers and two client protocols increased configuration and migration costs, with additional constraints on credential handling and service lifecycle. A local Node router selected upstreams by model prefix, supported Messages and Responses, and packaged launchd supervision, external secrets, portable settings, installation and verification scripts.

- Commits · [a4a3a2e](https://github.com/KAMCHIU-LAB/omx-claude-router/commit/a4a3a2e)
- Evidence · The initial release includes the router, installer, verifier, and [migration guide](MIGRATION.md).

## 2026-12-04 · Make setup and verification reproducible

Setup requirements, runtime behavior, and diagnostic coverage needed to be accessible to readers in both languages. Bilingual entries documented installer options, credential boundaries, and the scope of local checks and upstream inference validation.

- Commits · [0f458cd](https://github.com/KAMCHIU-LAB/omx-claude-router/commit/0f458cd)
- Evidence · The commit records installer help, shell and Node syntax, and all 149 package checksums.

## 2026-12-05 · Expose the request and diagnostic paths

Tracing the relationship between the client, installed configuration and upstream services from script entry points was difficult, obscuring the scope of diagnostics. Bilingual architecture diagrams and stage tables connected installation, local routing, upstream authentication and response relay, and identified the coverage of local health and model-list checks.

- Commits · [9592944](https://github.com/KAMCHIU-LAB/omx-claude-router/commit/9592944)
- Evidence · The commit records local Mermaid rendering and checks of README links and the staged diff.

## 2026-12-21 · Maintain a continuing engineering record

Engineering decisions were distributed across commits and documentation, making problems, constraints, and evolution difficult to trace chronologically. This update adds bilingual engineering records, original commit references, and evidence pointers for continuing maintenance in future releases.

- Evidence · This documentation update checks historical commits, both README entries, and relative links in the records. All 151 package checksums were verified.
