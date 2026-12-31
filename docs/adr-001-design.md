# ADR-001: Cloud Infrastructure Security Baseline, Policy Guardrails & Agentic Triage Architecture

- **Status:** Accepted (Week 1 Baseline)
- **Date:** 2026-12-30
- **Owner:** Infrastructure Security (`@UBPClaw`)
- **Scope:** AWS/EKS hardened infrastructure, shift-left + admission policy-as-code, CI/CD security gates, continuous SOC 2 evidence collection, and LLM-assisted PR triage.

---

## 1. Context & Design Objectives

Modern cloud-native engineering teams ship infrastructure and Kubernetes changes daily. Traditional ticket-gated security reviews fail at scale and push engineers toward shadow workarounds. This architecture establishes **paved-road defaults with automated enforcement** across four layers:

1. **Private-by-default AWS/EKS infrastructure** with zero static long-lived credentials.
2. **Defense-in-depth policy guardrails** enforced pre-merge (CI) and at admission time (in-cluster).
3. **Hardened CI/CD supply chain** that audits both application/IaC changes and its own workflow definitions, emitting tamper-evident SOC 2 evidence.
4. **Bounded agentic security triage** that lowers remediation friction without introducing non-deterministic merge gates or prompt-injection/exfiltration paths.

---

## 2. Key Architectural Decisions & Tradeoffs

| Decision Area | Chosen Design | Rejected Alternative(s) | Tradeoff & Rationale |
|---|---|---|---|
| **Cloud & K8s Platform** | **AWS + EKS** (private API endpoint, VPC PrivateLink endpoints, KMS CMKs) | Multi-cloud (EKS + AKS) | Single-cloud depth beats shallow multi-cloud boilerplate. PrivateLink endpoints remove NAT Gateway spend (~$\$32$/AZ/mo) and eliminate arbitrary internet egress. |
| **Workload Identity** | **EKS Pod Identity** + IAM Permission Boundaries | Legacy IRSA; static IAM user keys | Pod Identity eliminates OIDC provider thumbprint drift and scales across clusters without per-cluster trust-policy sprawl. Permission boundaries enforce a hard ceiling against IAM escalation even if a workload policy is over-scoped. |
| **Cluster Human Auth & JIT** | **EKS Access Entries (`API` mode)**, `bootstrap_cluster_creator_admin_permissions = false`, short-lived STS sessions (`3600s`) | Legacy `aws-auth` ConfigMap; static kubeconfigs | Disabling `aws-auth` removes a notorious misconfiguration/lockout vector. *Boundary:* Approval workflows for human JIT (e.g., AWS IAM Identity Center / Teleport / P0) live at the IdP broker layer and bind to the scoped IAM roles/Access Entries codified here. |
| **Policy-as-Code Stack** | **OPA/Conftest (Rego)** for Terraform plans + **Kyverno** for Kubernetes admission & manifest tests | OPA Gatekeeper for everything; Kyverno-only | Rego excels at arbitrary JSON evaluation (`tfplan.json`). Kyverno excels in Kubernetes (native YAML, `generate` rules for default-deny `NetworkPolicy`, built-in `kyverno test` CLI, first-class `PolicyException` CRDs). |
| **CI Validation & Cost** | Offline `terraform validate` + native `*.tftest.hcl` (mocked AWS provider) + Trivy/Checkov on every PR; manual OIDC deploy | Always-on live EKS sandbox | Proves security invariants deterministically on every PR at $\$0$ cloud burn while remaining directly deployable via GitHub OIDC (`infra/bootstrap/`). |
| **Terraform State Locking** | **Terraform 1.10+ native S3 lockfile** (`use_lockfile = true`) | DynamoDB lock table | Removes DynamoDB operational/IAM surface while keeping KMS encryption, versioning, TLS-only policy, and S3 server access logging. |
| **CI Supply Chain** | Full **40-char commit SHA pinning**, top-level `permissions: {}`, `persist-credentials: false`, Dependabot 7-day cooldown, **`zizmor` + `actionlint`** | Floating tags (`@v4`); un-audited workflows | Tag-rewriting supply-chain compromises (e.g., `aquasecurity/trivy-action` CVE-2026-33634 in March 2026) prove mutable tags are unsafe for privileged CI runners. |
| **Agentic Triage Tool** | **Python 3.12+ (`uv` + Pydantic)** CLI/action consuming *redacted* plan summaries + SARIF | TypeScript native action; LLM as merge gate | Deterministic scanners own pass/fail. Python + Pydantic gives strict schema validation on LLM output before touching GitHub PR comments. |

---

## 3. Threat Model (STRIDE Summary)

### Trust Boundary A: Cloud & Kubernetes Infrastructure
| Threat | Attack Vector | Control / Mitigation |
|---|---|---|
| **Spoofing / Credential Theft** | Pod queries EC2 IMDSv1 to steal node IAM role | Launch template enforces `http_tokens = "required"` and `http_put_response_hop_limit = 1` (blocks pod hop). |
| **Elevation of Privilege** | Compromised pod escapes container or escalates IAM | Kyverno blocks privileged/hostPath/root containers (Week 2); Pod Identity roles enforce IAM Permission Boundary denying `iam:*`, `sts:AssumeRole`, `organizations:*`. |
| **Information Disclosure** | Public Kubernetes API exposure; unencrypted etcd secrets or EBS volumes | `endpoint_public_access = false`; KMS CMK encryption for K8s `secrets`, gp3 root volumes, CloudWatch logs, and S3 buckets; VPC Flow Logs (`ALL`). |
| **Lateral Movement** | Flat pod network allows compromised service to reach cluster neighbors | Default-deny `NetworkPolicy` baseline + Kyverno rule requiring explicit network policies per namespace (Week 2). |

