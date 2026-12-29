# pollstack-aws

Terraform for the AWS side of pollstack, a five-container voting app (vote, worker, result, Redis, Postgres). It creates a place to store the app's three images (Amazon ECR) and a Kubernetes cluster to run them on (Amazon EKS), plus the network underneath and a keyless way for GitHub Actions to push images.

## What it creates

| Part | Resources |
| --- | --- |
| `bootstrap/` | One S3 bucket for Terraform state: versioned, encrypted, public access blocked, TLS-only, locked with S3 native locking. |
| `infra/modules/network` | A VPC, two public and two private subnets across two availability zones, an internet gateway, one NAT gateway, route tables, and the subnet tags EKS uses to place load balancers. |
| `infra/modules/ecr` | Three repositories (`pollstack/vote`, `pollstack/worker`, `pollstack/result`) with scan on push, immutable tags and a lifecycle rule that keeps the last 10 images. |
| `infra/modules/eks` | An EKS cluster, a managed node group of two `t3.small` instances in the private subnets, the cluster and node IAM roles, and an IAM OIDC provider for IAM roles for service accounts. |
| `infra/modules/github-oidc` | An IAM OIDC provider for GitHub Actions and one role that a single named repository can assume, allowed only to push to the three ECR repositories. |

```mermaid
flowchart TB
    gha([GitHub Actions<br/>app repository]) -->|OIDC token| role[IAM role<br/>ECR push only]
    role -->|docker push| ecr[(ECR<br/>vote / worker / result)]

    subgraph vpc[VPC, two availability zones]
        subgraph public[Public subnets]
            igw[Internet gateway]
            nat[NAT gateway x1]
        end
        subgraph private[Private subnets]
            nodes[Managed node group<br/>2 nodes]
        end
        nodes -->|outbound| nat --> igw
    end

    eks[EKS control plane] --- nodes
    nodes -->|pull images| ecr
    tf([Terraform]) -->|state + lock file| s3[(S3 state bucket)]
```

The Kubernetes manifests for the app are not part of this repository. Redis and Postgres would run as pods; a Postgres volume would also need the EBS CSI driver, which this stack does not install.

## Requirements

- Terraform 1.11 or newer (S3 native locking needs it)
- AWS CLI v2 with credentials that can create the resources above
- `kubectl`, for the kubeconfig step

## Usage

### 1. Bootstrap the state bucket (once)

```bash
cd bootstrap
cp terraform.tfvars.example terraform.tfvars   # set a globally unique bucket name
terraform init
terraform apply
```

This step keeps its own state in a local file, because the bucket cannot hold state before it exists.

### 2. Initialise infra with the remote backend

```bash
cd ../infra
cp backend.hcl.example backend.hcl             # set the bucket name from step 1
cp terraform.tfvars.example terraform.tfvars   # set github_repository to owner/name
terraform init -backend-config=backend.hcl
```

`backend.hcl` and `terraform.tfvars` are ignored by git.

### 3. Plan and apply

```bash
cd ..          # the Makefile is in the repository root
make plan
make apply
```

Creating the cluster and node group is the slow part of an apply.

### 4. Connect kubectl

```bash
aws eks update-kubeconfig \
  --region "$(terraform -chdir=infra output -raw region)" \
  --name "$(terraform -chdir=infra output -raw cluster_name)"
kubectl get nodes
```

The identity that ran `apply` is cluster admin. To give another IAM user or role access, add its ARN to `cluster_admin_principal_arns`.

### 5. Push images from the app repository

Copy `.github/workflows/images.yml.example` into the app repository as `.github/workflows/images.yml`, and set the repository variable `ECR_ROLE_ARN` to the `github_actions_role_arn` output. The repositories use immutable tags, so images are tagged with the commit SHA.

### 6. Destroy

From the repository root. Delete any Kubernetes `Service` of type `LoadBalancer` and any `PersistentVolumeClaim` first. AWS creates load balancers and volumes for them outside Terraform, and they block the VPC from being deleted.

```bash
make destroy
scripts/destroy-check.sh ap-south-1
```

`destroy-check.sh` is read-only. It lists clusters, NAT gateways, instances, Elastic IPs, load balancers, volumes, ECR repositories and EKS log groups that still exist in the region, and exits non-zero if it finds any. ECR repositories that still hold images are not deleted by `destroy`; empty them first.

The state bucket is protected with `prevent_destroy`. Remove it by hand when you no longer need the state.

## Variables

All variables have descriptions and validation in `infra/variables.tf`. Only `github_repository` has no default.

| Variable | Default | Purpose |
| --- | --- | --- |
| `region` | `ap-south-1` | Region for everything |
| `project` / `environment` | `pollstack` / `dev` | Name prefix and tags |
| `vpc_cidr` | `10.20.0.0/16` | VPC range, split into four subnets |
| `availability_zones` | `a` and `b` zones of the region | The two zones used |
| `kubernetes_version` | `1.36` | Control plane and node version |
| `node_instance_types` / `node_count` | `["t3.small"]` / `2` | Node group size |
| `cluster_endpoint_public_access_cidrs` | `["0.0.0.0/0"]` | Who can reach the Kubernetes API endpoint |
| `cluster_admin_principal_arns` | `[]` | Extra cluster admins |
| `github_repository` / `github_branch` | none / `main` | Who may assume the push role |
| `ecr_keep_last_images` | `10` | Images kept per repository |

