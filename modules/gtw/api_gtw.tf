# API Gateway REST: rotas da Lambda (/jwt, /cliente, /cliente/{cpf}) e, com
# var.eks_routes_enabled, as rotas dos servicos do EKS via VPC Link v2 para o
# ALB interno. Modelo de acesso: docs/ai/specs/f2-auth-api-gateway.md (workspace).
resource "aws_api_gateway_rest_api" "lambda_api_gtw" {
  name        = var.name_api_gtw
  description = var.description_name_api_gtw
}

# --- Rotas da Lambda ---------------------------------------------------------

// rota /cliente
resource "aws_api_gateway_resource" "lambda_api_gtw_resource" {
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  parent_id   = aws_api_gateway_rest_api.lambda_api_gtw.root_resource_id
  path_part   = var.path_lambda_pos_tech
}

// POST /cliente: a Lambda exige JWT do mesmo CPF do body
resource "aws_api_gateway_method" "lambda_get_cliente" {
  rest_api_id   = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id   = aws_api_gateway_resource.lambda_api_gtw_resource.id
  http_method   = "POST"
  authorization = "NONE"
}

// rota /cliente/{cpf}
resource "aws_api_gateway_resource" "lambda_api_gtw_resource_cpf" {
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  parent_id   = aws_api_gateway_resource.lambda_api_gtw_resource.id
  path_part   = var.path_lambda_pos_tech_cpf
}

// GET /cliente/{cpf}: devolve PII, so staff (API key)
resource "aws_api_gateway_method" "lambda_get_cliente_cpf" {
  rest_api_id      = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id      = aws_api_gateway_resource.lambda_api_gtw_resource_cpf.id
  http_method      = "GET"
  authorization    = "NONE"
  api_key_required = true
}

// rota /jwt
resource "aws_api_gateway_resource" "lambda_api_gtw_resource_jws" {
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  parent_id   = aws_api_gateway_rest_api.lambda_api_gtw.root_resource_id
  path_part   = var.path_lambda_pos_tech_jwt
}

