variable "truenas_endpoint" {
  description = "TrueNAS WebSocket API endpoint, e.g. wss://nas.example.com/api/current"
  type        = string
}

variable "truenas_api_key" {
  description = "TrueNAS API key for the truenas provider (Settings > API Keys in the TrueNAS UI)"
  type        = string
  sensitive   = true
}

variable "truenas_insecure_tls" {
  description = "Skip TLS certificate verification against the TrueNAS endpoint (the NAS serves its own UI certificate)"
  type        = bool
  default     = true
}

variable "b2_backup_account" {
  description = "Backblaze B2 account/key ID used for cloud sync backups"
  type        = string
  sensitive   = true
}

variable "b2_backup_key" {
  description = "Backblaze B2 application key used for cloud sync backups"
  type        = string
  sensitive   = true
}

variable "b2_backup_encryption_password" {
  description = "Encryption password for B2 cloud sync tasks"
  type        = string
  sensitive   = true
}

variable "b2_backup_encryption_salt" {
  description = "Encryption salt for B2 cloud sync tasks"
  type        = string
  sensitive   = true
}
