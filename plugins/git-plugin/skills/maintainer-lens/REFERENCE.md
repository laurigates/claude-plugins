# Maintainer Lens — Worked Example

## The FS_IOC_SETFLAGS fallback (linux-fsdevel, 2026-12)

A reply to koraynilay's fileattr v4 series asked to keep a
FS_IOC_SETFLAGS fallback from a companion "may-share" series next to
`get_only_masks`, so that ocfs2 could set `has_masks` "with only its five
xflags". Amir Goldstein declined
(`<CAOQ4uxhoUrfo+3pXk5c5aAEuCLC3HQ-Ca73FQa9r1Nir5YtNyg@mail.gmail.com>`):

> This complicates the API contract and works against the end goal
> of converting modern filesystems to use only one API flavor.

Two days earlier he had stated the goal, the precondition, and the route
that became `get_only_masks`
(`<CAOQ4uxjP+RoLg15gnijBUE666fvK3WJW+-=GgVOjZSSMSwuyRw@mail.gmail.com>`):

> ocfs2 can advertise read-only flags in get without accepting masks
> in set, so its legacy requests are passed as is.
>
> The long term goal is for all fs methods to be converted to deal only
> with the canonical masked format, so they don't need to carry legacy
> code and all conversions will be done in the vfs.  A fs should accept
> masks in set only when all its writable flags can be expressed with xflags,
> which may require adding new xflags first (e.g. DIRSYNC).

### What the lens would have flagged

Four checklist items:

1. **Relaxes a precondition:** ocfs2 with `has_masks` and six writable
   flags that have no xflag.
2. **Second way to do it:** the fallback adds a second request shape.
3. **A route they proposed covers it:** `get_only_masks` already covered
   MAYSHARE, a read-only flag.
4. **Future case they put off:** the case for the fallback rested on
   future writable flags.

Our own A/B comparison had noted that the fallback partly walked back his
direction and cost a second request shape; we weighted a passing ocfs2
test above it. The reply that fits leads with `get_only_masks` for
MAYSHARE and offers the fallback only for the case he named himself: a
writable xflag on a filesystem with many `_FL` flags not worth converting.

### Sorting need, mechanism and remark

The case was not one-sided. On 2026-11-30 he called the ocfs2 request
"very reasonable" and said converting every filesystem "is going to be a
long mission"
(`<CAOQ4uxhb3bfsctKMtNZMEx35ofBw6rzsLP8SiX27TroscuQeTw@mail.gmail.com>`).
The first was **a need he agreed to**, and `get_only_masks` met it. The
second was **a remark**, not a request to solve the conversion problem.
His last mail before the reply narrowed the freeze rule to read-only flags
(`<CAOQ4uxg-WYz6zu8LZbVrgBfS7rJx0hMeX9tZkLQ=WnYznjfOkA@mail.gmail.com>`):

> Hopefully, the work on the may-share flag came just at the right time
> to allow for the ro_mask exception, so observing the guideline for
> new read-only flags seems doable.

The later mail narrows the earlier ones, so it counts.

### The lens predicts a yes too

The earlier ocfs2 request asked only to advertise a read-only flag for a
present need (MAYSHARE, read-only btime), and he agreed in the 2026-11-30
mail (`<CAOQ4uxhb3bfsctKMtNZMEx35ofBw6rzsLP8SiX27TroscuQeTw@mail.gmail.com>`):
"I agree with the request, it makes a lot of sense". A present
need, built on a mechanism he proposed: the lens predicts acceptance.

## Applying it to a GitHub PR

The same sort works on a GitHub thread. Quote the maintainer's review
comments, issue comments and design docs with their URLs instead of
Message-IDs. Typical signals:

| Their words | Kind |
|---|---|
| "We want X to be the only way to …" | Stated end goal |
| "Only if …", "This must not …" | Precondition |
| A closed-unmerged PR with "we decided against …" | Past objection |
| "Happy to take a PR that …" | Accepted mechanism |
| "Maybe later", "out of scope for now" | Put off — not a basis to argue from |