Outputs: `cluster_name`, `cluster_endpoint`, `ecr_repository_urls`, `github_actions_role_arn`, `eks_oidc_provider_arn`, `region`.

## Pipeline

`.github/workflows/terraform.yml`:

| Trigger | What runs |
| --- | --- |
| Pull request | `terraform fmt -check`, `terraform validate`, TFLint, Checkov. No AWS access. |
| Push to `main` | `terraform plan` against the remote state. |
| Manual `workflow_dispatch` on `main` | `plan`, then `apply`, in a job bound to the `production` environment. Add required reviewers to that environment so the job waits for approval. |

The plan and apply jobs authenticate with GitHub OIDC; there are no access keys in the repository. They read four repository variables: `AWS_REGION`, `TF_ROLE_ARN`, `TF_STATE_BUCKET` and `APP_REPOSITORY`.

The role behind `TF_ROLE_ARN` is not created here. The role this stack does create can only push images, on purpose. A role that can run Terraform needs far wider permissions, so it is left for the account owner to create and scope, trusting the same GitHub OIDC provider. Until it exists, run plan and apply from a workstation.

## Cost

This stack is not free while it is up. The billed parts:

- **EKS control plane**: billed per hour for as long as the cluster exists, whether or not anything runs on it.
- **NAT gateway**: billed per hour plus per GB of traffic through it. Image pulls from the private subnets go through it.
- **Worker nodes**: two EC2 instances billed per hour, plus their EBS root volumes.
- **Public IPv4 address**: the Elastic IP on the NAT gateway.
- **Storage**: ECR images and the state bucket, per GB.

Anything Kubernetes creates on its own, such as a load balancer for a `Service`, is billed too and is not tracked by Terraform. Check current rates on the AWS pricing pages for your region, and destroy the stack when you are done.

## Design decisions

- **One NAT gateway, not one per zone.** Halves the fixed hourly NAT charge; the cost is that a failure of that zone cuts outbound access for both private subnets.
- **Nodes in private subnets.** They have no public addresses; only load balancers and the NAT gateway sit in the public subnets.
- **S3 native locking.** `use_lockfile` removes the need for a DynamoDB lock table.
- **Partial backend configuration.** The bucket name lives in an ignored `backend.hcl`, so no account detail is committed.
- **Resources written directly.** No community modules, so every resource and IAM policy is visible in this repository.
- **Small local modules.** Each has one job and a short interface, and the root module only wires them together.
- **Immutable image tags.** A deployed tag always points at the same image.
- **Lifecycle rule on ECR.** Old images expire, so storage does not grow without limit.
- **Access entries, not the `aws-auth` ConfigMap.** Cluster access is managed through the EKS API and can be expressed in Terraform.
- **GitHub OIDC instead of access keys.** Credentials last for one workflow run, and the trust policy names one repository and one branch.
- **Push role limited to three repositories.** A leaked workflow token cannot touch anything else in the account.
- **Availability zones named explicitly.** The subnet layout cannot shift if the region gains a zone.
- **Default security group emptied.** Nothing can use it by accident.
- **`default_tags` on the provider.** Every resource carries `Project`, `Environment` and `ManagedBy` without repeating them.

### Deliberate trade-offs

These Checkov findings are skipped inline, each with its reason next to the resource. All of them trade a control for lower cost or simpler access in a short-lived lab:

- No customer KMS keys (state bucket, ECR, EKS secrets); AWS-managed encryption is used instead.
- No VPC flow logs and no EKS control plane logs.
- No access logging or cross-region replication on the state bucket.
- The Kubernetes API endpoint is public. It still requires IAM authentication, and `cluster_endpoint_public_access_cidrs` can narrow it to your own address.

For anything beyond a lab, revisit each of these.

## Credit

The lab sequence (state bucket, then ECR, then EKS) follows [AdminTurnedDevOps/DevOps-The-Hard-Way-AWS](https://github.com/AdminTurnedDevOps/DevOps-The-Hard-Way-AWS). All Terraform here is written from scratch for the pollstack app.

## Status

These checks pass locally on the code in this repository:

- `terraform fmt -check -recursive` (Terraform 1.17.3)
- `terraform init -backend=false` and `terraform validate` in `bootstrap/` and `infra/` (AWS provider 6.75.0)
- TFLint 0.66.0 with the bundled Terraform ruleset (`tflint --recursive`)
- Checkov 3.4.20 on the Terraform code and the workflow, with the inline skips listed above
- yamllint on the workflow files
- `bash -n` and ShellCheck on `scripts/destroy-check.sh`

It has not yet been applied to an AWS account. `terraform plan` and `terraform apply` have not been run, the GitHub Actions workflows have not run on GitHub, and `destroy-check.sh` has not been run against live resources.
