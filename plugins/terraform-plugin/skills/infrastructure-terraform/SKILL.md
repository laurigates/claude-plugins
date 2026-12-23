---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: infrastructure-terraform
description: "Terraform IaC: HCL, state management, modules, plan-apply workflows. Use when the user mentions Terraform, HCL, terraform plan/apply, tfstate, or IaC provisioning."
user-invocable: false
allowed-tools: Glob, Grep, Read, Bash(terraform init *), Bash(terraform plan *), Bash(terraform validate *), Bash(terraform fmt *), Bash(terraform show *), Bash(terraform graph *), Bash(terraform state list *), Bash(terraform state show *), Bash(terraform state pull *), Bash(tflint *), Bash(trivy config *), Bash(checkov *), Bash(opa eval --data policy.rego --input tfplan.json *), Bash(dot *), Edit, Write, TodoWrite
---

# Infrastructure Terraform

Expert knowledge for Infrastructure as Code using Terraform with focus on declarative HCL, state management, and resilient infrastructure.

## When to Use This Skill

| Use this skill when... | Use a `tfc-*` sibling instead when... |
|---|---|
| Writing or modifying Terraform HCL configuration locally | Inspecting Terraform Cloud run state via API (`tfc-run-status`) |
| Running `terraform init/plan/apply/destroy` against a backend | Reading TFC plan/apply log streams (`tfc-run-logs`) |
| Designing module structure, providers, or remote backends | Analyzing structured plan JSON from a TFC run (`tfc-plan-json`) |
| Debugging local state, drift, or import workflows | Listing or filtering TFC run history (`tfc-list-runs`, `tfc-workspace-runs`) |

## Core Expertise

**Terraform & IaC**
- **Declarative Infrastructure**: Clean, modular, and reusable HCL code
- **State Management**: Protecting and managing Terraform state with remote backends
- **Providers & Modules**: Leveraging community and custom providers/modules
- **Execution Lifecycle**: Mastering the plan -> review -> apply workflow

## Infrastructure Provisioning Process

1. **Plan First**: Always generate `terraform plan` and review carefully before changes
2. **Modularize**: Break down infrastructure into reusable and composable modules
3. **Secure State**: Use remote backends with locking to protect state file
4. **Parameterize**: Use variables and outputs for flexible and configurable infrastructure
5. **Destroy with Caution**: Double-check plan before running `terraform destroy`

## Plan Output and the State Lock

`plan`, `apply`, `destroy`, `refresh`, `import` and the writing `state`
subcommands (`mv`, `rm`, `push`, `replace-provider`) hold the remote backend
lock for their whole run (`-lock=true` is the default). Never pipe them into a
reader that exits early (`head`, `sed -n …q`, `grep -m N`, `grep -q`). The
reader closes the pipe, SIGPIPE kills terraform mid-run, and the lock is left
behind. Every later plan fails, CI applies included, until someone unlocks it
by hand. Wrappers such as `just plan | head` do the same.

```bash
# Instead of: terraform plan | head -20
mkdir -p tmp && terraform plan -no-color > tmp/tf-plan.txt 2>&1
# then Read tmp/tf-plan.txt, or head/grep the finished file
```

terraform-plugin's `terraform-lock-pipe-guard.sh` hook blocks a direct
`tofu`/`terraform` invocation piped this way. For a wrapper it only warns,
because it cannot see the recipe body.

**Recovering an orphaned lock** (`Error acquiring the state lock`):

1. Confirm no run still holds it: `pgrep -x terraform` (or `pgrep -x tofu`).
   Do not use `pgrep -f`: it matches unrelated processes whose environment
   strings contain the word.
2. Check the lock's `Who` in the error. Unlock only a lock whose `Who` is your
   own `user@host`; anyone else's may belong to a live run.
3. `terraform force-unlock -force <LOCK_ID>` (or `tofu force-unlock -force <LOCK_ID>`),
   with the ID from the error message.

## Essential Commands

