---
name: us2spec
description: Turns a user story into a spec-driven development (SDD) spec in specs/<feature>/ of the project, as three files written in order with the user. spec.md holds the functional requirements, plan.md the implementation plan in phases, and tasks.md the task list. Its amend mode changes an existing spec, even one already being implemented. It updates the three files and a change log, and writes an ADR only for architectural changes. Use when the user gives a user story and asks for a spec, SDD, requirements, a plan or a task breakdown for it, when they want to change an existing spec in specs/, or when they type /us2spec.
argument-hint: "<user story | path> | amend specs/<feature> <change>"
---

# us2spec: from a user story to spec.md, plan.md and tasks.md

Write three files in `specs/<feature>/`, under the root of the current project, one after another. Each is a gate: do not start the next file until the user approves the current one.

1. `spec.md`: what the feature does (functional requirements only).
2. `plan.md`: how to build it, in phases.
3. `tasks.md`: the ordered tasks that carry out the plan.

If the argument starts with `amend`, skip Steps 0–4 and follow **Amend mode** at the end of this file.

## Rules for the whole skill

- **Assume nothing.** Ask the user about every ambiguity, or write it down as an explicit decision the user confirmed. Words like "probably", "should be fine", "etc." or "TBD" must not appear in an approved document.
- **Be concise and explicit.** Use short sentences and lists. Each requirement, phase or task says exactly what is in it and what is not.
- **Be critical.** Challenge the requested features. For each one, weigh:
  - What it costs to build and to maintain.
  - The coupling it adds, and how it limits later changes. Public APIs, data formats and stored data are hard to undo.
  - Whether it overlaps or conflicts with features the system already has.
  - Whether a simpler alternative, or none at all (YAGNI), covers the real need.

  Propose that alternative and give your recommendation. The user decides, and the document records the decision.
- **Do not write production code.** This skill only writes the three documents, and an ADR when amend mode calls for one.
- **Keep IDs stable.** Never renumber or reuse an FR, AC, D, C or T ID, because other files and commits refer to them. New items get the next free number.
- Follow the project's own conventions, such as `CLAUDE.md`, ADRs and the architecture docs. The plan must respect them, or explicitly propose changing them.
- Write the documents in the language of the user story, unless the user asks for another.
- Ask questions with the AskUserQuestion tool, at most 4 per call, grouped by topic. Ask in rounds until nothing is left open. Put your recommended option first.

## Step 0: Input, folder and existing files

- The user story comes from the argument. If the argument is a path, read that file. If there is no argument, ask the user for the story.
- Propose a short kebab-case name for the feature, such as `export-to-csv`, and confirm it with the user. All three files go in `specs/<feature>/` under the project root. Create the folders if they do not exist.
- Read the other folders in `specs/`, if any. Earlier specs are part of the system: check the story against them for overlaps and conflicts too.
- If `specs/<feature>/` already has a `spec.md`, `plan.md` or `tasks.md`, ask the user whether to overwrite it, resume from it, or stop. Never overwrite silently.

## Step 1: Understand the current system

Before you ask anything, learn the parts of the system the story touches:

- Read the README, `CLAUDE.md`, the docs, the ADRs and the other specs in `specs/`.
- Read the code areas the story touches.

Make an internal list of:

- Existing features related to the story, each with its file references. Include features specified in other `specs/` folders.
- **Overlaps**: the story asks for something that already exists, fully or in part.
- **Incongruities**: the story contradicts current behaviour, a rule or an earlier decision.
- **Gaps**: behaviour the story does not define, such as errors, edge cases, permissions, empty states, limits, concurrency, migration of existing data, and the UX of each entry point.

## Step 2: spec.md

1. Show the user a short summary of the overlaps, incongruities and your critique, with your recommendation for each.
2. Ask your questions in rounds. Cover the functional gaps, the conflicts and the scope boundaries.
3. Write `spec.md` from the template below, then ask the user to review it.
4. Revise it until the user approves it. The "Open questions" section must be empty before approval.

```markdown
# <Feature name>: Spec

## User story
<the story, word for word>

## Context
- Existing related features: <feature>: <how it relates> (`path/to/file`)
- Overlaps and incongruities found, and how this spec resolves each one.

## Functional requirements
- FR-1: The system must <one testable behaviour>.
- FR-2: ...

## Acceptance criteria
- FR-1
  - AC-1.1: Given <state>, when <action>, then <observable result>.
- ...

## Business rules, edge cases and errors
- <rule or case>: <exact expected behaviour>

## Out of scope
- <explicitly excluded item>: <why, or where it belongs instead>

## Decisions
- D-1: <question> → <answer> (<reason>)

## Trade-offs and impact on future evolution
- <choice>: <gain> vs <cost or constraint>, <effect on future changes>

## Open questions
- (none)

## Changes
- (none)
```

The spec says what the system does, not how it is built. Leave technology choices out unless they are a functional requirement.

## Step 3: plan.md

1. Propose a first draft of the plan in the conversation, before writing the file. It should cover:
   - The approach.
   - The architectural impact.
   - The phases.
   - The alternatives you considered.
   - The risks.
