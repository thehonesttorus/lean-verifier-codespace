# Lean 4 Verification Codespace

**Alternative Lean verification backend using GitHub Codespaces**

This repository provides a pre-configured Lean 4 + Mathlib environment that runs in GitHub Codespaces, eliminating Docker deployment issues and providing on-demand verification.

## 🎯 Purpose

Replaces the Fly.io/Cloud Run Lean server with an on-demand Codespace that:
- ✅ Pre-installs Lean 4 + full Mathlib (~10GB)
- ✅ Compiles Lean proofs via SSH
- ✅ Scales automatically (only runs when needed)
- ✅ No 8GB image size limits
- ✅ Pay-per-use (~$0.18/hour, only when verifying)

## 🏗️ Architecture

```
V2 RAG Verification Module (Node.js)
         ↓
Query Supabase (80k Mathlib constructs)
         ↓
Generate Lean proof with retrieved tactics
         ↓
┌────────────────────────────────────────┐
│  Codespaces Lean Verifier              │
│  1. Create/reuse codespace             │
│  2. SSH into codespace                 │
│  3. Write Lean file                    │
│  4. Run: lake env lean <file>          │
│  5. Return compile result              │
└────────────────────────────────────────┘
         ↓
✅/❌ Verification Result
```

## 🚀 Setup

### 1. Create this Repository on GitHub

```bash
# Create a new GitHub repository
gh repo create YOUR-ORG/lean-verifier-codespace --public --clone

# Copy these files to the repo
cd lean-verifier-codespace
cp -r .devcontainer .
cp setup.sh .
cp verify_claim.sh .

# Push to GitHub
git add .
git commit -m "Initial Lean 4 verification codespace"
git push origin main
```

### 2. Configure GitHub Token

Generate a GitHub Personal Access Token with `codespace` scope:

1. Go to: https://github.com/settings/tokens
2. Click "Generate new token (classic)"
3. Select scopes: `repo`, `codespace`, `workflow`
4. Generate and copy token

Add to your main application's `.env`:

```bash
# GitHub Codespaces Configuration
GITHUB_TOKEN=ghp_your_token_here
LEAN_VERIFIER_REPO_OWNER=YOUR-ORG
LEAN_VERIFIER_REPO_NAME=lean-verifier-codespace

# Verification Backend Selection
LEAN_VERIFICATION_BACKEND=codespaces  # or 'cloud-run'
```

### 3. Install GitHub CLI (for SSH access)

```bash
# macOS
brew install gh

# Windows
winget install GitHub.cli

# Linux
curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null
sudo apt update
sudo apt install gh
```

Authenticate:
```bash
gh auth login
```

## 📦 Repository Structure

```
lean-verifier-codespace/
├── .devcontainer/
│   └── devcontainer.json    # Codespace configuration
├── setup.sh                  # Lean + Mathlib installation
├── verify_claim.sh           # Quick verification script
├── lean_project/             # (Created during setup)
│   ├── lakefile.lean        # Mathlib dependency
│   ├── lean-toolchain       # Lean version
│   └── build/               # Pre-built Mathlib (~10GB)
└── README.md
```

## 🔧 How It Works

### First Verification (Cold Start)
1. **Create Codespace** (~60 seconds)
   - GitHub provisions VM
   - Runs `setup.sh` automatically
   - Downloads & builds Mathlib (~30 minutes, **cached forever**)

2. **Verify Proof** (~5-10 seconds)
   - SSH into codespace
   - Write Lean file
   - Compile with `lake env lean`
   - Return result

### Subsequent Verifications (Warm Start)
1. **Reuse Codespace** (~2 seconds)
   - Codespace already running or resumes
   
2. **Verify Proof** (~2-5 seconds)
   - Instant SSH connection
   - Compile proof
   - Return result

### Idle Timeout
- After 5 minutes of inactivity, codespace stops
- Next verification resumes it (~10 seconds)
- After 10 minutes stopped, codespace is deleted
- Next verification creates fresh one (~60 sec + cache restore)