```bash
# Core workflow
terraform init                   # Initialize working directory
terraform plan -out=tfplan       # Save the execution plan
terraform show tfplan            # Review it
terraform apply tfplan           # Apply exactly that plan
terraform plan -destroy -out=tfplan  # Plan a teardown, then show and apply it

# State inspection
terraform state list            # List all resources
terraform state show <resource> # Show specific resource
terraform state pull > backup.tfstate  # Backup state

# Validation and formatting
terraform validate              # Validate configuration
terraform fmt -recursive        # Format all files recursively
terraform fmt path/to/dir       # Format specific directory
terraform graph | dot -Tsvg > graph.svg  # Dependency graph

# Working with directories (use -chdir to stay in repo root)
terraform -chdir=gcp fmt        # Format files in gcp/ directory
terraform -chdir=gcp validate   # Validate gcp/ configuration
terraform -chdir=gcp plan       # Plan from specific directory
terraform -chdir=modules/vpc init  # Init module directory

# Debugging (set TF_LOG on the command: an export does not reach the next Bash call)
mkdir -p tmp && TF_LOG=DEBUG TF_LOG_PATH=tmp/tf.log terraform plan
```

terraform-plugin's `validate-terraform-apply.sh` hook blocks an apply that does
not name a saved plan file, and `-auto-approve` in every form. A plan file and
`terraform state pull` output hold secrets in plain text: keep both out of git.

## Best Practices

**Module Structure**
```hcl
module "vpc" {
  source = "./modules/vpc" # "version" is valid only with a registry source

  vpc_cidr    = var.vpc_cidr
  environment = var.environment
}

output "vpc_id" {
  value = module.vpc.vpc_id
}
```

**Variable Configuration**
```hcl
variable "environment" {
  description = "Environment name"
  type        = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}
```

**Remote State Backend**
```hcl
terraform {
  backend "s3" {
    bucket       = "my-terraform-state"
    key          = "prod/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true # S3-native locking, Terraform 1.10+
  }
}
```

`dynamodb_table` is deprecated in favour of `use_lockfile`.

**Provider Configuration**
```hcl
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  required_version = ">= 1.10"
}
```

## Key Debugging Techniques

**State Debugging**
```bash
# State inspection
terraform state list
terraform state show aws_instance.web

# Drift: show it, then record it in state without changing infrastructure
terraform plan -refresh-only -out=refresh.tfplan
terraform apply refresh.tfplan

# Adopt an existing resource (its resource block must already exist)
terraform import aws_instance.existing i-1234567890
```

An `import` block (Terraform 1.5+) does the same through a reviewable plan, and
`terraform plan -generate-config-out=generated.tf` writes the missing resource
block. `terraform refresh` is deprecated: it writes state without showing the
changes first.

**Error Resolution**
```bash
# Provider errors
terraform init -upgrade
terraform init -reconfigure

# Recreate one broken resource (replaces the deprecated `terraform taint`)
terraform plan -replace=aws_instance.broken -out=tfplan

# Recover from a partial failure by limiting the plan to one resource
terraform plan -target=aws_instance.web -out=tfplan
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Format directory | `terraform -chdir=path/to/dir fmt` |
| Check format (CI) | `terraform fmt -check -recursive` |
| Validate config | `terraform -chdir=path/to/dir validate` |
| Compact plan | `terraform plan -compact-warnings` |
| JSON plan output | `terraform plan -out=tfplan >/dev/null && terraform show -json tfplan` |
| List resources | `terraform state list` |

## Quick Reference

| Flag | Description |
|------|-------------|
| `-chdir=DIR` | Change to DIR before running command |
| `-recursive` | Process directories recursively |
| `-check` | Check formatting without changes (CI) |
| `-compact-warnings` | Show warnings in compact form |
| `-json` | Output in JSON format |
| `-out=FILE` | Save plan to file |
| `-target=RESOURCE` | Target specific resource |
| `-refresh-only` | Only refresh state, no changes |
| `-replace=RESOURCE` | Destroy and recreate one resource |

For state migration, module design, cloud provider patterns, testing, policy as code and CI/CD pipelines, see [REFERENCE.md](REFERENCE.md).
