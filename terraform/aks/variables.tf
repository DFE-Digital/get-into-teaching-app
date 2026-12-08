variable "app_name" { default = null }

variable "cluster" {
  description = "AKS cluster where this app is deployed. Either 'test' or 'production'"
}
variable "namespace" {
  description = "AKS namespace where this app is deployed"
}
variable "environment" {
  description = "Name of the deployed environment in AKS"
}
variable "azure_resource_prefix" {
  description = "Standard resource prefix. Usually s189t01 (test) or s189p01 (production)"
}
variable "config_short" {
  description = "Short name of the environment configuration, e.g. dv, st, pd..."
}
variable "service_name" {
  description = "Full name of the service. Lowercase and hyphen separated"
}
variable "service_short" {
  description = "Short name to identify the service. Up to 6 charcters."
}
variable "deploy_azure_backing_services" {
  default     = true
  description = "Deploy real Azure backing services like databases, as opposed to containers inside of AKS"
}
variable "enable_postgres_ssl" {
  default     = true
  description = "Enforce SSL connection from the client side"
}
variable "enable_postgres_backup_storage" {
  default     = false
  description = "Create a storage account to store database dumps"
}
variable "docker_image" {
  description = "Docker image full name to identify it in the registry. Includes docker registry, repository and tag e.g.: ghcr.io/dfe-digital/teacher-pay-calculator:673f6309fd0c907014f44d6732496ecd92a2bcd0"
}
variable "enable_dfe_analytics_federated_auth" {
  description = "Create the resources in Google cloud for federated authentication and enable in application"
  default     = false
}
variable "dataset_name" {
  description = "dfe analytics dataset name in Google Bigquery"
  default     = "not in use"
}
variable "external_url" {
  default     = null
  description = "Healthcheck URL for StatusCake monitoring"
}
variable "statuscake_contact_groups" {
  default     = [185037, 282453]
  description = "ID of the contact group in statuscake web UI"
}
variable "enable_monitoring" {
  default     = false
  description = "Enable monitoring and alerting"
}
variable "pr_number" {
  type    = string
  default = ""
}
# from paas
variable "basic_auth" {
  default = 1
}
variable "asset_hostnames" {
  default = []
}
variable "internet_hostnames" {
  default = []
}
variable "command" {
  type    = list(string)
  default = []
}
variable "replicas" {
  default = 1
  type    = number
}
variable "memory_max" {
  default = "1Gi"
  type    = string
}
variable "azure_maintenance_window" {
  default = null
}
variable "postgres_flexible_server_sku" {
  default = "B_Standard_B1ms"
}
variable "postgres_enable_high_availability" {
  default = false
}
variable "enable_logit" { default = false }
variable "enable_prometheus_monitoring" {
  type    = bool
  default = false
}

variable "worker_memory_max" {
  description = "Maximum memory of the background worker"
  default     = "1Gi"
}

variable "worker_replicas" {
  description = "Number of background worker replicas"
  default     = 1
}

variable "postgres_version" { default = 17 }

variable "job_queue_adapter" {
  description = "Active Job backend; switch only after completing the queue cutover runbook"
  type        = string
  default     = "sidekiq"

  validation {
    condition     = contains(["sidekiq", "solid_queue"], var.job_queue_adapter)
    error_message = "job_queue_adapter must be sidekiq or solid_queue."
  }
}

variable "deploy_redis_cache" {
  default     = false
  description = "Deploy a separate Redis instance for caching (production only)"
}

variable "pg_airbyte_enabled" {
  description = "Enable Airbyte integration for Postgres"
  default     = false
}

# wal_threshold is read by the database-replication-monitor workflow, not by terraform
variable "wal_threshold" {
  default     = null
  description = "WAL size in bytes above which the monitor workflow drops the Airbyte replication slot"
}

locals {
  gcp_project_id    = "get-into-teaching"
  gcp_region        = "europe-west2"
  gcp_taxonomy_id   = "6582996680844371982"
  gcp_policy_tag_id = "3882815557042264125"
  gcp_keyring       = "git-key-ring"
  gcp_key           = "git-key"

  postgres_ssl_mode = var.enable_postgres_ssl ? "require" : "disable"
}