## 💰 Cost Estimate

For **8,000 users** with **~1 verification/week**:

- **Active verification time**: 8,000 × 10 sec = ~22 hours/month
- **Idle warm time**: ~100 hours/month (kept alive for bursts)
- **Total**: ~120 hours/month × $0.18/hour = **$22/month**

Compare to Cloud Run:
- Similar cost (~$20-30/month)
- But NO deployment headaches!
- No Docker build failures
- No image size limits

## 🧪 Testing Locally

Before using in production, test the codespace:

```bash
# 1. Create a codespace manually
gh codespace create --repo YOUR-ORG/lean-verifier-codespace

# 2. SSH into it
gh codespace ssh --codespace <codespace-name>

# 3. Test a simple proof
cd /workspaces/lean-verifier-codespace/lean_project
cat > test.lean << 'EOF'
import Mathlib

example : 2 + 2 = 4 := by norm_num
EOF

lake env lean test.lean

# Should output: No errors!
```

## 🔄 Integration with V2 RAG System

The Codespaces backend integrates seamlessly with the V2 RAG verification flow:

```javascript
// In src/agents/leanVerifier.cjs
const { CodespacesLeanVerifier } = require('../../lean-verifier/codespaces-verifier.mjs');

const verifier = process.env.LEAN_VERIFICATION_BACKEND === 'codespaces'
  ? new CodespacesLeanVerifier()
  : new CloudRunLeanVerifier(); // Fallback

// Same API for both!
const result = await verifier.verifyClaim(claim, context);
```

## 🛠️ Maintenance

### Update Mathlib

To update to the latest Mathlib:

```bash
gh codespace ssh --codespace <name>
cd /workspaces/lean-verifier-codespace/lean_project
lake update
lake exe cache get
lake build
```

### Monitor Usage

Check codespace usage:
```bash
gh codespace list
```

Check costs:
```bash
gh api /user/codespaces/usage
```

## 🐛 Troubleshooting

### Codespace creation fails
```bash
# Check if repo exists
gh repo view YOUR-ORG/lean-verifier-codespace

# Check token permissions
gh auth status
```

### Lean compilation fails
```bash
# SSH into codespace
gh codespace ssh --codespace <name>

# Check Lean installation
lean --version
lake --version

# Rebuild Mathlib
cd lean_project
lake clean
lake build
```

### SSH connection timeout
```bash
# Check codespace status
gh codespace list

# Restart codespace
gh codespace stop --codespace <name>
gh codespace start --codespace <name>
```

## 📊 Monitoring

Add logging to track verification performance:

```javascript
console.log('[Codespaces] Verification time:', result.processing_time_ms, 'ms');
console.log('[Codespaces] Codespace age:', codespace.created_at);
console.log('[Codespaces] Cost estimate:', (result.processing_time_ms / 3600000 * 0.18).toFixed(4), 'USD');
```

## 🔐 Security

- ✅ Codespaces run in isolated containers
- ✅ Each verification uses a fresh file (no state leaks)
- ✅ GitHub token has minimal required scopes
- ✅ No persistent student data stored in codespace

## 🎉 Benefits Over Cloud Run/Fly.io

| Feature | Codespaces | Cloud Run/Fly.io |
|---------|-----------|------------------|
| Setup complexity | Low | High (Docker, deployment) |
| Image size limit | No limit | 8GB (Fly.io), 10GB (Cloud Run) |
| Mathlib support | Full (~10GB) | Limited (size issues) |
| Cold start | 60s (cached) | 30s |
| Warm start | 2-5s | 1-3s |
| Cost | $0.18/hour | $0.20/hour |
| Debugging | SSH access | Logs only |
| Maintenance | Update = `lake update` | Redeploy Docker image |

## 📝 License

MIT License - See main repository for details.

---

**Built for MathHub AI Tutor** - Formal verification of mathematical proofs using Lean 4 + Mathlib

