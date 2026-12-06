module "master" {
  source = "./modules/master"

  aws_region   = var.aws_region
  version_role = var.version_role

  function_name = var.function_name
  imagem_name   = var.imagem_name
  package_type  = var.package_type

  timeout = var.timeout

  memory_size = var.memory_size

  lambda_arch = var.lambda_arch

  environment = var.environment

  dynamodb_table_name = var.dynamodb_table_name
}

module "gtw" {
  source = "./modules/gtw"

  name_api_gtw             = var.name_api_gtw
  description_name_api_gtw = var.description_name_api_gtw
  path_lambda_pos_tech     = var.path_lambda_pos_tech
  jlapp_lambda             = module.master.jlapp_lambda
  path_lambda_pos_tech_jwt = var.path_lambda_pos_tech_jwt
  path_lambda_pos_tech_cpf = var.path_lambda_pos_tech_cpf
  stage_name               = var.environment

  throttling_rate_limit  = var.throttling_rate_limit
  throttling_burst_limit = var.throttling_burst_limit
  access_log_enabled     = var.access_log_enabled

  eks_routes_enabled = var.eks_routes_enabled
  legado_enabled     = var.legado_enabled
  cluster_name       = "jlapp-cluster-${var.environment}"

}