### Trust Boundary B: CI/CD Pipeline & Supply Chain
| Threat | Attack Vector | Control / Mitigation |
|---|---|---|
| **Tampering (Action Compromise)** | Upstream action tag force-pushed with credential exfiltrator | All third-party actions pinned to immutable commit SHAs; Dependabot cooldown (7 days); `zizmor` audits workflows in CI. |
| **Elevation of Privilege (`GITHUB_TOKEN`)** | Over-privileged workflow token modifies repo or releases | Top-level `permissions: {}` on every workflow; minimal per-job scopes; `persist-credentials: false` on checkout. |
| **Secret Exposure** | Developer commits AWS key, API token, or `.tfvars` secret | Local pre-commit Gitleaks + CI full-history `gitleaks-action`; `.gitignore` blocks `*.tfvars` and `*.tfstate*`. |
| **Audit Repudiation** | Ephemeral CI logs expire or are altered before SOC 2 audit | Normalized JSON evidence bundles hashed (`SHA256SUMS`), signed via GitHub Artifact Attestations (`actions/attest-build-provenance`), and targeted to an S3 Object Lock (WORM) bucket. |

### Trust Boundary C: Agentic Security Triage (Week 3)
| Threat | Attack Vector | Control / Mitigation |
|---|---|---|
| **Secret Exfiltration to LLM API** | Raw `terraform show -json` leaks secrets/state attributes to third-party LLM | Mandatory deterministic sanitizer strips `sensitive_values`, state blobs, and high-entropy tokens before any prompt leaves the runner. |
| **Indirect Prompt Injection** | Attacker embeds instructions in PR diff, resource tags, or commit message to suppress findings or hijack PR comment | LLM is strictly advisory (never controls merge status); untrusted data wrapped in strict delimiters; LLM output parsed into a strict Pydantic schema (no raw markdown passthrough or tool execution). |
| **Fork PR CI Takeover** | `pull_request_target` checks out untrusted fork code with write tokens + LLM API secrets | Workflow forbids `pull_request_target` with checkout; runs unprivileged on `pull_request` (or isolated artifact handoff with `pull-requests: write` only on the final render step). |

---

## 4. Developer Friction Mitigation

Security controls that slow engineers down get bypassed. Friction is minimized by design:

1. **Zero-surprise local parity:** `Makefile` (`make check-all`) and `.pre-commit-config.yaml` run the exact same formatting, secret scanning, IaC, and workflow lint checks locally in seconds before push.
2. **Actionable errors over cryptic blocks:** Every Kyverno and Conftest policy (Week 2) includes a concrete remediation snippet and doc link in its failure message.
3. **Time-bounded exception path (Week 2):** Legitimate workload exceptions use declarative Kyverno `PolicyException` manifests with mandatory `expires` metadata and `.github/CODEOWNERS` security sign-off—no Slack backchannels or permanent global disables.
4. **Noise reduction via triage (Week 3):** The agentic triage tool deduplicates overlapping Trivy/Checkov/OPA findings into one concise PR comment ranked by exploitability, with minimal copy-paste HCL/YAML patches.

---

## 5. Continuous Compliance Control Mapping (SOC 2 TSC)

| SOC 2 Criteria | Control Objective | Automated Evidence Source |
|---|---|---|
| **CC6.1** (Logical Access) | Least-privilege IAM, no static keys, scoped cluster auth | Terraform tests (`authentication_mode = "API"`, Pod Identity, OIDC trust conditions), Checkov/Trivy SARIF |
| **CC6.6** (Boundary Protection) | Private networking, zero public EKS API, default-deny egress/ingress | VPC private-only tests, IMDSv2 hop=1 test, Kyverno NetworkPolicy & Ingress policy reports (Week 2) |
| **CC7.1** (Monitoring & Vulnerability Mgmt) | Continuous scanning, full control-plane & VPC flow logging | Trivy/Checkov/Gitleaks/Zizmor SARIF outputs, EKS 5-type audit logs + VPC Flow Logs checks |
| **CC8.1** (Change Management) | Peer-reviewed, tested infra/policy changes with provenance | `CODEOWNERS` enforcement, CI run metadata (`commit_sha`, `run_id`), signed `attest-build-provenance` bundles |

---

## 6. Known Tradeoffs & Roadmap Boundaries

- **`ReadOnlyAccess` on CI Plan Role:** `infra/bootstrap/github-oidc.tf` currently attaches AWS managed `ReadOnlyAccess` to the PR plan role to avoid brittle 100-action allowlists during baseline iteration. *Production hardening:* replace with a service-scoped read-only policy (`eks:Describe*`, `ec2:Describe*`, `kms:Describe*`, `iam:Get*`, `logs:Describe*`) that excludes data-plane reads (`s3:GetObject`, `ssm:GetParameter`).
- **Evidence Bucket Lock Mode:** Defaults to `GOVERNANCE` in `infra/bootstrap/variables.tf` so sandbox teardown remains possible; production deployments must set `evidence_lock_mode = "COMPLIANCE"`.
- **Execution Plan:**
  - **Week 1 (Done):** Terraform bootstrap + hardened AWS/EKS baseline + offline `tftest`, SHA-pinned GitHub Actions skeleton, ADR-001.
  - **Week 2:** Conftest/Rego Terraform plan rules, Kyverno ClusterPolicies + good/bad K8s fixtures, `compliance/control-map.yaml` + `collector.py`.
  - **Week 3:** `tools/sec-triage` (Python `uv` + Pydantic) sanitizer, SARIF/plan analyzer, and PR comment publisher.
  - **Week 4:** End-to-end demo artifacts, threat-model attack/block walkthroughs, final polish.
