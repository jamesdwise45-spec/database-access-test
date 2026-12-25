# Database access test

A sample Postgres database with seven common access mistakes, a test that tries to abuse them, and the fixes.

| | Before | After |
|---|---|---|
| Attacks that got through | 8 of 13 | 0 of 13 |
| Normal uses that still work | 5 of 5 | 5 of 5 |

The database uses Supabase's role names (`anon` and `authenticated`) and its `auth.uid()` helper. The hotels and people are made up, and the mistakes were planted on purpose. It isn't a client project.

## What was wrong, and the fix

| Mistake | Fix |
|---|---|
| Row-level security was never turned on for the research notes, so anyone could read them | Turn it on and remove public access |
| The hotel rule returned every row, including unpublished hotels. The room rule had the same problem | Only return rows for published hotels |
| Private rates sat beside public rates, and a row rule can't hide one column | Let visitors read only the named public columns |
| Any signed-in visitor could read the mailing list | Visitors can add an address and nothing else |
| People could edit their own `role` and become an admin | Let them change only their name |
| An export view ran with its owner's rights and skipped the rules on the tables behind it | Remove public access and set `security_invoker` |
| The AI limit trusted an ID sent by the visitor, so a new ID meant a fresh limit | Count by signed-in account and add one overall cap |

The mistakes are in [before.sql](before.sql) and the fixes are in [fixes.sql](fixes.sql).

## Run it

Needs Node 20 or newer. Postgres runs inside Node through PGlite, so there's no database to install.

```
npm install
npm test
```

Each attack is a direct database request made as a logged-out visitor or a signed-in user. The test checks what came back instead of trusting that a rule exists, then runs the same list again after the fixes.

## What this doesn't cover

It runs on a local database, not a hosted Supabase project. File storage, sign-in settings and many requests at the same moment aren't tested.

Built by James Wise with Claude Code. The AI wrote most of the code.
