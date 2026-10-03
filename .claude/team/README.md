# The Meadow team

Six agents that build Meadow. They are different from the reviewer personas in
`.claude/agents/README.md`: those critique the product; these make it.

| Agent | Role | Model |
|---|---|---|
| `meadow-orchestrator` | Takes your request, delegates, writes the reply | Haiku |
| `meadow-engineer` | Builds features to the quality gates | Opus |
| `meadow-designer` | Researches and designs in Figma | Opus |
| `meadow-simplifier` | Makes working code simpler, never different | Opus |
| `meadow-tester` | Uses the app like a real person and reports | Sonnet |
| `meadow-marketing` | Photo posts in Figma, on request only | Opus |

## Starting the team

Run the orchestrator as the **main session**, so it is the one talking to
you. From the repo root:

```
claude --agent meadow-orchestrator
```

Then talk to it normally. It calls the others. (Calling it with
`@meadow-orchestrator` from another session also works: subagents can start
subagents up to three levels deep. But then two agents sit between you and
the work.)

## The loop

1. You ask for something.
2. The orchestrator sends design work to the designer and code work to the
   engineer.
3. After the engineer finishes, the orchestrator sends the result to the
   simplifier, then to the tester.
4. Each bug the tester finds goes straight back to the engineer. This repeats
   until the tester reports no blocking issues, or three rounds pass.
5. The orchestrator tells you what changed and what you must check on a phone.

## Shared files

| File | Owner | Purpose |
|---|---|---|
| `QUALITY_GATES.md` | engineer, simplifier | The numbers code must meet, and how each is measured |
| `CONVENTIONS.md` | engineer | How Meadow code is written. The engineer adds to it |
| `DESIGN_STANDARDS.md` | designer, marketing | What good work looks like, and the patterns that get rejected |
| `ENVIRONMENT.md` | everyone | Where agents may work, and the commands that build and run the app |

Each agent also keeps its own memory in `.claude/agent-memory/<agent>/`.

## What is not done yet

- **Most gates are not measurable yet.** The app has no test target in its
  Xcode scheme, so coverage and mutation testing cannot run. Cognitive
  complexity, Halstead difficulty and CRAP have no Swift tool installed. See
  `QUALITY_GATES.md`: until the tooling exists, the gates apply to new and
  changed code by review, and the engineer must say which ones it could not
  measure.
- **Marketing does not post.** On this work laptop agents may not sign in to
  personal or marketing accounts. The marketing agent prepares each post (the
  image and the caption), and you publish it.
