# Serv8:Desk - Business Requirements & Functionality

> Audience: product owners, service-desk leads, and anyone evaluating what
> Serv8:Desk **does for the business**. For architecture read `README.md`; for
> the wire contract read `DESIGN.md`.

## 1. Business Purpose

- Give a responder one surface for every record they work, so triage, problem
  work, estate review, change assessment and security containment do not each
  require a different form-per-field page.
- Make the honest state of a record visible: which clock is running, which
  promise was missed, whether a blast radius is complete, whether a write is
  parked for a human.
- Keep the risky act with the person accountable for it: the desk proposes
  containment and resolves through the gate; it never approves its own proposal.

## 2. Scope

**In scope:** the ticket queue and triage; the major-incident board; problems
and the known-error lookup; the configuration-item estate with blast radius and
drift; change creation and assessment; security cases with containment
proposals.

**Out of scope (owned elsewhere):**

| Concern | Owner |
|---|---|
| Definition and governance edits (catalogue, targets, owners, bindings) | Serv8:Admin |
| The gate decision itself (approve/refuse/delegate) | Serv8:Approvals |
| Requester self-service | Serv8:Portal |
| Availability, capacity, DR, breach watch | Serv8:Board |

## 3. Users and What They Need

| Role | Need | Desk capability |
|---|---|---|
| Service desk agent | Work the soonest-breaching ticket first | Queue ordered by `next_escalation_at`; per-clock badges |
| Service desk agent | Classify a ticket and get the right SLA | Triage resolves the commitment and records the rule |
| Service desk agent | Apply a known workaround | KEDB lookup by symptom |
| Major incident manager | One board for an outage | Major-incident board, one open declaration per service |
| Problem manager | Turn recurrence into a problem | Problem register; confirm with a root cause |
| Configuration manager | Know what a failure would take down | Blast radius with completeness flags |
| Configuration manager | Decide on drift | Drift findings with accept/refuse |
| Change implementer | Submit a change with a rollback plan | New-change dialog with plan and rollback |
| Security analyst | Contain a threat without approving it alone | Propose containment; a separate approver decides |

## 4. Functional Requirements

| ID | Requirement |
|---|---|
| BR-DESK-01 | The queue is ordered by the ticket service (soonest escalation first) and filtered by state. |
| BR-DESK-02 | Triage accepts type, priority, urgency, impact, assignee and a catalogue item; the item resolves the commitment. |
| BR-DESK-03 | Only a `new` ticket is triageable; the buttons are rendered from the record's state. |
| BR-DESK-04 | A gated resolve that the service parks (202) is reported as parked, not as an error, and the ticket becomes `awaiting_approval`. |
| BR-DESK-05 | A breach badge shows when any of the three clocks (TTO/TTU/TTR) was missed. |
| BR-DESK-06 | The known-error lookup reports its bounded window rather than presenting "no match" as "nothing matched". |
| BR-DESK-07 | Blast radius shows `stale`, `truncated`, `is_complete` and `is_split` alongside the affected set. |
| BR-DESK-08 | Containment is a proposal; the desk offers no "apply containment" action. |
| BR-DESK-09 | Every read renders loading, empty, refused and failed distinctly; a refusal names the missing scope. |
| BR-DESK-10 | The app requests the narrowest scope set covering its calls and holds no token. |

## 5. Non-Functional Requirements

| ID | Requirement |
|---|---|
| NFR-DESK-01 | Bootstrap fails closed on an unknown host. |
| NFR-DESK-02 | No client-side re-computation of a deadline, breach probability or blast radius. |
| NFR-DESK-03 | The client is rebuilt on a session change so every mutating call carries the current CSRF token. |
| NFR-DESK-04 | A widget test drives the app to its fail-closed scaffold; client tests prove each wire path. |

## 6. Traceability

Every requirement above traces to the serv8 process it supports:

| Requirement | FitSM process / serv8 service |
|---|---|
| BR-DESK-01..05 | ISRM / `serv8-ticket` |
| BR-DESK-06 | PM / `serv8-problem` |
| BR-DESK-07 | CONFM / `serv8-cmdb` |
| BR-DESK-08 | ISM / `serv8-secops` |
| BR-DESK-09..10 | Cross-cutting (BFF, Shield, RLS) |

## 7. Success Criteria

| KPI | Target |
|---|---|
| Triage without leaving the queue | 100 percent of triage actions |
| Parked writes reported as parked | 100 percent (never as an error) |
| Reads that name the missing scope on a 403 | 100 percent |
| Client-held tokens | zero |
