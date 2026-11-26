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

# -------------------------------------------------------------------------------------------------
# One-cycle leftovers for the `truenas-legacy` provider (see provider.tofu). Delete after the apply
# that forgets the old provider's objects.
# -------------------------------------------------------------------------------------------------
variable "truenas_host" {
  description = "TrueNAS server hostname or IP address (legacy SSH provider only)"
  type        = string
}

variable "ssh_port" {
  description = "SSH port (legacy SSH provider only)"
  type        = number
  default     = 22
}

variable "ssh_user" {
  description = "SSH username (legacy SSH provider only)"
  type        = string
  default     = "terraform"
}

variable "ssh_private_key" {
  description = "SSH private key contents (legacy SSH provider only)"
  type        = string
  sensitive   = true
}

variable "ssh_host_key_fingerprint" {
  description = "SHA256 fingerprint of the TrueNAS server SSH host key (legacy SSH provider only)"
  type        = string
}