// POST /jwt: aberto (emite o token do totem)
resource "aws_api_gateway_method" "lambda_post_jws" {
  rest_api_id   = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id   = aws_api_gateway_resource.lambda_api_gtw_resource_jws.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "lambda" {
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id = aws_api_gateway_resource.lambda_api_gtw_resource.id
  http_method = aws_api_gateway_method.lambda_get_cliente.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = var.jlapp_lambda.invoke_arn
}

resource "aws_api_gateway_integration" "lambda_jwt" {
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id = aws_api_gateway_resource.lambda_api_gtw_resource_jws.id
  http_method = aws_api_gateway_method.lambda_post_jws.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = var.jlapp_lambda.invoke_arn
}

resource "aws_api_gateway_integration" "lambda_cpf" {
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id = aws_api_gateway_resource.lambda_api_gtw_resource_cpf.id
  http_method = aws_api_gateway_method.lambda_get_cliente_cpf.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = var.jlapp_lambda.invoke_arn
}

# Uma permissao cobre as 3 rotas e o authorizer (execution_arn/authorizers/<id>).
resource "aws_lambda_permission" "apigw" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = var.jlapp_lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.lambda_api_gtw.execution_arn}/*"
}

# --- Authorizer (JWT do totem) -------------------------------------------------

# Mesma funcao Lambda: event.type == "TOKEN" despacha para autorizar().
resource "aws_api_gateway_authorizer" "jwt" {
  name                             = "jwt-cliente"
  rest_api_id                      = aws_api_gateway_rest_api.lambda_api_gtw.id
  type                             = "TOKEN"
  authorizer_uri                   = var.jlapp_lambda.invoke_arn
  identity_source                  = "method.request.header.Authorization"
  authorizer_result_ttl_in_seconds = 60
}

# --- Rotas dos servicos do EKS (VPC Link v2 -> ALB interno) -------------------

locals {
  eks_enabled = var.eks_routes_enabled
  # /legado/* só onde o monólito roda (dev/prod): sem ele, o Host não casa regra
  # nenhuma por host e a requisição cairia nas rotas dos microsserviços.
  legado_enabled = local.eks_enabled && var.legado_enabled

  # Recursos /api/v1/<svc> e quais tem filho {proxy+}
  eks_services = local.eks_enabled ? {
    pedidos  = { proxy = true }
    produtos = { proxy = true }
    clientes = { proxy = true }
    producao = { proxy = true }
    webhook  = { proxy = false }
  } : {}

  # auth: jwt = authorizer do totem; key = API key de staff; none = aberto (webhook tem HMAC)
  eks_methods = local.eks_enabled ? {
    pedidos_post          = { svc = "pedidos", proxy = false, method = "POST", auth = "jwt" }
    pedidos_get           = { svc = "pedidos", proxy = false, method = "GET", auth = "key" }
    pedidos_proxy_get     = { svc = "pedidos", proxy = true, method = "GET", auth = "jwt" }
    produtos_get          = { svc = "produtos", proxy = false, method = "GET", auth = "jwt" }
    produtos_post         = { svc = "produtos", proxy = false, method = "POST", auth = "key" }
    produtos_proxy_get    = { svc = "produtos", proxy = true, method = "GET", auth = "jwt" }
    produtos_proxy_put    = { svc = "produtos", proxy = true, method = "PUT", auth = "key" }
    produtos_proxy_delete = { svc = "produtos", proxy = true, method = "DELETE", auth = "key" }
    clientes_any          = { svc = "clientes", proxy = false, method = "ANY", auth = "key" }
    clientes_proxy_any    = { svc = "clientes", proxy = true, method = "ANY", auth = "key" }
    producao_proxy_get    = { svc = "producao", proxy = true, method = "GET", auth = "key" }
    producao_proxy_patch  = { svc = "producao", proxy = true, method = "PATCH", auth = "key" }
    webhook_post          = { svc = "webhook", proxy = false, method = "POST", auth = "none" }
  } : {}
}

resource "aws_api_gateway_resource" "api" {
  count       = local.eks_enabled ? 1 : 0
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  parent_id   = aws_api_gateway_rest_api.lambda_api_gtw.root_resource_id
  path_part   = "api"
}

resource "aws_api_gateway_resource" "api_v1" {
  count       = local.eks_enabled ? 1 : 0
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  parent_id   = aws_api_gateway_resource.api[0].id
  path_part   = "v1"
}

resource "aws_api_gateway_resource" "eks_svc" {
  for_each    = local.eks_services
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  parent_id   = aws_api_gateway_resource.api_v1[0].id
  path_part   = each.key
}

resource "aws_api_gateway_resource" "eks_proxy" {
  for_each    = { for k, v in local.eks_services : k => v if v.proxy }
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  parent_id   = aws_api_gateway_resource.eks_svc[each.key].id
  path_part   = "{proxy+}"
}

resource "aws_api_gateway_method" "eks" {
  for_each = local.eks_methods

  rest_api_id      = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id      = each.value.proxy ? aws_api_gateway_resource.eks_proxy[each.value.svc].id : aws_api_gateway_resource.eks_svc[each.value.svc].id
  http_method      = each.value.method
  authorization    = each.value.auth == "jwt" ? "CUSTOM" : "NONE"
  authorizer_id    = each.value.auth == "jwt" ? aws_api_gateway_authorizer.jwt.id : null
  api_key_required = each.value.auth == "key"

  request_parameters = each.value.proxy ? { "method.request.path.proxy" = true } : {}
}

# ALB do IngressGroup jlapp, criado pelo AWS Load Balancer Controller quando os
# Ingress dos servicos sobem (tag elbv2.k8s.aws/cluster e padrao do LBC; Project
# vem do IngressClassParams em pos_tech_fiap_terraform/k8s-bootstrap).
data "aws_lb" "eks" {
  count = local.eks_enabled ? 1 : 0

  tags = {
    "elbv2.k8s.aws/cluster" = var.cluster_name
    Project                 = "jlapp"
  }
}

data "aws_subnets" "private" {
  count = local.eks_enabled ? 1 : 0

  filter {
    name   = "tag:Name"
    values = ["${var.cluster_name}-private-1a", "${var.cluster_name}-private-1c"]
  }
}

data "aws_vpc" "cluster" {
  count = local.eks_enabled ? 1 : 0

  filter {
    name   = "tag:Name"
    values = ["${var.cluster_name}-vpc"]
  }
}

resource "aws_security_group" "vpc_link" {
  count       = local.eks_enabled ? 1 : 0
  name        = "${var.name_api_gtw}-${var.stage_name}-vpc-link"
  description = "ENIs do VPC Link v2 do API Gateway: so saida HTTP para o ALB interno"
  vpc_id      = data.aws_vpc.cluster[0].id

  egress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.cluster[0].cidr_block]
  }
}

resource "aws_apigatewayv2_vpc_link" "eks" {
  count              = local.eks_enabled ? 1 : 0
  name               = "${var.name_api_gtw}-${var.stage_name}"
  subnet_ids         = data.aws_subnets.private[0].ids
  security_group_ids = [aws_security_group.vpc_link[0].id]
}

# HTTP_PROXY repassa metodo, headers e corpo; o ALB roteia pelo path.
# uri define o Host enviado; integration_target e o ALB de fato (VPC Link v2).
resource "aws_api_gateway_integration" "eks" {
  for_each = local.eks_methods

  rest_api_id             = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id             = aws_api_gateway_method.eks[each.key].resource_id
  http_method             = aws_api_gateway_method.eks[each.key].http_method
  type                    = "HTTP_PROXY"
  integration_http_method = each.value.method
  uri                     = "http://${data.aws_lb.eks[0].dns_name}/api/v1/${each.value.svc}${each.value.proxy ? "/{proxy}" : ""}"
  connection_type         = "VPC_LINK"
  connection_id           = aws_apigatewayv2_vpc_link.eks[0].id
  integration_target      = data.aws_lb.eks[0].arn

  request_parameters = each.value.proxy ? { "integration.request.path.proxy" = "method.request.path.proxy" } : {}
}

# --- Monólito legado: /legado/* -> ALB com Host monolito.jlapp.internal ------
# Mesmas rotas /api/v1/* dos microsserviços, então o ALB separa por host
# (Ingress do namespace monolito). Só staff (API key): inclui o webhook antigo,
# que não tem HMAC.

resource "aws_api_gateway_resource" "legado" {
  count       = local.legado_enabled ? 1 : 0
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  parent_id   = aws_api_gateway_rest_api.lambda_api_gtw.root_resource_id
  path_part   = "legado"
}

resource "aws_api_gateway_resource" "legado_proxy" {
  count       = local.legado_enabled ? 1 : 0
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  parent_id   = aws_api_gateway_resource.legado[0].id
  path_part   = "{proxy+}"
}

resource "aws_api_gateway_method" "legado" {
  count              = local.legado_enabled ? 1 : 0
  rest_api_id        = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id        = aws_api_gateway_resource.legado_proxy[0].id
  http_method        = "ANY"
  authorization      = "NONE"
  api_key_required   = true
  request_parameters = { "method.request.path.proxy" = true }
}

resource "aws_api_gateway_integration" "legado" {
  count                   = local.legado_enabled ? 1 : 0
  rest_api_id             = aws_api_gateway_rest_api.lambda_api_gtw.id
  resource_id             = aws_api_gateway_method.legado[0].resource_id
  http_method             = aws_api_gateway_method.legado[0].http_method
  type                    = "HTTP_PROXY"
  integration_http_method = "ANY"
  # Host do uri vira o header Host (regra por host no ALB); o destino real é o ALB
  uri                = "http://monolito.jlapp.internal/api/v1/{proxy}"
  connection_type    = "VPC_LINK"
  connection_id      = aws_apigatewayv2_vpc_link.eks[0].id
  integration_target = data.aws_lb.eks[0].arn
  request_parameters = { "integration.request.path.proxy" = "method.request.path.proxy" }
}

# --- Deployment, stage, throttling, logs ------------------------------------

resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id

  # Redeploya quando qualquer rota/integracao muda (o deployment e um snapshot).
  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_method.lambda_get_cliente,
      aws_api_gateway_method.lambda_get_cliente_cpf,
      aws_api_gateway_method.lambda_post_jws,
      aws_api_gateway_integration.lambda,
      aws_api_gateway_integration.lambda_jwt,
      aws_api_gateway_integration.lambda_cpf,
      aws_api_gateway_authorizer.jwt,
      aws_api_gateway_method.eks,
      aws_api_gateway_integration.eks,
      aws_api_gateway_method.legado,
      aws_api_gateway_integration.legado,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_cloudwatch_log_group" "access" {
  count             = var.access_log_enabled ? 1 : 0
  name              = "/aws/apigateway/${var.name_api_gtw}-${var.stage_name}"
  retention_in_days = 7
}

# Access log exige a role de CloudWatch nas configuracoes da conta do API
# Gateway (aws_api_gateway_account, no stack account/ do pos_tech_fiap_terraform).
resource "aws_api_gateway_stage" "this" {
  rest_api_id   = aws_api_gateway_rest_api.lambda_api_gtw.id
  deployment_id = aws_api_gateway_deployment.this.id
  stage_name    = var.stage_name

  dynamic "access_log_settings" {
    for_each = var.access_log_enabled ? [1] : []
    content {
      destination_arn = aws_cloudwatch_log_group.access[0].arn
      format = jsonencode({
        requestId = "$context.requestId"
        ip        = "$context.identity.sourceIp"
        method    = "$context.httpMethod"
        path      = "$context.path"
        status    = "$context.status"
        latencyMs = "$context.responseLatency"
        authError = "$context.authorizer.error"
      })
    }
  }
}

resource "aws_api_gateway_method_settings" "all" {
  rest_api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
  stage_name  = aws_api_gateway_stage.this.stage_name
  method_path = "*/*"

  settings {
    throttling_rate_limit  = var.throttling_rate_limit
    throttling_burst_limit = var.throttling_burst_limit
  }
}

# --- API key de staff ----------------------------------------------------------

resource "aws_api_gateway_api_key" "staff" {
  name = "${var.name_api_gtw}-${var.stage_name}-staff"
}

resource "aws_api_gateway_usage_plan" "staff" {
  name = "${var.name_api_gtw}-${var.stage_name}-staff"

  api_stages {
    api_id = aws_api_gateway_rest_api.lambda_api_gtw.id
    stage  = aws_api_gateway_stage.this.stage_name
  }

  throttle_settings {
    rate_limit  = var.throttling_rate_limit
    burst_limit = var.throttling_burst_limit
  }
}

resource "aws_api_gateway_usage_plan_key" "staff" {
  key_id        = aws_api_gateway_api_key.staff.id
  key_type      = "API_KEY"
  usage_plan_id = aws_api_gateway_usage_plan.staff.id
}
