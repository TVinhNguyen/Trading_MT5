# Architecture

Use this document to teach agents and humans how the system is shaped.

## System Purpose

Describe the product, users, core workflows, and what the system must never do.

## Current Shape

Document the current architecture as it actually exists, not as you wish it were.
Include:

- Main entrypoints
- Major modules or services
- Data stores and ownership
- External APIs and integrations
- Background jobs or event flows

## Boundaries

Define allowed dependencies between layers or modules. Keep the rule simple
enough that agents can apply it while editing.

Example:

```text
ui -> application -> domain -> infrastructure
```

or:

```text
api -> services -> domain -> data
workers -> services -> domain -> data
```

## Public Interfaces

List public APIs, CLI commands, schemas, events, package exports, or files other
systems depend on.

## Change Rules

- Changes to public interfaces require tests and a note in the relevant PR or
  task.
- Changes to boundaries require an ADR.
- Data migrations must include rollback or recovery notes.
- Generated files must identify their source command.

## Open Questions

Keep unresolved architecture questions here until they become ADRs.
