# Secrets Directory

This directory contains example secret files that need to be sealed with kubeseal.

## Important Security Notes

- **DO NOT** commit plain-text secrets to Git
- The `.gitignore` file is configured to prevent accidental commits
- Only commit sealed secrets (SealedSecret resources)

## Files

- `mysql-secret.yaml` - Plain-text MySQL credentials (example)
- `redis-secret.yaml` - Plain-text Redis credentials (example)

After sealing with kubeseal, the sealed versions will be stored in the `k8s/` directory.
