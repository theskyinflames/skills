# Review checklist

Use this to check a draft before delivering it (Create mode) or to audit an existing prompt (Review mode). In Review mode, report the failed items in order of impact, quoting the part of the prompt involved.

## Structure

- [ ] The role and goal fit in two sentences.
- [ ] The sections follow the template order, and the dynamic content comes after all static content.
- [ ] The finish condition and the output format are explicit.

## Criteria and policies

- [ ] Every category or decision has a testable criterion, not an adjective.
- [ ] There is a rule for overlapping categories and a default for "none of the above".
- [ ] Every policy maps to a criterion.
- [ ] No two rules contradict each other.

## Style

- [ ] Rules carry their reasons.
- [ ] No all-caps shouting or stacked "NEVER/ALWAYS" emphasis.
- [ ] Examples are few and cover real edge cases only.
- [ ] What each tool does is explained in the tool's own description, not in the prompt.

## Safety

- [ ] Untrusted input is named as data, not instructions.
- [ ] The prompt says how to respond to injected orders: don't comply, and flag them in the output.
- [ ] Every hard limit is enforced in code or tools (removed, restricted or approval-gated), not only in the prompt.

## Testing

- [ ] A test set exists.
- [ ] It covers the category boundaries, a no-match input, at least one injection attempt and each irreversible tool.
