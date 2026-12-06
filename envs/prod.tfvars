environment         = "prod"
aws_region          = "us-east-1"
function_name       = "jlapp-lambda-cliente-prod"
dynamodb_table_name = "Customers-prod"
memory_size         = 512     # cold start; CPU da Lambda escala com a memória
timeout             = 10      # API Gateway REST corta em 29 s; 60 só segurava a função à toa
lambda_arch         = "arm64" # imagem arm64 (runner ubuntu-24.04-arm), igual ao dev
# true depois do 1º deploy dos serviços (o ALB interno precisa existir)
eks_routes_enabled = false
legado_enabled     = true # monólito roda neste ambiente (namespace monolito)
