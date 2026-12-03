# Serv8:Desk - Staff Workbench App

**Website: [serv.sentin8.dev](https://serv.sentin8.dev/)** - the product pages, the design of record per service, and the security model.

## Summary

Serv8:Desk is the staff workbench for the serv8 vertical: the Flutter web app a
service-desk agent, problem manager, configuration manager, change implementer,
security analyst or major-incident manager works in. It reads every record
family the vertical owns through the Sentin8:BFF proxy and never holds a token.

## Motivation

An ITSM vertical that exposes only per-field admin forms makes a responder click
through a form to answer a question the queue already implies. The desk exists
so that triage, problem work, estate review, change assessment and security
containment are each one screen with the record in front of the operator, and
so the one thing the operator must decide - "what do I do next" - is the thing
the UI leads with.

The second motivation is honesty. A gated write that parks is not a failure, a
blast radius that is bounded is not a complete answer, and a refused read is not
a broken page. The desk renders each of those as what it is, because an operator
who learns to distrust the screen routes around it.

## Architecture & High-Level Design

```mermaid
graph TD
    subgraph app["Serv8:Desk (Flutter web)"]
        SHELL["DeskShell<br/>sidebar + destination"]
        PAGES["Tickets · Major · Problems ·<br/>Estate · Changes · Security"]
        CLIENT["DeskClient<br/>typed BFF calls"]
        TRANS["BffTransport<br/>wraps sentin8 BffApiClient"]
    end
    BFF["Sentin8:BFF<br/>token custody, CSRF, proxy"]
    subgraph svc["serv8 services"]
        TKT["serv8-ticket"]
        PRB["serv8-problem"]
        CMDB["serv8-cmdb"]
        CHG["serv8-change"]
        SEC["serv8-secops"]
        CAT["serv8-catalog"]
    end

    SHELL --> PAGES --> CLIENT --> TRANS -->|"/proxy/{service}/..."| BFF
    BFF --> TKT & PRB & CMDB & CHG & SEC & CAT
```

## Key Traits and Data Structures

- `DeskContext` - runtime context, auth provider and the typed client, kept in
  step: the client is rebuilt whenever the session changes so a mutating call
  carries the current CSRF token.
- `DeskClient` - one method per endpoint the desk uses, each documented with the
  route it calls. Models (`Ticket`, `Problem`, `Ci`, `BlastRadius`, `Change`,
  `SecurityCase`, `CatalogItem`) mirror the wire shapes; nullable wire fields
  stay nullable.
- `BffTransport` - the seam over `sentin8::BffApiClient`. It adds `PATCH` (the
  one verb the SDK client does not name) and unwraps the BFF envelope.
- `AsyncView<T>` - the four states every read renders: loading, empty, refused,
  failed. A refusal names the scope; a failure offers a retry.

## Rationale, Trade-offs, and Alternatives

**Why one app, not an app per service.** The desk's job is cross-record: a
triage needs the ticket and the catalogue item; a change assessment needs the CI
graph; a problem needs the closed incidents. An app per service would force the
operator to correlate by hand, which is the work the vertical exists to remove.

**Why the client is typed rather than a generic proxy passthrough.** A generic
client that forwards any path would let a screen call an endpoint the desk has
no scope for, and the failure would surface as a mystery 403 at click time. A
typed client makes the desk's whole surface reviewable in one file.

**Why the app owns its own transport seam.** `sentin8::BffApiClient` builds the
proxy path and headers, but does not expose `PATCH` and returns an `ApiResponse`
with platform-specific envelope unwrapping. Wrapping it once keeps the wire
contract in one place and makes widget tests possible without a network.

## Security & Compliance

- No token in the client. The BFF attaches the server-side credential; the
  browser holds only the HttpOnly session cookie and the CSRF token.
- Every admin action the desk performs is scope-checked by the target service,
  not by the desk. The desk requests the narrowest scope set that covers its
  calls (`service-registration.json`).
- Bootstrap fails closed: an unresolved instance host renders an error scaffold,
  never a guessed instance.

## Run it

```bash
make start   # backend deps up, then the Flutter web dev server on :3200
make test    # widget + client tests
make build   # the web bundle
```
