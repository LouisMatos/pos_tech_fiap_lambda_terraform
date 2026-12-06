output "main_url" {
  value = aws_api_gateway_stage.this.invoke_url
}

output "staff_api_key" {
  value     = aws_api_gateway_api_key.staff.value
  sensitive = true
}
