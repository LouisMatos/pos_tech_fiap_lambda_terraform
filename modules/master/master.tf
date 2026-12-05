data "aws_caller_identity" "account" {}

resource "aws_lambda_function" "jlapp_lambda" {
  function_name = var.function_name

  image_uri = "${data.aws_caller_identity.account.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/${var.imagem_name}"

  package_type = var.package_type

  role = aws_iam_role.lambda_role.arn

  timeout = var.timeout

  memory_size = var.memory_size

  architectures = [var.lambda_arch]

  environment {
    variables = {
      DYNAMODB_TABLE_NAME = var.dynamodb_table_name
      # Valor lido do Secrets Manager no cold start; nao fica em texto puro na env
      JWT_SECRET_ARN = aws_secretsmanager_secret.jwt.arn
    }
  }

  depends_on = [aws_cloudwatch_log_group.lambda, aws_secretsmanager_secret_version.jwt]
}

# Criado pelo Terraform para ter retencao e sumir no destroy (a Lambda criaria um sem expiracao).
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.function_name}"
  retention_in_days = 7
}

# Gerado pelo Terraform - nunca mais hardcoded no codigo/CI.
resource "random_password" "jwt_secret" {
  length  = 48
  special = false
}

resource "aws_secretsmanager_secret" "jwt" {
  name = "jlapp-jwt-secret-${var.environment}"
  # dev e efemero (destroy+redeploy com o mesmo nome); prod guarda 7 dias
  recovery_window_in_days = var.environment == "prod" ? 7 : 0
}

resource "aws_secretsmanager_secret_version" "jwt" {
  secret_id     = aws_secretsmanager_secret.jwt.id
  secret_string = random_password.jwt_secret.result
}