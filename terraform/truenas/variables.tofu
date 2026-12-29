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
  description = "Skip TLS certificate verification against the TrueNAS endpoint"
  type        = bool
  default     = false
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

  validation {
    condition     = var.b2_backup_key != ""
    error_message = "The B2 key is empty. Applying it would overwrite the one on the NAS."
  }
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

variable "cloudflare_api_token" {
  description = "Cloudflare API token for ACME DNS-01 challenges"
  type        = string
  sensitive   = true

  validation {
    condition     = var.cloudflare_api_token != ""
    error_message = "The Cloudflare token is empty. Applying it would overwrite the one on the NAS."
  }
}

variable "smtp_username" {
  description = "Migadu mailbox used to send mail (also the sender address)"
  type        = string
  sensitive   = true
}

variable "smtp_password" {
  description = "Password of the Migadu mailbox"
  type        = string
  sensitive   = true

  validation {
    condition     = var.smtp_password != ""
    error_message = "The SMTP password is empty. Applying it would overwrite the one on the NAS."
  }
}
