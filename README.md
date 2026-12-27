# NextGen-Terraform

Infrastructure as code for the NextGen (tetsh) platform on AWS: two nonprod Amazon EKS
clusters that host the **Dev, QA and UAT** environments (phase 1), plus the network,
container registry, databases, shared storage and platform add-ons they need.

| Cluster | Region | Namespaces |
| --- | --- | --- |
| `nextgen-nonprod-mec1-eks` | me-central-1 (UAE) | `dev`, `qa-uae`, `qa-ksa`, `qa-leb`, `qa-egy`, `uat-uae`, `uat-ksa`, `uat-leb`, `uat-egy` |
| `nextgen-nonprod-eus1-eks` | eu-south-1 (Milan) | `qa-eu`, `uat-eu`, `uat-italy` |

The EU BUs test in Milan so that European test data stays in the EU, and so testers in
Europe reach a nearby cluster. Both clusters are built from the same modules.

Pre-prod and prod (Italy and UAE) are phase 2. They will reuse the same modules from
new folders under `live/preprod/` and `live/prod/`.

## What gets built

| Stack | Creates |
| --- | --- |
| `bootstrap` | S3 bucket for Terraform state (versioned, encrypted, TLS-only, S3-native locking), once per Region; the `nextgen-terraform` IAM role, once per account |
| `live/global/me-central-1/ecr` | 25 ECR repositories, one per application module, shared by all environments, replicated to eu-south-1 |
| `live/nonprod/me-central-1/01-network` | VPC, 3 public / 3 private / 3 database subnets, NAT gateway, flow logs, VPC endpoints |
| `live/nonprod/me-central-1/02-eks` | EKS cluster (private API, KMS-encrypted secrets), Linux managed node group (8 to 18 x m6i.2xlarge), core add-ons, access entries, Jenkins deployer role |
| `live/nonprod/me-central-1/03-platform` | AWS Load Balancer Controller, Cluster Autoscaler, External Secrets Operator, metrics-server, ACM certificate |
| `live/nonprod/me-central-1/04-data` | RDS per environment (dev, qa, uat), EFS with one access point per namespace for fileservice |
| `live/nonprod/<region>/05-observability` | Prometheus, Alertmanager and Grafana (kube-prometheus-stack, gp3 volumes, internal ALB for Grafana); the EKS incident assistant: SNS topic, Lambda in the VPC, read-only EKS access, Bedrock and SES email |
| `live/nonprod/eu-south-1/01-network` … `04-data` | The same four stacks in Milan: VPC `10.21.0.0/16`, node group 3 to 8 x m6i.2xlarge, RDS qa and uat (no dev) |

The 12 application namespaces are created by the Helm step that comes next, not by Terraform.

## Naming convention

Every resource is named `<company>-<environment>-<region_code>-<component>[-<qualifier>]`.

| Part | Values |
| --- | --- |
| company | `nextgen` |
| environment | `nonprod`, `preprod`, `prod`, `global` |
| region_code | `mec1` = me-central-1 (UAE), `eus1` = eu-south-1 (Milan), `euc1` = eu-central-1 |
| component | `vpc`, `snet-private-1a`, `nat-1`, `eks`, `ng-general`, `rds-qa`, `efs`, `role-...`, `irsa-...`, `kms-...` |

Examples:

| Resource | Name |
| --- | --- |
| VPC | `nextgen-nonprod-mec1-vpc` |
| Private subnet in AZ a | `nextgen-nonprod-mec1-snet-private-1a` |
| EKS cluster | `nextgen-nonprod-mec1-eks` |
| Node group | `nextgen-nonprod-mec1-ng-general` |
| Node IAM role | `nextgen-nonprod-mec1-role-eks-node` |
| IRSA role for External Secrets | `nextgen-nonprod-mec1-irsa-external-secrets` |
| QA database | `nextgen-nonprod-mec1-rds-qa` |
| Jenkins deploy role | `nextgen-nonprod-mec1-role-jenkins-deployer` |
| ECR repository | `nextgen/com.tetsh.payer` |
| State bucket | `nextgen-tfstate-<account-id>-mec1` |
| Secrets Manager path | `nextgen/nonprod/<bu-namespace>/<module>` |

Every resource also carries these tags: `Company=NextGen`, `Environment`, `Project=tetsh-platform`,
`Owner`, `ManagedBy=terraform`, `Repository=NextGen-Terraform`.

## Layout

