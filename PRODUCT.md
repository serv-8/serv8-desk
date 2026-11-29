# Serv8:Desk - the staff workbench

The service desk's own surface. Every record a responder works - tickets,
major incidents, problems and known errors, configuration items, changes and
security incidents - in one place, without a form-per-field admin page.

## What it demonstrates

- **The queue is ordered by the clock, not the client.** A ticket that will
  breach soonest is at the top even after a filter change, because the ticket
  service orders by `next_escalation_at` first.
- **Triage resolves the commitment in the same act.** Classifying a ticket
  against a catalogue item asks Serv8:Catalog for the matching rule, and the
  rule that matched is recorded on the ticket so the choice is auditable.
- **A park is a success, not an error.** A gated resolve that returns `202` is
  shown as "parked for approval", because the gate held the write and a human
  now decides. Treating it as a failure teaches an operator to retry a write
  that is already waiting.
- **Blast radius carries its own honesty flags.** `stale`, `truncated`,
  `is_complete` and `is_split` are shown, so a reviewer can tell a complete
  answer from a bounded one.
- **Containment is proposed here, approved elsewhere.** The desk never offers
  "apply containment", because the proposer must not approve their own action.

## Who it serves

| Role | What they do on the desk |
|---|---|
| Service desk agent | Works the queue, triages, resolves, confirms fixes |
| Major incident manager | Declares and works the war-room board |
| Problem manager | Confirms problems and publishes known errors |
| Configuration manager | Reviews drift and computes blast radius |
| Change implementer | Submits changes and reads the risk assessment |
| Security analyst | Proposes containment on a case |
| Process owner | Reads the gate ledger the queue surfaces |

## What it never does

- It never recomputes a deadline, a breach probability, or a blast radius. Those
  belong to the service; the desk displays what the service computed.
- It never holds a token. Every call rides the Sentin8:BFF proxy, which attaches
  the server-side credential.
- It never resolves a security case or applies a containment. Those are gated
  acts recorded through Serv8:Approvals.

## Full documentation

- `DESIGN.md` - the architecture and the BFF contract
- `BUSINESS.md` - the requirements and the role traceability
- `SECURITY.md` - the platform security model this app inherits
