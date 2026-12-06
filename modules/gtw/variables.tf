variable "name_api_gtw" {}
variable "description_name_api_gtw" {}
variable "path_lambda_pos_tech" {}
variable "path_lambda_pos_tech_jwt" {}
variable "path_lambda_pos_tech_cpf" {}
variable "jlapp_lambda" {}
variable "stage_name" {
  default = "dev"
}

variable "throttling_rate_limit" {
  type = number
}

variable "throttling_burst_limit" {
  type = number
}

variable "access_log_enabled" {
  type = bool
}

variable "eks_routes_enabled" {
  type = bool
}

variable "cluster_name" {
  type = string
}

variable "legado_enabled" {
  type = bool
}
