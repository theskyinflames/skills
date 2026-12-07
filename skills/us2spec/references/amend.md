# us2spec: Amend mode

Use amend mode when the user wants to change a spec that already exists, whether or not its implementation has started. The argument looks like `amend specs/<feature> <change>`.

All the rules for the whole skill still apply. Each file is still a gate: show what changed in it, get the user's approval, then move to the next file.

## A1: Load

- If `specs/<feature>/` does not have all three files, stop and tell the user.
- If the change is not in the argument, ask the user for it.
- Read `spec.md`, `plan.md` and `tasks.md`. Note which tasks are done (`[x]`).
- Read the code those done tasks produced, the other specs in `specs/` and the ADRs.

## A2: Challenge the change

Check the change the same way as a new story. Look for overlaps, incongruities and gaps. Also weigh:

- **Rework**: which done tasks it invalidates, and what redoing them costs.
- **Scope**: if the change adds a new feature rather than adjusting this one, recommend a new spec with `/us2spec` instead.
- **Timing**: whether it can wait until the current phase is finished.

Ask your questions in rounds until nothing is left open.

## A3: Decide whether an ADR is needed

Propose an ADR only if the change does at least one of these:

- Changes a public API or contract, such as the CLI, HTTP, events or a file format.
- Changes stored data or its format, or needs a data migration.
- Adds or removes a dependency, a technology or a component.
- Affects other features or contexts beyond this spec.
- Reverses or contradicts an existing ADR.
- Picks between real alternatives, and the choice is hard to undo.

Ask the user to confirm before writing the ADR. Follow the project's existing ADR folder, numbering and format. If the project has no ADRs, ask the user where to put it. Do not write an ADR for clarifications, edge cases or a reshuffle of acceptance criteria.

## A4: Update spec.md

- Edit the FRs and ACs in place, so the spec describes the current behaviour.
- Keep removed items, struck through, with a pointer to the change that removed them: `~~FR-3: ...~~ (removed, C-2)`.
- Add new decisions to "Decisions".
- Add one entry to "Changes":
  `- C-<n> (<YYYY-MM-DD>): <what changed>. Reason: <why>. Affects: <FR/AC IDs>; plan: <phases or none>; tasks: <reopened, added or cancelled IDs>. ADR: <path or none>.`

## A5: Update plan.md

Update the phases, the architecture impact, the risks and the decisions the change affects. If nothing in the plan changes, say so and skip the file.

## A6: Update tasks.md

- **Done tasks**: never uncheck or edit them. If their work must change, add a new rework task, for example `T2.7 Rework <what> (C-<n>)`.
- **Pending tasks that no longer apply**: strike them through and mark them `(cancelled, C-<n>)`.
- **New tasks**: give them the next free ID in their phase, and put `C-<n>` in their "Covers" field.
- Run the checks from Step 4 of SKILL.md again.

## A7: Finish

Report:

- The Changes entry.
- The files you changed.
- The ADR you wrote, if any.
- The tasks you reopened, added or cancelled.
