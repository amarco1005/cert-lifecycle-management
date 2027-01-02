# Certificate Lifecycle Management (CLM) Console

A hub-and-spoke Certificate Lifecycle Management (CLM) desktop console and orchestration engine built with **PowerShell**, **Posh-ACME**, and **Windows Presentation Foundation (WPF)** to automate X.509 SSL/TLS certificate discovery, issuance, renewal, format conversion, and push deployment across hybrid Windows and Linux infrastructure.

<img width="1920" height="1032" alt="POSHScreenShot" src="https://github.com/user-attachments/assets/7ac1a66f-52a2-463f-9762-59521919e4d7" />


## Documentation & Live Links

- **Architecture & Deployment Runbook (v3):** [View PDF in repo (`docs/`)](docs/Certificate_Lifecycle_Automation_Runbook-v3-Complete.pdf) · [Google Drive Backup](https://drive.google.com/file/d/1dth30j4KpQaFPReXfRj_meAf5BQmjpok/view?usp=drivesdk)
- **PKI & Certificate Lifecycle Management (Confluence):** [PKI & Certificate Lifecycle Management — al-techblog.atlassian.net](https://al-techblog.atlassian.net/wiki/spaces/FH/pages/11829250/PKI+Certificate+Lifecycle+Management)
- **Live Certificate Inventory (Confluence):** [Live Certificate Inventory — al-techblog.atlassian.net](https://al-techblog.atlassian.net/wiki/spaces/FH/pages/12156929)
- **WPF Management Console Script:** [`src/Start-CertDashboardGUI.ps1`](src/Start-CertDashboardGUI.ps1) · [Google Drive Backup](https://drive.google.com/file/d/1ZKhKPL09LaNsobT-6hRp6w5vo0wMddnD/view?usp=drivesdk)

## Architecture Overview

Rather than running Certbot on Linux hosts or installing ACME agents on individual Windows web servers, all certificate requests, DNS-01 challenges, and renewals execute centrally on one hardened Windows management node. Target servers remain passive deployment endpoints.

| Component | Technology | Role |
| :--- | :--- | :--- |
| **Central Orchestrator** | Windows Management Node + Posh-ACME | CLM control plane for ACMEv2 registration, renewals, and scheduled execution |
| **DNS-01 REST API** | GoDaddy Registrar + Cloudflare Free DNS | Automated `_acme-challenge` TXT validation via scoped Cloudflare Bearer token |
| **Linux Apache Targets** | SSH/SCP + passwordless `sudo` reload | Receives `cert.pem`, `privkey.pem`, and `chain.pem` under `/etc/ssl/acme/<domain>/` |
| **Windows IIS Targets** | PowerShell Remoting (WinRM) | Pushes `.pfx` to `Cert:\LocalMachine\My` and swaps HTTPS binding thumbprints |
| **Private Enterprise PKI** | Active Directory Certificate Services (AD CS) | Queried via `certutil` and merged into the unified inventory |
| **Inventory & Reporting** | CSV/JSON + Confluence REST API | Tracks targets/status in `targets.json` & `cert_inventory.csv` and publishes via `Invoke-RestMethod` |

## Key Features

- **Native WPF Management Console (`src/Start-CertDashboardGUI.ps1`):** Onboard managed certificate targets, inspect serial numbers and expiration status via centralized CSV/JSON inventory tracking, and trigger on-demand renewals.
- **Automated ACMEv2 & AD CS Orchestration (`Invoke-CertLifecycle.ps1` — coming soon):** Integrates internal AD CS database queries (`certutil`) and external Let's Encrypt renewals (`Posh-ACME` with Cloudflare DNS-01 API challenges).
- **Cross-Platform Format Conversion & Push Deployment:** Automates OpenSSL and Java Keytool conversions across `PEM`, `PFX`/`P12`, and `JKS` formats, pushing renewed certificates directly to Windows IIS (WinRM) and Linux Apache (SSH/SCP).
- **Governance Reporting & Alerting:** Generates HTML compliance dashboards, proactive expiration alerts, and automated Confluence REST API publishing for audit-ready PKI documentation.

## Repository Structure

```text
cert-lifecycle-management/
├── docs/
│   └── Certificate_Lifecycle_Automation_Runbook-v3-Complete.pdf
├── src/
│   └── Start-CertDashboardGUI.ps1
├── .gitignore
└── README.md
```

## Security Notice

Never commit live private keys, certificates, API tokens, credentials, or production inventory exports to this repository. The included `.gitignore` excludes `.pfx`, `.p12`, `.key`, `.pem`, `.jks`, `.csv`, local `targets.json`, and credential/secret files by default.

## Author

**Albert Marco** — IAM & Active Directory Engineer | PKI & PowerShell Automation  
[LinkedIn](https://www.linkedin.com/in/albert-marco)
