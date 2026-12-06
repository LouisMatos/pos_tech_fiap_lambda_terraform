environment         = "prod"
aws_region          = "us-east-1"
function_name       = "jlapp-lambda-cliente-prod"
dynamodb_table_name = "Customers-prod"
memory_size         = 256
timeout             = 60
# true depois do 1º deploy dos serviços (o ALB interno precisa existir)
eks_routes_enabled = false
