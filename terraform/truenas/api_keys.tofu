# API key of the read-only `truenas_mcp` user, used by the TrueNAS MCP server. TrueNAS only returns the plaintext key
# when it is created, so it lives in this unit's state and is handed to the clusters' 1Password vaults by
# `infrastructure/1password/kubernetes-*-truenas`.
# To rotate it, run `tofu apply -replace='truenas_api_key.mcp'`.
resource "truenas_api_key" "mcp" {
  name     = "truenas-mcp-home-ops"
  username = truenas_user.this["truenas_mcp"].username
}

output "mcp_api_key" {
  description = "API key of the truenas_mcp user"
  value       = truenas_api_key.mcp.key
  sensitive   = true
}
