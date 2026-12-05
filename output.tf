output "main_url" {
  description = "Endpoint do API Gateway"
  value       = module.gtw.main_url
}

output "staff_api_key" {
  description = "API key de staff (header x-api-key). terraform output -raw staff_api_key"
  value       = module.gtw.staff_api_key
  sensitive   = true
}
