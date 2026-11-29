# Serv8:Desk - Detailed Design Document

## 1. Scope & Context

**Owned by the desk:**

- The staff UX for the serv8 record families: tickets, major incidents,
  problems and known errors, configuration items, changes and security cases.
- The client-side contract layer (`lib/models.dart`) mirroring each service's
  response shape.
- The BFF proxy call surface (`lib/desk_client.dart`), one method per endpoint.

**Explicitly NOT owned (consuming/delegating):**

| Concern | Owner |
|---|---|
| Ticket state machine, commitment resolution, gate evaluation | `serv8-ticket`, `serv8-catalog`, `serv8-agent` |
| Problem clustering, known-error publication | `serv8-problem` |
| CI graph traversal, blast radius, drift detection | `serv8-cmdb` |
| Change risk assessment, release/deployment | `serv8-change` |
| Security case lifecycle, containment execution | `serv8-secops` |
| Token custody, CSRF, proxy | Sentin8:BFF |
| Identity, scopes | Sentin8:Auth, Sentin8:Shield |

## 2. Runtime Architecture

```mermaid
graph TD
    subgraph boot["Bootstrap (fail closed)"]
        RC["fetchRuntimeContext<br/>from the origin"]
        AUTH["BffAuthProvider.init<br/>check BFF session"]
        CTX["DeskContext<br/>runtime + auth + client"]
    end
    subgraph ui["UI"]
        SHELL["DeskShell"]
        PAGES["six destination pages"]
        STATES["AsyncView / Empty / Error / Panel"]
    end
    subgraph io["I/O"]
        CLIENT["DeskClient"]
        TRANS["BffTransport"]
    end
    RC --> AUTH --> CTX
    CTX --> SHELL --> PAGES --> STATES
    PAGES --> CLIENT --> TRANS
    TRANS -->|"/proxy/{service}/v1/..."| BFF["Sentin8:BFF"]
```

**Request lifecycle - a triage:**

```mermaid
sequenceDiagram
    autonumber
    participant A as agent
    participant D as DeskClient
    participant T as serv8-ticket
    participant C as serv8-catalog
    A->>D: triage(id, priority, item_id)
    D->>T: PATCH /proxy/ticket/v1/incidents/{id}
    T->>C: POST resolve-commitment(item, priority, type)
    C-->>T: (service_level_id, rule_id)
    T-->>D: TicketView (state=triaged, rule recorded)
    D-->>A: queue refreshed
```

## 3. Data Model

The desk owns no tables. It stores nothing and caches nothing: every render is a
fresh read, because a cached ticket is a ticket whose clock may already have
breached.

## 4. API Surface

Every call is `GET|POST|PATCH|PUT /proxy/{service}/v1/...`, where `{service}` is
the enrolled identity without the vertical prefix (`serv8-ticket` → `ticket`),
which `resolve_service_identity` canonicalizes server-side.

| Method | Proxy path | Purpose |
|---|---|---|
| GET | `/proxy/ticket/v1/incidents` | the queue |
| GET | `/proxy/ticket/v1/incidents/{id}` | one ticket |
| PATCH | `/proxy/ticket/v1/incidents/{id}` | triage |
| POST | `/proxy/ticket/v1/incidents/{id}/transition` | a state move |
| POST | `/proxy/ticket/v1/incidents/{id}/resolve` | gated resolve (202 = parked) |
| GET/POST | `/proxy/ticket/v1/incidents/{id}/messages` | the thread |
| GET/POST | `/proxy/ticket/v1/major-incidents` | the board |
| GET | `/proxy/problem/v1/problems` | problems |
| POST | `/proxy/problem/v1/problems/{id}/confirm` | confirm |
| POST | `/proxy/problem/v1/known-errors/lookup` | KEDB search |
| GET | `/proxy/cmdb/v1/cis` | the estate |
| POST | `/proxy/cmdb/v1/blast-radius` | blast radius |
| GET | `/proxy/cmdb/v1/drift` | drift findings |
| POST | `/proxy/cmdb/v1/drift/{id}/decide` | drift decision |
| GET/POST | `/proxy/change/v1/changes` | changes |
| GET | `/proxy/secops/v1/security-incidents` | security cases |
| POST | `/proxy/secops/v1/security-incidents/{id}/containment` | propose |
| GET | `/proxy/catalog/v1/items` | classification targets |

## 5. Cross-Cutting Concerns

- **Authentication.** The BFF holds the token; the desk sends only the session
  cookie (browser) or an opaque session id (native) and the CSRF token on
  mutations. `BffAuthProvider` is the one source of the CSRF token.
- **Platform seam.** `app_context.dart` imports no browser library. The
  sign-in redirect goes through `web_redirect.dart`, which resolves to the real
  `window.location` on the browser and a fail-closed stub elsewhere - the same
  conditional-import seam the SDK uses for `hostname_source`. Without it the
  whole tree is unloadable on the VM and no widget test can run.
- **Errors.** `BffTransport` returns a `BffResult` carrying the status; the
  client throws a `DeskApiException` with that status, so `AsyncView` can render
  a permission differently from a failure.
- **Themes.** The desk imports no colours; `sentin8ThemeForContext` resolves
  tenant branding and the WCAG floor.

## 6. Failure Modes & Recovery

| Failure | Behaviour |
|---|---|
| Unknown instance host | Fail-closed error scaffold; no guessed instance |
| No BFF session | SDK landing page; sign-in redirects through the BFF |
| A read returns 403 | Rendered as "Not permitted" naming the scope; no retry |
| A read returns 5xx | Rendered as a failure with a retry |
| A gated resolve returns 202 | Rendered as "parked for approval"; the queue refreshes |
| The BFF is unreachable | Every read fails and retries; the shell stays usable |

## 7. Concurrency & Performance Model

Reads are issued per page mount and per explicit refresh; there is no polling
loop, because a desk operator works a queue deliberately, not a dashboard. A
page load fans out to one call per service it needs, in parallel via separate
`Future`s rendered by independent `AsyncView`s, so a slow service does not block
the rest of the page.

## 8. Invariants

1. The desk never holds a token.
2. The desk never recomputes a service-computed value.
3. A parked write is never rendered as an error.
4. Actions are rendered from the record's state, not from a role the client
   guesses at.
5. Bootstrap fails closed.

## 9. Testing Strategy

- **Widget:** `DeskApp` with no network renders the fail-closed scaffold.
- **Client:** a fake `BffTransport` proves each wire path - the queue load, a
  `PATCH` triage, a `202` park, and a `403` surfacing as a permission.
- **Model:** pure functions (`breached`, `triageable`, `BffResult.ok`) are unit
  tested.

## 10. Open Questions

- **Real-time queue updates.** The ticket service publishes events; the desk
  could subscribe through the BFF SSE tier. Deferred until the desk's polling
  cadence is measured against operator expectation.
- **Bulk actions.** Mass-triage and mass-assign are deliberately absent; they
  change the per-record audit trail and need a design of their own.
