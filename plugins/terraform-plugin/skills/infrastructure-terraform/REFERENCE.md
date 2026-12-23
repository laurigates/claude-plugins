# Infrastructure Terraform Reference

Comprehensive reference for Terraform state management, module design, cloud provider patterns, Terraform Cloud/Enterprise, and advanced HCL.

## Table of Contents

- [State Management Best Practices](#state-management-best-practices)
- [Module Design Patterns](#module-design-patterns)
- [Cloud Provider Specifics](#cloud-provider-specifics)
- [Terraform Cloud & Enterprise](#terraform-cloud--enterprise)
- [Advanced HCL Patterns](#advanced-hcl-patterns)
- [Testing Strategies](#testing-strategies)
- [Security & Compliance](#security--compliance)
- [CI/CD Integration](#cicd-integration)

---

## State Management Best Practices

### Remote State Configuration

A configuration has one `backend` block. Use the one for your cloud.

```hcl
# backend.tf: AWS S3
terraform {
  backend "s3" {
    bucket       = "my-terraform-state"
    key          = "prod/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
    kms_key_id   = "arn:aws:kms:us-east-1:ACCOUNT:key/KEY-ID"
  }
}
```

```hcl
# backend.tf: Azure Blob Storage
terraform {
  backend "azurerm" {
    resource_group_name  = "terraform-state"
    storage_account_name = "tfstate"
    container_name       = "tfstate"
    key                  = "prod.terraform.tfstate"
  }
}
```

```hcl
# backend.tf: Google Cloud Storage
terraform {
  backend "gcs" {
    bucket = "my-terraform-state"
    prefix = "terraform/state"
  }
}
```

### State Locking

The `azurerm` and `gcs` backends lock without configuration. The `s3` backend
locks only when told to: `use_lockfile = true` (Terraform 1.10+) writes a
`<key>.tflock` object beside the state, so the role needs `s3:GetObject`,
`s3:PutObject` and `s3:DeleteObject` on that object. The older
`dynamodb_table` argument is deprecated. To move off it, set both arguments, let
every user and pipeline run once with the new configuration, then remove
`dynamodb_table` and the table.

### Workspaces

```bash
# List workspaces
terraform workspace list

# Create workspace
terraform workspace new staging

# Select workspace
terraform workspace select prod

# Show current workspace
terraform workspace show
```

`terraform.workspace` holds the current name inside the configuration:

```hcl
resource "aws_s3_bucket" "logs" {
  tags = {
    Environment = terraform.workspace
  }
}
```

### State Migration

```bash
# Pull current state
terraform state pull > terraform.tfstate.backup

# Change backend configuration
# Edit backend.tf

# Reinitialize with new backend
terraform init -migrate-state

# Verify state
terraform state list
```

### Import Existing Resources

```bash
# Import resource
terraform import aws_instance.example i-1234567890abcdef0

# Import with a variable file
terraform import -var-file=prod.tfvars aws_instance.example i-123456

# Import into a module
terraform import module.vpc.aws_vpc.main vpc-123456
```

An `import` block (Terraform 1.5+) goes through plan and review like any other
change. Remove it once applied:

```hcl
import {
  to = aws_instance.example
  id = "i-1234567890abcdef0"
}
```

```bash
# Write the missing resource blocks for the import blocks
terraform plan -generate-config-out=generated.tf
```

### State Operations

```bash
# List resources
terraform state list

# Show resource
terraform state show aws_instance.example

# Move resource
terraform state mv aws_instance.old aws_instance.new

# Remove resource from state
terraform state rm aws_instance.example

# Replace provider
terraform state replace-provider registry.terraform.io/hashicorp/aws \
  registry.terraform.io/custom/aws
```

`moved` (1.1+) and `removed` (1.7+) blocks do the work of `state mv` and
`state rm` in reviewed configuration, for every workspace that uses it.

---

## Module Design Patterns

### Module Structure

```
terraform-aws-vpc/
├── README.md
├── main.tf
├── variables.tf
├── outputs.tf
├── versions.tf
├── examples/
│   ├── complete/
│   │   ├── main.tf
│   │   └── variables.tf
│   └── simple/
│       └── main.tf
└── modules/
    ├── subnets/
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    └── nat-gateway/
        ├── main.tf
        ├── variables.tf
        └── outputs.tf
```

### Input Variables

```hcl
# variables.tf
variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "Must be a valid IPv4 CIDR block."
  }
}

variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) >= 2
    error_message = "At least 2 availability zones required."
  }
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}

variable "enable_nat_gateway" {
  description = "Enable NAT Gateway"
  type        = bool
  default     = true
}

variable "subnet_configuration" {
  description = "Subnet configuration"
  type = object({
    public_subnets   = list(string)
    private_subnets  = list(string)
    database_subnets = list(string)
  })
}
```

### Outputs

```hcl
# outputs.tf
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of public subnets"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of private subnets"
  value       = aws_subnet.private[*].id
}

output "nat_gateway_ips" {
  description = "Elastic IPs of NAT Gateways"
  value       = aws_eip.nat[*].public_ip
  sensitive   = false
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}
```

### Locals

```hcl
# locals.tf
locals {
  # Common tags
  common_tags = merge(
    var.tags,
    {
      Terraform   = "true"
      Environment = var.environment
      Module      = "vpc"
    }
  )

  # Computed values
  availability_zone_count = length(var.availability_zones)

  # Subnet calculations
  public_subnet_cidrs = [
    for i in range(local.availability_zone_count) :
    cidrsubnet(var.vpc_cidr, 8, i)
  ]

  private_subnet_cidrs = [
    for i in range(local.availability_zone_count) :
    cidrsubnet(var.vpc_cidr, 8, i + local.availability_zone_count)
  ]

  # Name prefix
  name_prefix = "${var.project}-${var.environment}"
}
```

### Versioning

```hcl
# versions.tf
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}
```

### Module Composition

```hcl
# main.tf
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "my-vpc"
  cidr = "10.0.0.0/16"

  azs             = ["us-east-1a", "us-east-1b", "us-east-1c"]
  private_subnets = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  public_subnets  = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]

  enable_nat_gateway = true
  single_nat_gateway = false

  tags = local.common_tags
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = "my-cluster"
  kubernetes_version = "1.35"

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets
}
```

---

## Cloud Provider Specifics

### AWS Patterns

```hcl
# VPC with Subnets
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    local.common_tags,
    {
      Name = "${local.name_prefix}-vpc"
    }
  )
}

# EC2 Instance with User Data
resource "aws_instance" "web" {
  count = 2

  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"
  subnet_id     = aws_subnet.public[0].id

  vpc_security_group_ids = [aws_security_group.web.id]

  user_data = templatefile("${path.module}/user-data.sh", {
    hostname = "web-${count.index}"
  })

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = "${local.name_prefix}-web-${count.index}"
  }
}

# S3 Bucket with Encryption
resource "aws_s3_bucket" "data" {
  bucket = "${local.name_prefix}-data"

  tags = local.common_tags
}

resource "aws_s3_bucket_versioning" "data" {
  bucket = aws_s3_bucket.data.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data" {
  bucket = aws_s3_bucket.data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3.id
    }
  }
}
```

### GCP Patterns

```hcl
# GCP VPC Network
resource "google_compute_network" "main" {
  name                    = "${var.project}-vpc"
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"
}

# GCP Subnet
resource "google_compute_subnetwork" "subnet" {
  count = length(var.regions)

  name          = "${var.project}-subnet-${var.regions[count.index]}"
  ip_cidr_range = cidrsubnet(var.vpc_cidr, 8, count.index)
  region        = var.regions[count.index]
  network       = google_compute_network.main.id

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = cidrsubnet(var.vpc_cidr, 4, count.index + 1)
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = cidrsubnet(var.vpc_cidr, 8, count.index + 128)
  }
}

# GKE Cluster
resource "google_container_cluster" "primary" {
  name     = "${var.project}-gke"
  location = var.region

  remove_default_node_pool = true
  initial_node_count       = 1

  network    = google_compute_network.main.name
  subnetwork = google_compute_subnetwork.subnet[0].name

  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }
}
```

### Azure Patterns

```hcl
# Azure Resource Group
resource "azurerm_resource_group" "main" {
  name     = "${var.project}-rg"
  location = var.location

  tags = local.common_tags
}

# Azure VNet
resource "azurerm_virtual_network" "main" {
  name                = "${var.project}-vnet"
  address_space       = [var.vnet_cidr]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  tags = local.common_tags
}

# Azure Subnet
resource "azurerm_subnet" "internal" {
  name                 = "internal"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [cidrsubnet(var.vnet_cidr, 8, 0)]
}

# AKS Cluster
resource "azurerm_kubernetes_cluster" "main" {
  name                = "${var.project}-aks"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  dns_prefix          = var.project

  default_node_pool {
    name           = "default"
    node_count     = var.node_count
    vm_size        = "Standard_D2s_v5"
    vnet_subnet_id = azurerm_subnet.internal.id
  }

  # Required from azurerm 5.0; "Auto" turns on node autoprovisioning
  node_provisioning_profile {
    mode = "Manual"
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin = "azure"
    network_policy = "calico"
  }
}
```

---

## Terraform Cloud & Enterprise

### Workspace Configuration

```hcl
# One workspace
terraform {
  cloud {
    organization = "my-org"

    workspaces {
      name = "my-app-prod"
    }
  }
}
```

```hcl
# Several workspaces, selected with `terraform workspace select`
terraform {
  cloud {
    organization = "my-org"

    workspaces {
      tags = ["app:myapp", "env:prod"]
    }
  }
}
```

### VCS Integration

```hcl
# Workspace with VCS
resource "tfe_workspace" "app" {
  name         = "my-app-prod"
  organization = var.tfe_organization

  vcs_repo {
    identifier     = "my-org/my-app-infra"
    oauth_token_id = var.tfe_oauth_token_id
    branch         = "main"
  }

  working_directory = "terraform/prod"
  terraform_version = "1.17.3"

  trigger_prefixes = [
    "terraform/prod"
  ]

  auto_apply = false
}
```

### Sentinel Policies

```sentinel
# policy.sentinel
import "tfplan/v2" as tfplan

managed = filter tfplan.resource_changes as _, rc {
  rc.mode is "managed" and
  (rc.change.actions contains "create" or rc.change.actions contains "update")
}

required_tags = ["Environment", "Owner"]

# Resources whose type has no "tags" attribute are skipped
taggable = filter managed as _, rc {
  keys(rc.change.after) contains "tags"
}

has_tags = rule {
  all taggable as _, rc {
    all required_tags as t {
      (rc.change.after.tags else {}) is not null and
      keys(rc.change.after.tags) contains t
    }
  }
}

volumes = filter managed as _, rc {
  rc.type is "aws_ebs_volume"
}

encrypted = rule {
  all volumes as _, rc {
    (rc.change.after.encrypted else false) is true
  }
}

# Only "main" decides the result: a rule it does not name is never enforced
main = rule {
  has_tags and encrypted
}
```

### Cost Estimation and Health Assessments

Cost estimation is an organization setting. Health assessments (scheduled drift
detection) are set per workspace.

```hcl
resource "tfe_organization" "main" {
  name                    = var.tfe_organization
  email                   = var.tfe_admin_email
  cost_estimation_enabled = true
}

resource "tfe_workspace" "network" {
  name                = "network-prod"
  organization        = tfe_organization.main.name
  assessments_enabled = true
}
```

---

## Advanced HCL Patterns

### Dynamic Blocks

```hcl
# Dynamic ingress rules
resource "aws_security_group" "web" {
  name   = "${local.name_prefix}-web-sg"
  vpc_id = aws_vpc.main.id

  dynamic "ingress" {
    for_each = var.ingress_rules
    content {
      from_port   = ingress.value.from_port
      to_port     = ingress.value.to_port
      protocol    = ingress.value.protocol
      cidr_blocks = ingress.value.cidr_blocks
      description = lookup(ingress.value, "description", "")
    }
  }

  # Multiple dynamic blocks
  dynamic "egress" {
    for_each = var.egress_rules
    content {
      from_port   = egress.value.from_port
      to_port     = egress.value.to_port
      protocol    = egress.value.protocol
      cidr_blocks = egress.value.cidr_blocks
    }
  }
}

```

```hcl
# terraform.tfvars
ingress_rules = [
  {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP"
  },
  {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS"
  }
]
```

### For Each

```hcl
# Create multiple subnets
resource "aws_subnet" "private" {
  for_each = {
    for idx, az in var.availability_zones :
    az => {
      cidr_block = cidrsubnet(var.vpc_cidr, 8, idx)
      az         = az
    }
  }

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr_block
  availability_zone = each.value.az

  tags = {
    Name = "${local.name_prefix}-private-${each.key}"
    Type = "private"
  }
}

# Reference outputs
output "private_subnet_ids" {
  value = { for k, v in aws_subnet.private : k => v.id }
}
```

### Count vs For Each

```hcl
# Using count (index-based)
resource "aws_instance" "web" {
  count = 3

  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"
  subnet_id     = aws_subnet.public[count.index].id

  tags = {
    Name = "${local.name_prefix}-web-${count.index}"
  }
}

```

```hcl
# Using for_each: removing one name leaves the other instances alone, where
# count would renumber and recreate every instance after it
resource "aws_instance" "web" {
  for_each = toset(var.instance_names)

  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"
  subnet_id     = aws_subnet.public[index(var.instance_names, each.key)].id

  tags = {
    Name = "${local.name_prefix}-${each.key}"
  }
}
```

### Conditional Resources

```hcl
# Create resource only if condition is met
resource "aws_nat_gateway" "main" {
  count = var.enable_nat_gateway ? length(var.availability_zones) : 0

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = {
    Name = "${local.name_prefix}-nat-${count.index}"
  }
}

# Conditional values
resource "aws_instance" "web" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.environment == "prod" ? "t3.large" : "t3.micro"
  monitoring    = var.environment == "prod"
}
```

### Complex Expressions

```hcl
# Flatten nested structures
locals {
  # Input: list of objects with nested lists
  security_group_rules = flatten([
    for sg in var.security_groups : [
      for rule in sg.rules : {
        sg_name     = sg.name
        rule_type   = rule.type
        from_port   = rule.from_port
        to_port     = rule.to_port
        protocol    = rule.protocol
        cidr_blocks = rule.cidr_blocks
      }
    ]
  ])

  # Merge maps with priority
  merged_tags = merge(
    var.default_tags,
    var.environment_tags,
    var.custom_tags,
    {
      Managed_by = "Terraform"
    }
  )

  # Conditional map merge
  all_tags = merge(
    local.common_tags,
    var.enable_monitoring ? { Monitoring = "enabled" } : {}
  )
}
```

---

## Testing Strategies

### Terratest (Go)

```go
// test/terraform_test.go
package test

import (
    "testing"
    "github.com/gruntwork-io/terratest/modules/terraform"
    "github.com/stretchr/testify/assert"
)

func TestVPCCreation(t *testing.T) {
    t.Parallel()

    terraformOptions := terraform.WithDefaultRetryableErrors(t, &terraform.Options{
        TerraformDir: "../examples/complete",
        Vars: map[string]interface{}{
            "vpc_cidr": "10.0.0.0/16",
            "availability_zones": []string{"us-east-1a", "us-east-1b"},
        },
    })

    defer terraform.Destroy(t, terraformOptions)

    terraform.InitAndApply(t, terraformOptions)

    vpcID := terraform.Output(t, terraformOptions, "vpc_id")
    assert.NotEmpty(t, vpcID)

    publicSubnets := terraform.OutputList(t, terraformOptions, "public_subnet_ids")
    assert.Equal(t, 2, len(publicSubnets))
}
```

### Validation Rules

```hcl
variable "vpc_cidr" {
  type = string

  validation {
    condition     = can(regex("^([0-9]{1,3}\\.){3}[0-9]{1,3}/[0-9]{1,2}$", var.vpc_cidr))
    error_message = "VPC CIDR must be a valid IPv4 CIDR block."
  }

  validation {
    condition     = tonumber(split("/", var.vpc_cidr)[1]) <= 28
    error_message = "VPC CIDR block must be /28 or larger."
  }
}

variable "instance_type" {
  type = string

  validation {
    condition     = contains(["t3.micro", "t3.small", "t3.medium"], var.instance_type)
    error_message = "Instance type must be t3.micro, t3.small, or t3.medium."
  }
}
```

### Native Tests

`terraform test` (1.6+) runs `*.tftest.hcl` files from the root directory and
`tests/`. A run whose command is `plan` creates nothing, and a mocked provider (1.7+) needs
no credentials:

```hcl
# tests/vpc.tftest.hcl
mock_provider "aws" {}

run "rejects_a_bad_cidr" {
  command = plan

  variables {
    vpc_cidr = "not-a-cidr"
  }

  expect_failures = [var.vpc_cidr]
}

run "uses_the_given_cidr" {
  command = plan

  variables {
    vpc_cidr = "10.0.0.0/16"
  }

  assert {
    condition     = aws_vpc.main.cidr_block == "10.0.0.0/16"
    error_message = "The VPC does not use vpc_cidr."
  }
}
```

### Static Analysis

```hcl
# .tflint.hcl
plugin "aws" {
  enabled = true
  version = "0.50.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

rule "aws_instance_invalid_type" {
  enabled = true
}
```

```bash
terraform fmt -check -recursive
terraform validate            # needs a prior `terraform init` (-backend=false is enough)
tflint --init && tflint       # --init installs the plugins from .tflint.hcl
trivy config --exit-code 1 .  # misconfiguration scan, the successor of tfsec
checkov -d . --quiet --compact
```

Without `--exit-code 1`, `trivy config` exits 0 whatever it finds.

---

## Security & Compliance

### Secrets Management

A secret passed to an ordinary argument is stored in the state in plain text,
wherever it came from: a variable, a data source or a `random_password`.
`sensitive = true` hides a value from CLI output only.

```hcl
# Best: RDS generates the password and keeps it in Secrets Manager
resource "aws_db_instance" "managed" {
  identifier                  = "app"
  engine                      = "postgres"
  instance_class              = "db.t4g.micro"
  allocated_storage           = 20
  username                    = "app"
  manage_master_user_password = true
  skip_final_snapshot         = true
}

# Existing secret: an ephemeral value into a write-only argument (Terraform
# 1.11+). Neither reaches the plan or the state.
ephemeral "aws_secretsmanager_secret_version" "db" {
  secret_id = "prod/db/password"
}

resource "aws_db_instance" "main" {
  identifier          = "reports"
  engine              = "postgres"
  instance_class      = "db.t4g.micro"
  allocated_storage   = 20
  username            = "app"
  password_wo         = ephemeral.aws_secretsmanager_secret_version.db.secret_string
  password_wo_version = 1 # raise it to send a changed password
  skip_final_snapshot = true
}

# Hide a value from plan and output text
variable "api_key" {
  type      = string
  sensitive = true
}
```

### Policy as Code

```rego
# policy.rego (OPA 1.0+ syntax)
package terraform.analysis

changed contains rc if {
	some rc in input.resource_changes
	some action in rc.change.actions
	action in {"create", "update"}
}

deny contains msg if {
	some rc in changed
	rc.type == "aws_ebs_volume"
	object.get(rc.change.after, "encrypted", null) != true
	msg := sprintf("EBS volume '%s' must be encrypted", [rc.address])
}

deny contains msg if {
	some rc in changed
	rc.type == "aws_instance"
	object.get(rc.change.after, "monitoring", null) != true
	msg := sprintf("EC2 instance '%s' must have detailed monitoring enabled", [rc.address])
}
```

```bash
terraform plan -out=tfplan && terraform show -json tfplan > tfplan.json

# Print the violations
opa eval --data policy.rego --input tfplan.json --format pretty 'data.terraform.analysis.deny'

# In CI: exit 1 when there is any violation
opa eval --data policy.rego --input tfplan.json --fail-defined 'data.terraform.analysis.deny[_]'
```

`!= true` matters: an unset attribute is `null` or missing in the plan, and
Rego treats `null` as true, so `not …encrypted` would let it pass.

An attribute that AWS provider 4+ moved into its own resource, such as
`server_side_encryption_configuration` on `aws_s3_bucket`, is never set in the
bucket's own planned values. A policy that tests it there denies every bucket.

### Drift Detection

```bash
# Manual drift detection
terraform plan -detailed-exitcode

# Exit codes:
# 0 = No changes
# 1 = Error
# 2 = Successful plan with changes (drift detected)

# Show changes made outside Terraform only, without the configuration's own changes
terraform plan -refresh-only
```

Exit code 2 also covers configuration that is not applied yet, so run the check
on the commit that was last applied. In Terraform Cloud, `assessments_enabled`
on the workspace schedules the same check.

---

## CI/CD Integration

### GitLab CI

```yaml
# .gitlab-ci.yml
stages:
  - validate
  - plan
  - apply

variables:
  TF_ROOT: ${CI_PROJECT_DIR}/terraform
  TF_VERSION: 1.17.3

.terraform:
  image:
    name: hashicorp/terraform:$TF_VERSION
    entrypoint: [""]
  before_script:
    - cd ${TF_ROOT}
    - terraform init -input=false

validate:
  extends: .terraform
  stage: validate
  script:
    - terraform fmt -check -recursive
    - terraform validate

tflint:
  stage: validate
  image:
    name: ghcr.io/terraform-linters/tflint:latest
    entrypoint: [""]
  script:
    - cd ${TF_ROOT}
    - tflint --init
    - tflint

plan:
  extends: .terraform
  stage: plan
  script:
    - terraform plan -input=false -out=tfplan
  artifacts:
    paths:
      - terraform/tfplan # relative to the project directory
    access: developer # a plan file can hold secrets
    expire_in: 1 day

apply:
  extends: .terraform
  stage: apply
  script:
    - terraform apply -input=false tfplan
  rules:
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
      when: manual
  dependencies:
    - plan
```

### GitHub Actions

```yaml
# .github/workflows/terraform.yml
name: Terraform

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

permissions:
  contents: read
  id-token: write # OIDC login to AWS, no stored keys

concurrency:
  group: terraform-${{ github.ref }}

jobs:
  terraform:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v4.4.0

      - name: Setup Terraform
        uses: hashicorp/setup-terraform@v2.0.3
        with:
          terraform_version: 1.17.3

      # Later steps read the credentials this step exports
      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ vars.AWS_ROLE_ARN }}
          aws-region: us-east-1

      - name: Terraform Format
        run: terraform fmt -check -recursive

      - name: Terraform Init
        run: terraform init -input=false

      - name: Terraform Validate
        run: terraform validate

      - name: Terraform Plan
        run: terraform plan -input=false -no-color -out=tfplan

      - name: Terraform Apply
        run: terraform apply -input=false tfplan
        if: github.ref == 'refs/heads/main' && github.event_name == 'push'
```

A pull request from a fork gets no OIDC token, so its plan step fails. To put an
approval between plan and apply, move the apply into its own job with a
protected `environment:` and pass `tfplan` as an artifact.

### Environment Promotion

```
terraform/
├── environments/
│   ├── dev/
│   │   ├── main.tf
│   │   ├── backend.tf
│   │   └── terraform.tfvars
│   ├── staging/
│   │   ├── main.tf
│   │   ├── backend.tf
│   │   └── terraform.tfvars
│   └── prod/
│       ├── main.tf
│       ├── backend.tf
│       └── terraform.tfvars
└── modules/
    └── app/
        ├── main.tf
        ├── variables.tf
        └── outputs.tf

```

Promote the same change one environment at a time, and test each before the next:

```bash
# Repeat with staging, then prod
terraform -chdir=terraform/environments/dev plan -out=tfplan
terraform -chdir=terraform/environments/dev show tfplan
terraform -chdir=terraform/environments/dev apply tfplan
```

---

## Additional Resources

- **Terraform Documentation**: https://developer.hashicorp.com/terraform/docs
- **Terraform Registry**: https://registry.terraform.io/
- **Terraform Best Practices**: https://www.terraform-best-practices.com/
- **Terratest Documentation**: https://terratest.gruntwork.io/
- **Terraform Cloud**: https://developer.hashicorp.com/terraform/cloud-docs
- **HCL Language Reference**: https://developer.hashicorp.com/terraform/language
