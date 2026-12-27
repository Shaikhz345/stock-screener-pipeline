# 011: Automating dbt

**Date:** 2026-12-27
**Status:** Accepted, built 2026-12-27

## Context

Prices load automatically each weekday night (see 010), but the screener
tables only update when dbt is run by hand.

## Decision

Run dbt on a schedule with GitHub Actions.

- **Schedule:** 03:17 UTC, Tuesday to Saturday. That is 10:17 PM in New York
  in winter and 11:17 PM in summer, Monday to Friday, after the 9:45 PM
  price retry.
- **What runs:** all models, then all data tests.
- **Manual runs:** can also be started by hand from GitHub.
- **AWS access:** GitHub gets temporary credentials for each run through
  OpenID Connect (OIDC). No AWS keys are stored in GitHub.
- **Permissions:** a separate AWS role that only the main branch of this
  repository can use.
- **Alerts:** GitHub emails when a run fails.

## Alternatives considered

- **Container on AWS:** more parts to build and maintain, and a small cost per
  run. Run history would not be visible to people viewing the repository.
- **AWS keys stored as GitHub secrets:** simpler, but long-lived keys can leak
  and must be replaced by hand.

## Consequences

- GitHub may start scheduled runs late. That is fine for a nightly update.
- dbt runs even if the price load failed. The tables then keep the previous
  day's prices.
- GitHub turns off scheduled workflows in public repositories after 60 days
  without activity.