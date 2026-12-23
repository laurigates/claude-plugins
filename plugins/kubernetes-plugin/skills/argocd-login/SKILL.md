---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: argocd-login
description: "ArgoCD CLI auth with SSO and gRPC-Web. Use when the user mentions ArgoCD login, argocd authentication, SSO auth, or accessing ArgoCD applications and clusters."
user-invocable: false
allowed-tools: Bash(argocd login *), Bash(argocd context), Bash(argocd account get-user-info *), Bash(argocd app list *), Bash(argocd app get *), Bash(argocd app resources *), Bash(argocd cluster list *), Bash(argocd cluster get *), Bash(argocd proj list *), Bash(argocd proj get *), Read, Grep, Glob
---

# ArgoCD CLI Login

Log the `argocd` CLI in to an ArgoCD server with SSO, then read applications, clusters and projects.

## When to Use This Skill

| Use this skill when... | Use kubernetes-operations instead when... |
|---|---|
| Authenticating to ArgoCD CLI via SSO | Working directly with kubectl against the cluster |
| Resolving ArgoCD CLI auth errors before running argocd commands | Inspecting Kubernetes workloads without going through ArgoCD |
| Setting up gRPC-Web access to an ArgoCD server behind a proxy | Using kubectl-debugging to debug a specific pod or node |

## Log In

1. **Find the server.** `<argocd-server>` is a host name without `https://`. List the servers this machine already knows; the current one has a `*`:

   ```bash
   argocd context
   ```

   If none fits, ask the user for the host name.

2. **Log in.** The command waits for the browser step and then exits, so run it in the background or with a long timeout:

   ```bash
   argocd login <argocd-server> --grpc-web --sso
   ```

   | Flag | Use |
   |------|-----|
   | `--sso` | SSO through the browser. The callback listens on `localhost:8085` (`--sso-port` changes it) |
   | `--grpc-web` | For a server behind a proxy or ingress that does not pass HTTP/2. Not needed for SSO as such |
   | `--sso-launch-browser=false` | Print the URL instead of opening a browser |
   | `--sso --no-browser` | Device-code flow, for a machine without a browser (recent CLI versions; check `argocd login --help`) |
   | `--core` | Skip the ArgoCD API server and use the Kubernetes API with the current kube context |

3. **Ask the user to finish the login in the browser.**

4. **Verify.** `Logged In: true` means the token is valid. Read the output: with an expired token the command can still exit 0 and print `Logged In: false`.

   ```bash
   argocd account get-user-info
   ```

## After Login

```bash
# Applications
argocd app list
argocd app get <app-name>
argocd app get <app-name> --show-operation
argocd app resources <app-name>

# Clusters and projects
argocd cluster list
argocd cluster get <server-url-or-name>
argocd proj list
argocd proj get <project-name>
```

Syncing an application changes the cluster. It is not in this skill's allowed tools: propose `argocd app sync <app-name>` (first with `--dry-run`) and run it only when the user asks for it.

## Troubleshooting

| Symptom | Action |
|---------|--------|
| Browser does not open | Open the URL the CLI prints. It must reach `localhost:8085` on the machine that runs the CLI, so over SSH forward that port or use `--no-browser` |
| `Unauthenticated`, `token is expired`, `invalid session` | Log in again |
| Login hangs, or HTTP/2, `Unavailable` or `transport` errors | Add `--grpc-web`; if it still hangs before the browser step, add `--skip-test-tls` |
| Permission denied after a successful login | RBAC of the account, not the login. Check the groups in `argocd account get-user-info` |

## Session Storage

The CLI stores its contexts and tokens in `~/.config/argocd/config` (or under `$ARGOCD_CONFIG_DIR` or `$XDG_CONFIG_HOME/argocd`; an existing `~/.argocd` is still used). The file holds bearer tokens: do not print or commit it. A token has the rights that ArgoCD RBAC gives the account.

The [ArgoCD MCP server](https://github.com/argoproj-labs/mcp-for-argocd) does not use this session. It reads `ARGOCD_BASE_URL` and `ARGOCD_API_TOKEN` from its environment, so `argocd login` does not fix its authentication errors.

## Related Skills

- **Kubernetes Operations** - For kubectl operations on ArgoCD-managed resources
- **Helm Release Management** - For releases that ArgoCD does not manage

## References

- [ArgoCD CLI Documentation](https://argo-cd.readthedocs.io/en/stable/user-guide/commands/argocd/)
- [ArgoCD SSO Configuration](https://argo-cd.readthedocs.io/en/stable/operator-manual/user-management/#sso)
- [argocd login](https://argo-cd.readthedocs.io/en/stable/user-guide/commands/argocd_login/)
