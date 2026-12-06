environment         = "hom"
aws_region          = "us-east-1"
function_name       = "jlapp-lambda-cliente-hom"
dynamodb_table_name = "Customers-hom"
memory_size         = 128
timeout             = 60
# true depois do 1º deploy dos serviços (o ALB interno precisa existir)
eks_routes_enabled = false