```
bootstrap/                      state bucket (local state, run once)
modules/                        reusable building blocks, no provider config
  vpc/  eks/  irsa-role/  ecr/  rds/  efs/  acm/  platform-addons/
  monitoring/  incident-assistant/ (incl. lambda/ code and build.sh)
live/
  global/me-central-1/ecr/      shared ECR
  nonprod/me-central-1/          UAE nonprod cluster
    backend.hcl                 state bucket settings for this env and Region
    01-network/  02-eks/  03-platform/  04-data/  05-observability/
  nonprod/eu-south-1/           EU nonprod cluster (same stacks, own state bucket)
    backend.hcl
    01-network/  02-eks/  03-platform/  04-data/  05-observability/
Jenkinsfile                     fmt, validate, tflint, plan, approval, apply
Makefile                        same steps for a laptop
```

Inside every stack and module folder, each kind of block has its own file:

| File | Holds |
| --- | --- |
| `main.tf` (plus `nodes.tf`, `addons.tf`, `iam.tf` where a folder is large) | resources and module calls |
| `data.tf` | every `data` block: lookups, IAM policy documents, other stacks' state |
| `locals.tf` | every `locals` block: names, tags, computed values |
| `variables.tf`, `variables-common.tf` | inputs |
| `outputs.tf` | outputs |
| `providers.tf`, `versions.tf` | provider settings, versions, state backend (stacks only) |

Each stack has its own state file, so a mistake in one stack cannot damage another.
Later stacks read earlier ones through `terraform_remote_state`.

## Before the first apply

Fill in these values. Every one is marked in the `terraform.tfvars` files.

1. **AWS account ID** in `live/*/me-central-1/backend.hcl` and in `state_bucket` in each tfvars (placeholder `123456789012`).
   The same account ID is in the `nextgen-terraform` role ARN: `assume_role` in `backend.hcl` and `terraform_role_arn` in each tfvars.
   In `bootstrap/terraform.tfvars`, set `terraform_runner_arns` to the Jenkins agent role and the DevOps SSO role.
2. **VPC CIDR** `10.20.0.0/16` in `01-network`: confirm it does not overlap other VPCs, the VPN or on-premises ranges.
3. **Access** in `02-eks`:
   - `platform_admin_role_arns`: at least one role. Terraform refuses to plan without it, because the cluster creator gets no automatic admin.
   - `jenkins_agent_role_arns`: the IAM role of the Jenkins agents.
   - `api_allowed_cidrs`: the VPN and Jenkins CIDRs that reach the private API endpoint.
4. **EKS version** `1.35`: confirm with `aws eks describe-cluster-versions --region me-central-1`, and keep `cluster_autoscaler_image_tag` in `03-platform` on the same minor version.
5. **Database engine** in `04-data`: PostgreSQL 17 is an assumption. Set the engine the application uses today.
6. **Certificate** in `03-platform`: `*.tt.cloud`. Set `route53_zone_id` if the zone is in Route 53. If it isn't, add the validation records from the `certificate_validation_records` output to DNS.
7. **Instance types**: m6i.2xlarge nodes and db.t4g / db.m7g databases. Confirm they are offered in me-central-1 for your account.

## Who Terraform runs as

No access keys are stored anywhere. Terraform always runs as one IAM role per account,
`nextgen-terraform`, created by `bootstrap/iam.tf`:

| Identity | Where it comes from | What it does |
|---|---|---|
| Jenkins agent role | the agent's EC2 instance profile (or pod role) | only assumes `nextgen-terraform` |
| DevOps SSO role | `aws sso login` on a laptop | runs `bootstrap`, and may assume `nextgen-terraform` |
| `nextgen-terraform` | `bootstrap/iam.tf` | creates everything under `live/`: PowerUserAccess plus IAM limited to `nextgen-*` roles and policies and the EKS OIDC provider; cluster admin in EKS |

Every stack assumes it in three places: `providers.tf` (the AWS provider, and the Helm
provider's token in 03-platform), `backend.hcl` (state) and `data.tf` (other stacks' state).
Its ARN goes in `terraform_role_arn` in each stack's `terraform.tfvars`.

`bootstrap` itself runs with the admin's own SSO credentials, because it creates the role.

## Apply order

Requirements: Terraform >= 1.10, AWS CLI v2, SSO credentials for the nonprod account (bootstrap), then the `nextgen-terraform` role for every stack.

```bash
cd bootstrap
terraform init
terraform apply
```

```bash
make plan  STACK=live/global/me-central-1/ecr
make apply STACK=live/global/me-central-1/ecr
```

