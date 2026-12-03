include "root" { path = find_in_parent_folders("root.hcl") }

dependency "truenas" {
  config_path = find_in_parent_folders("truenas")

  # Lets `plan` run before the API key exists in the truenas unit's state.
  mock_outputs                            = { mcp_api_key = "mock-api-key" }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

terraform {
  source = "git::https://github.com/mirceanton/terraform-modules-1password.git//modules/1password-item?ref=v0.1.1"
}

inputs = {
  vault_name = basename(get_terragrunt_dir())
  notes      = "Managed by Terraform in mirceanton/truenas-terraform."
  #? Read by the home cluster's ExternalSecret for the TrueNAS MCP server, under the item name it already uses.
  secrets = {
    "TrueNAS MCP" = {
      category = "login"
      username = "truenas_mcp"
      password = dependency.truenas.outputs.mcp_api_key
    }
  }
}