2. Discuss it with the user. Cover:
   - How the phases are split and in what order.
   - What each phase includes and leaves out.
   - What makes each phase shippable.
   - The technical choices and their trade-offs.
   - Any other doubt you have.
3. Write `plan.md` from the template below, then ask the user to review it and revise it until they approve it.

```markdown
# <Feature name>: Plan

Spec: spec.md

## Approach
<2–5 sentences>

## Architecture impact
- New: <component or module>: <responsibility>
- Changed: <component> (`path`): <change>
- Data or model changes, and the migration of existing data:
- Public API or contract changes (CLI, HTTP, file formats, events):

## Phases
### Phase 1: <name>
- Goal:
- Covers: FR-1, FR-3 (partly: <what is included>)
- Not in this phase:
- Deliverable (shippable state):
- Done when: <verifiable criteria>
- Depends on:

## Alternatives considered
- <alternative>: rejected because <reason>

## Risks
- <risk>: <mitigation>

## Test strategy
- <level>: <what is tested and where>

## Decisions
- D-1: <question> → <answer> (<reason>)
```

Every FR in spec.md must be covered by some phase. If an FR is covered by none, it goes to the spec's "Out of scope" section, and only with the user's agreement.

## Step 4: tasks.md

Write `tasks.md` from the plan, then ask the user to review it and revise it until they approve it.

- Group the tasks by phase, in the order they will be done.
- Each task is small, about one commit, and can be verified.
- Include tasks for tests, docs, migrations and cleanup. Do not hide them inside other tasks.

```markdown
# <Feature name>: Tasks

Plan: plan.md

## Phase 1: <name>
- [ ] T1.1 <imperative title>
  - What: <exact change>
  - Where: `path/to/file` (new or changed)
  - Done when: <test or check that proves it>
  - Covers: FR-1 / AC-1.2
  - Depends on: (none) | T1.0
```

Check before you finish:

- Every AC from the spec is covered by at least one task.
- No task falls outside the plan.

Finish with the paths of the three files (`specs/<feature>/spec.md`, `plan.md`, `tasks.md`) and one line per phase.

## Amend mode

Use amend mode when the user wants to change a spec that already exists, whether or not its implementation has started. The argument looks like `amend specs/<feature> <change>`.

All the rules for the whole skill still apply. Each file is still a gate: show what changed in it, get the user's approval, then move to the next file.

### A1: Load

- If `specs/<feature>/` does not have all three files, stop and tell the user.
- If the change is not in the argument, ask the user for it.
- Read `spec.md`, `plan.md` and `tasks.md`. Note which tasks are done (`[x]`).
- Read the code those done tasks produced, the other specs in `specs/` and the ADRs.

### A2: Challenge the change

Check the change the same way as a new story. Look for overlaps, incongruities and gaps. Also weigh:

- **Rework**: which done tasks it invalidates, and what redoing them costs.
- **Scope**: if the change adds a new feature rather than adjusting this one, recommend a new spec with `/us2spec` instead.
- **Timing**: whether it can wait until the current phase is finished.

Ask your questions in rounds until nothing is left open.

### A3: Decide whether an ADR is needed

Propose an ADR only if the change does at least one of these:

- Changes a public API or contract, such as the CLI, HTTP, events or a file format.
- Changes stored data or its format, or needs a data migration.
- Adds or removes a dependency, a technology or a component.
- Affects other features or contexts beyond this spec.
- Reverses or contradicts an existing ADR.
- Picks between real alternatives, and the choice is hard to undo.

Ask the user to confirm before writing the ADR. Follow the project's existing ADR folder, numbering and format. If the project has no ADRs, ask the user where to put it. Do not write an ADR for clarifications, edge cases or a reshuffle of acceptance criteria.

### A4: Update spec.md

- Edit the FRs and ACs in place, so the spec describes the current behaviour.
- Keep removed items, struck through, with a pointer to the change that removed them: `~~FR-3: ...~~ (removed, C-2)`.
- Add new decisions to "Decisions".
- Add one entry to "Changes":
  `- C-<n> (<YYYY-MM-DD>): <what changed>. Reason: <why>. Affects: <FR/AC IDs>; plan: <phases or none>; tasks: <reopened, added or cancelled IDs>. ADR: <path or none>.`

### A5: Update plan.md

Update the phases, the architecture impact, the risks and the decisions the change affects. If nothing in the plan changes, say so and skip the file.

### A6: Update tasks.md

- **Done tasks**: never uncheck or edit them. If their work must change, add a new rework task, for example `T2.7 Rework <what> (C-<n>)`.
- **Pending tasks that no longer apply**: strike them through and mark them `(cancelled, C-<n>)`.
- **New tasks**: give them the next free ID in their phase, and put `C-<n>` in their "Covers" field.
- Run the checks from Step 4 again.

### A7: Finish

Report:

- The Changes entry.
- The files you changed.
- The ADR you wrote, if any.
- The tasks you reopened, added or cancelled.
