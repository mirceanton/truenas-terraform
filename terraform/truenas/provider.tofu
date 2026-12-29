terraform {
  # Write-only arguments (provider_secrets_wo, encryption_password, encryption_salt) need OpenTofu >= 1.11.
  required_version = ">= 1.11"

  required_providers {
    truenas = {
      source  = "truenas/truenas"
      version = "1.12.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
    time = {
      source  = "hashicorp/time"
      version = "0.14.2"
    }
  }
}

# Official first-party provider: a WebSocket JSON-RPC session against the middleware at /api/current,
# authenticated with an API key. No SSH transport. Requires TrueNAS 25.04 or later.
provider "truenas" {
  endpoint = var.truenas_endpoint
  api_key  = var.truenas_api_key

  # The NAS serves a publicly trusted (Let's Encrypt) certificate, so it is verified.
  insecure = var.truenas_insecure_tls
}
