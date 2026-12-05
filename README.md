# pos_tech_fiap_lambda_terraform

Terraform da Lambda `jlapp-lambda-cliente` (imagem de container via ECR) + API Gateway (`/jwt`, `/cliente`, `/cliente/{cpf}`).

## Rotas dos serviços do EKS (F2)

Com `eks_routes_enabled = true`, o API Gateway também expõe `/api/v1/*` via VPC Link v2 para o ALB interno do EKS:
- JWT do totem (authorizer = esta mesma Lambda) nas rotas de cliente;
- API key de staff (`x-api-key`, `terraform output -raw staff_api_key`) nas administrativas;
- webhook aberto no gateway, com HMAC validado no pagamento.

Modelo completo em `docs/ai/specs/f2-auth-api-gateway.md` do workspace. O ALB (achado pela tag `elbv2.k8s.aws/cluster`) só existe depois do 1º deploy dos serviços: num ambiente novo o primeiro apply vai com `false`, e depois do deploy dos serviços passa a `true` (no dev o `deploy-services-dev.sh` grava `eks_routes_enabled = true` em `alb.auto.tfvars`; em hom/prod mude `envs/<env>.tfvars`).

## Ambientes

3 ambientes (dev/hom/prod). `var.environment` também nomeia o stage do API Gateway (antes era sempre `prod` fixo). Ver `envs/`.

## Uso contra AWS real

```bash
terraform init -backend-config=envs/hom-backend.hcl
terraform workspace select -or-create hom
terraform apply -var-file=envs/hom.tfvars
```

## Uso local contra LocalStack

Lambda + IAM + API Gateway são totalmente suportados pelo LocalStack Community:

```bash
docker compose -f docker-compose.localstack.yml up -d
terraform init
terraform apply -var-file=envs/dev-local.tfvars -var="localstack_enabled=true" -auto-approve
terraform destroy -var-file=envs/dev-local.tfvars -var="localstack_enabled=true" -auto-approve
docker compose -f docker-compose.localstack.yml down
```