Then run the same `make plan` / `make apply` for each stack in order:

1. `live/nonprod/me-central-1/01-network`
2. `live/nonprod/me-central-1/02-eks`
3. `live/nonprod/me-central-1/03-platform` (run from a machine that can reach the private API endpoint, for example the VPN or Jenkins)
4. `live/nonprod/me-central-1/04-data`
5. `live/nonprod/me-central-1/05-observability` (build the Lambda first: see [Monitoring and the incident assistant](#monitoring-and-the-incident-assistant-05-observability))

After `02-eks`, connect kubectl with:

```bash
aws eks update-kubeconfig --name nextgen-nonprod-mec1-eks --region me-central-1
```

### The EU nonprod cluster (eu-south-1)

eu-south-1 (Milan) is an opt-in Region: enable it for the account first (AWS console,
Account, AWS Regions). Then create its state bucket with a second bootstrap workspace,
so the UAE bootstrap state is kept:

```bash
cd bootstrap
terraform workspace new eus1
terraform apply -var-file=eus1.tfvars
```

Then apply `live/nonprod/eu-south-1/01-network` to `05-observability` in the same order as above.
Confirm that m6i.2xlarge, db.t4g.large and db.m7g.large are offered in eu-south-1.
In this cluster's Helm values, images come from the replica registry:
`<account>.dkr.ecr.eu-south-1.amazonaws.com/nextgen/<module>`.

Commit the `.terraform.lock.hcl` file that `terraform init` creates in each stack, after
adding hashes for every platform your team uses:

```bash
terraform providers lock -platform=linux_amd64 -platform=darwin_arm64 -platform=windows_amd64
```

## Monitoring and the incident assistant (05-observability)

```
Prometheus rule fires (KubePodCrashLooping, KubePodNotReady, KubeContainerWaiting,
KubeDeploymentReplicasMismatch, KubeJobFailed) in an app namespace
  -> Alertmanager: groups by pod, at most one message per pod every 4 hours
  -> SNS topic <name>-pod-alerts (Alertmanager signs with its IRSA role, no keys)
  -> Lambda <name>-incident-assistant, in the private subnets
       reads pod status, events, last 80 log lines (and the logs before the last
       restart) through a read-only EKS access entry (no Secrets)
       redacts passwords, tokens, keys and email addresses
       asks Claude on Amazon Bedrock for likely causes and fixes
  -> SES email to the team: the analysis, then the raw facts it was based on
```

If Bedrock fails or declines, the email still goes out with the raw facts.
Lambda concurrency is capped at 5 so an alert storm can't run up the Bedrock bill.

Before the first apply of this stack:

1. Build the Lambda package: `modules/incident-assistant/lambda/build.sh` (Jenkins does this in the "Build Lambda" stage).
2. In the Bedrock console, enable access to the models in `terraform.tfvars` and confirm they can be called from `bedrock_region`. Claude Opus 5.6 needs the account's data retention set to 30 days.
3. For the EU cluster, use an EU-only inference profile if one is offered, so EU logs stay in the EU.
4. Set `alert_sender_email` and `alert_recipient_emails`. SES emails the sender a verification link on the first apply; while SES is in sandbox mode, verify each recipient too.

Grafana admin password: `terraform output -raw grafana_admin_password_command` prints the command that reads it.

## Design decisions

- **Linux nodes only.** All 25 modules are .NET 8, Java, Python or a front end, and all run in Linux containers.
- **Private API endpoint.** The Kubernetes API is reachable only from inside the VPC and the CIDRs in `api_allowed_cidrs`.
- **No static AWS keys.** Terraform runs as the `nextgen-terraform` role, assumed by the Jenkins agent role. Pods use IRSA roles. The application pipeline assumes a separate deployer role that can push to `nextgen/*` repositories and deploy only into each cluster's application namespaces.
- **Prefix delegation.** The VPC CNI hands out IP prefixes, so 110 pods fit per node; private subnets are /19 to leave room.
- **Cluster Autoscaler owns node count.** Terraform ignores `desired_size` after the first apply.
- **Single NAT gateway** in nonprod to save cost; set `single_nat_gateway = false` for pre-prod and prod.
- **Databases outside the cluster.** RDS generates the master password and keeps it in Secrets Manager; nothing secret is in this repository.
- **Immutable image tags.** A release tag such as `1370.1` can never be overwritten, so the same image moves from dev to QA to UAT.
