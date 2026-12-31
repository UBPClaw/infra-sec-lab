# infra-sec-lab

Production-grade cloud infrastructure security baseline demonstrating **paved-road AWS/EKS hardening**, **policy-as-code guardrails**, **supply-chain-hardened CI/CD gates**, **continuous SOC 2 compliance evidence**, and **bounded agentic PR triage**.

> Architecture decisions, tradeoffs, and STRIDE threat model: [docs/adr-001-design.md](docs/adr-001-design.md)

---

## Architecture Overview

1. **Cloud & Kubernetes Baseline (`infra/`)**
   - **Bootstrap (`infra/bootstrap/`):** KMS-encrypted Terraform remote state (Terraform 1.10+ native S3 lockfile), GitHub Actions OIDC IAM roles (zero static AWS keys), S3 server access logging, and an S3 Object Lock (WORM) compliance evidence bucket.
   - **Private VPC (`infra/modules/vpc-private/`):** Private-only subnets (`map_public_ip_on_launch = false`), locked-down default SG, PrivateLink VPC endpoints (eliminating NAT Gateway spend and arbitrary internet egress), and KMS-encrypted VPC Flow Logs (`ALL`).
   - **Hardened EKS (`infra/modules/eks-hardened/`):** Private-only Kubernetes API (`endpoint_public_access = false`), KMS secrets encryption, all 5 control-plane log types, `API` authentication mode (legacy `aws-auth` disabled), EKS Pod Identity add-on, and IMDSv2 (`hop_limit = 1`) + encrypted gp3 worker nodes.
   - **Workload Identity (`infra/modules/iam-workload-identity/`):** Least-privilege EKS Pod Identity roles constrained by an anti-escalation IAM Permission Boundary.
2. **Hardened CI/CD Security Gates (`.github/workflows/`)**
   - Top-level `permissions: {}`, `persist-credentials: false`, and full 40-char commit SHA pinning across all actions.
   - Offline Terraform invariant tests (`terraform test` with mocked AWS provider), Trivy + Checkov SARIF uploads, Gitleaks secret scanning, and `zizmor` + `actionlint` CI self-auditing.
3. **Policy-as-Code (`policies/`, `k8s/`)** *(Week 2)*
   - OPA/Conftest (Rego) Terraform plan guardrails + Kyverno ClusterPolicies tested against compliant/violating manifest fixtures.
4. **Continuous Compliance (`compliance/`) & Agentic Triage (`tools/sec-triage/`)** *(Weeks 2–3)*
   - SOC 2 TSC (`CC6.1`, `CC6.6`, `CC7.1`, `CC8.1`) evidence collector with GitHub Artifact Attestations.
   - Python (`uv` + Pydantic) CLI that scrubs sensitive values from plans/SARIF before LLM risk triage and posts structured remediation advice to PRs.

---

## Repository Structure

```text
infra-sec-lab/
├── .github/
│   ├── CODEOWNERS
│   ├── dependabot.yml
│   └── workflows/
│       ├── ci-iac-security.yml        # TF fmt/validate/test, Trivy, Checkov (SARIF)
│       ├── ci-repo-hygiene.yml        # Gitleaks, Zizmor, actionlint
│       ├── ci-k8s-policy.yml          # Kyverno policy tests (Week 2)
│       ├── compliance-evidence.yml    # SOC 2 evidence bundle + provenance attestation
│       └── ci-agent-triage.yml        # Redacted plan/SARIF LLM triage (Week 3)
├── infra/
│   ├── bootstrap/                     # Remote state, GitHub OIDC roles, WORM evidence bucket
│   ├── modules/
│   │   ├── vpc-private/
│   │   ├── eks-hardened/
│   │   └── iam-workload-identity/
│   └── envs/dev/                      # Root composition + offline *.tftest.hcl
├── policies/                          # Conftest (Rego) & Kyverno policies (Week 2)
├── k8s/                               # Hardened namespace baselines & test fixtures (Week 2)
├── compliance/                        # SOC 2 control map & collector (Week 2-3)
├── tools/sec-triage/                  # Python agentic security triage CLI (Week 3)
├── docs/adr-001-design.md             # Tradeoffs, STRIDE threat model, dev friction controls
├── .pre-commit-config.yaml
└── Makefile
```

---

## Local Verification (macOS / Linux)

Install local security tooling (macOS Homebrew):

```bash
brew install hashicorp/tap/terraform trivy checkov gitleaks actionlint zizmor pre-commit
pre-commit install
```

Run the local equivalent of CI:

```bash
make help
make check-all
```

---

## Delivery Roadmap

- [x] **Week 1:** Repo hygiene, Terraform bootstrap + hardened AWS/EKS baseline + mocked `tftest`, SHA-pinned GitHub Actions skeleton, `docs/adr-001-design.md`.
- [ ] **Week 2:** OPA/Conftest Terraform plan policies, Kyverno K8s policies + compliant/violating fixtures, SOC 2 evidence collector.
- [ ] **Week 3:** `tools/sec-triage` Python CLI (sanitizer, SARIF/plan analyzer, Pydantic output schema, PR commenter).
- [ ] **Week 4:** End-to-end attack/block verification walkthrough and portfolio polish.
