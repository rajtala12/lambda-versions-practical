# Lambda release lab

Dedicated AWS sandbox only. Region ap-southeast-2. Three services: order, payment, inventory. Terraform owns infrastructure; GitHub Actions owns application code and alias routing. The local wrapper follows defaults/items/try/for_each. It is intentionally standalone because the existing private Lambda module is incomplete (missing packaging resources and wrappers) and cannot safely be copied into this public repo.

## Setup
1. Create a dedicated sandbox IAM deployment identity with permissions for the required Terraform resources, Lambda, CodeDeploy, CloudWatch, IAM and the state bucket. Never use root keys. Prefer separate infrastructure and release roles for real production.
2. Create a private S3 state bucket in ap-southeast-2 with versioning, encryption and public access blocked. Keep it outside this stack.
3. In GitHub Settings > Secrets and variables > Actions, add secrets AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY. Add variables AWS_ACCOUNT_ID and TF_STATE_BUCKET.
4. Actions > Infrastructure > Run workflow > plan. Review the plan. Then run apply (which creates a fresh plan and applies it; not a formal reviewed saved-plan promotion).
5. Actions > Lambda release > order > release. Observe CodeDeploy, Lambda live alias and CloudWatch. Repeat for payment and inventory.
6. For v3 change the order handler to raise RuntimeError("sandbox rollback rehearsal"), commit, then release order. The alias alarm should stop the canary and trigger rollback. Check rollback deployment status in AWS; the workflow reports the original failure, not confirmed rollback completion.
7. For v4 restore a healthy handler with changed release text and release again. AWS assigns version numbers; do not assume they are consecutive.
8. To deploy an older published version, select rollback and enter the numbered version. This uses CodeDeploy with the configured traffic strategy.
9. Run Infrastructure > destroy when finished. State bucket remains; remove it separately only when no longer needed.

## Limitations
Manual workflow triggers, one service per run, globally serialized infrastructure and release jobs. No API Gateway yet; controlled alias invocations provide traffic. ZIP built directly in runner, not yet promoted via S3 artifact storage. Alarm threshold of one error is deliberately sensitive for this sandbox. No production approval or least-privilege IAM policy is provisioned yet. Terraform and AWS execution have not been validated. Do not use on company production. AWS charges may apply.
