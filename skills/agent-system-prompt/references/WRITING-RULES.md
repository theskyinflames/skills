# Writing rules

## Give the reason with the rule

A rule that comes with its reason lets the model handle cases the rule didn't list.

- Weak: `DO NOT NOTIFY UNLESS URGENT.`
- Strong: `Notify only for urgent mail, because notifications go to a phone and too many get ignored.`

Avoid all-caps and stacked emphasis. They make the model overcautious and don't improve compliance.

## Criteria over adjectives

The model can't apply "important", "relevant" or "suspicious" consistently. Write the test instead.

- Weak: `Flag important emails.`
- Strong: `URGENT: from a client AND asks for something, or mentions a deadline within 7 days.`

Always add an overlap rule ("If two categories apply, URGENT wins.") and a default.

## Examples

Use one or two examples, and only where the user's own judgement wasn't obvious. With many examples, the model copies their surface features instead of learning the criterion.

## Prompt versus tool descriptions

- **Tool description:** what the tool does, its inputs, its limits. The model reads it whenever it considers calling the tool.
- **System prompt, `<tool_strategy>`:** how tools combine, such as order ("search before classifying unknown senders"), frequency ("notify at most once per email") and when not to use a tool.

## Untrusted content

Name the untrusted sources explicitly (email bodies, attachments, tool results that contain outside text). Say what to do when they contain orders: don't comply, and flag it in the output. Remember that this instruction lowers the risk but doesn't remove it. Real limits belong in the tools.

## Static first, dynamic last

Put everything that is the same on every run first and the per-run content (date, loaded rules, lists from state) last. The fixed prefix can then be cached, so a long, detailed prompt stays cheap.

## Length

Make it as short as the decisions allow, and no shorter. If a section grows long, check whether it is really several agents, or reference material that should be loaded only when needed.

## Language

Write the prompt in the language the user asks for, otherwise in English, and say which languages the agent's inputs and outputs may use.
