# API key of the read-only `truenas_mcp` user, used by the TrueNAS MCP server. TrueNAS only returns the plaintext key
# when it is created, so it lives in this unit's state and is handed to the utils cluster's 1Password vault by
# `infrastructure/1password/kubernetes-utils-truenas`.
#
# Once the timer is due, the next apply replaces the key, and the 1Password unit hands over the new one. TrueNAS does
# not allow two keys with the same name, so the old key is deleted first: its users fail until they have the new one.
resource "time_rotating" "mcp_api_key" {
  rotation_days = 30
}

resource "truenas_api_key" "mcp" {
  name     = "truenas-mcp-home-ops"
  username = truenas_user.this["truenas_mcp"].username

  lifecycle {
    replace_triggered_by = [time_rotating.mcp_api_key]
  }
}

output "mcp_login" {
  description = "Login of the TrueNAS MCP server, with its API key as the password"
  value = {
    username = truenas_api_key.mcp.username
    password = truenas_api_key.mcp.key
  }
  sensitive = true
}
