# Actions Billing Usage: Reference

Detail for [SKILL.md](SKILL.md).

## Budgets API

The budgets API ([REST: budgets](https://docs.github.com/en/rest/billing/budgets))
supports full create, read, update and delete for an organization. `budget_scope` is `organization` or
`repository` (`budget_entity_name: "<owner>/<repo>"`), and `budget_type` is
`ProductPricing` (all of Actions) or `SkuPricing` (one runner SKU). Two gaps
to plan around:

- **What a repo-scoped hard stop blocks is undocumented.** The docs say only
  that "if any budget with *Stop usage* enabled is exhausted, additional usage is
  blocked", not whether a repository budget blocks that repository or the whole
  org. Until that is settled, set repository budgets alert-only
  (`prevent_further_usage: false`). Keep the org budget as the single hard stop.
- **Terraform cannot manage them.** `integrations/github` 6.13.0 has no budget
  resource. The open request
  ([#3561](https://github.com/integrations/terraform-provider-github/issues/3561))
  proposes enterprise budgets only. Declare budgets in a version-controlled file
  and diff it against the API on a schedule instead.

## Why it changes the answer

In a portfolio runner audit, the plan was to move cheap jobs to a 1-CPU runner,
and the expected win sat in the private repos with real pipelines. The billing
API said **one** repo — a *public* plugin collection with no build step worth
mentioning — was the large majority of standard-Linux minutes, driven purely by
scheduled audits and PR automation. Every private repo that would have been
optimized first was ≈0 minutes. The month-over-month trend (roughly tripling
over a quarter, with the first net charges arriving) was what justified acting
at all. Without that one query the work would have landed almost entirely in
the wrong repos.
