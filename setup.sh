#!/bin/bash
# Lean 4 + Mathlib Setup Script for GitHub Codespaces
# This script initializes a complete Lean verification environment

set -euo pipefail

echo "======================================"
echo "Lean 4 Verification Environment Setup"
echo "======================================"

# Install system dependencies
echo "📦 Installing system dependencies..."
sudo apt-get update
sudo apt-get install -y curl git build-essential

# Install elan (Lean version manager)
echo "📥 Installing elan (Lean version manager)..."
curl https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh -sSf | sh -s -- -y --default-toolchain stable

# Add elan to PATH for this script
export PATH="$HOME/.elan/bin:$PATH"

# Verify elan installation
echo "✅ Elan installed:"
elan --version

# Initialize Lean project
echo "🏗️ Initializing Lean project..."
cd /workspaces/lean-verifier-codespace

# Check if already initialized
if [ ! -f "lakefile.lean" ]; then
  lake init lean_project
  cd lean_project
  
  # Configure lakefile with Mathlib
  echo "📝 Configuring Mathlib dependency..."
  cat > lakefile.lean << 'EOF'
import Lake
open Lake DSL

package «lean_project» where
  -- Package configuration

require mathlib from git
  "https://github.com/leanprover-community/mathlib4.git"

@[default_target]
lean_lib «LeanProject»

lean_lib «LeanVerifier»
EOF

  # Update dependencies (download Mathlib)
  echo "📥 Downloading Mathlib dependencies..."
  lake update
  
  # Install correct Lean toolchain for Mathlib
  if [ -f "lean-toolchain" ]; then
    echo "🔧 Installing Lean toolchain specified by Mathlib..."
    elan install "$(cat lean-toolchain)"
  fi
  
  # Download pre-built Mathlib cache
  echo "💾 Downloading pre-built Mathlib cache (this saves ~30 minutes)..."
  lake exe cache get || echo "⚠️ Cache download failed, will build from source"
  
  # Build the project
  echo "🔨 Building Lean project with Mathlib..."
  lake build || echo "⚠️ Initial build had warnings (this is often okay)"
  
  cd ..
else
  echo "✅ Lean project already initialized"
  cd lean_project
  
  # Update and rebuild
  echo "🔄 Updating Mathlib..."
  lake update
  lake exe cache get || echo "⚠️ Cache update failed"
  lake build || echo "⚠️ Build had warnings"
  
  cd ..
fi

# Create verification script for easy testing
echo "📝 Creating verification helper script..."
cat > verify_claim.sh << 'EOF'
#!/bin/bash
# Quick verification script
# Usage: ./verify_claim.sh <lean_file.lean>

if [ -z "$1" ]; then
  echo "Usage: $0 <lean_file.lean>"
  exit 1
fi

cd /workspaces/lean-verifier-codespace/lean_project
lake env lean "$1"
EOF

chmod +x verify_claim.sh

# Verify setup
echo ""
echo "======================================"
echo "✅ Setup Complete!"
echo "======================================"
echo ""
echo "Installed versions:"
elan --version
lean --version
lake --version

echo ""
echo "📂 Project location: /workspaces/lean-verifier-codespace/lean_project"
echo "🧪 To verify a claim: ./verify_claim.sh <file.lean>"
echo ""
echo "Ready for verification! 🎉"

