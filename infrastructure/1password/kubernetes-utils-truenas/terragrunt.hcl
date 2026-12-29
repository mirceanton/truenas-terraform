include "root" { path = find_in_parent_folders("root.hcl") }

dependency "truenas" {
  config_path = find_in_parent_folders("truenas")

  # Lets `plan` run before these exist in the truenas unit's state.
  mock_outputs = {
    mcp_login   = { username = "mock-user", password = "mock-password" }
    garage_chap = { username = "mock-user", password = "mock-password" }
  }
  mock_outputs_merge_strategy_with_state  = "shallow"
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

terraform {
  source = "git::https://github.com/mirceanton/terraform-modules-1password.git//modules/1password-item?ref=v0.1.1"
}

inputs = {
  vault_name = basename(get_terragrunt_dir())
  notes      = "Managed by Terraform in mirceanton/truenas-terraform."
  #? Read by the utils cluster's ExternalSecret for the TrueNAS MCP server.
  secrets = {
    "TrueNAS MCP" = {
      category = "login"
      username = dependency.truenas.outputs.mcp_login.username
      password = dependency.truenas.outputs.mcp_login.password
    }
    #? Read by the utils cluster's ExternalSecret for the Garage volumes.
    "Garage iSCSI" = {
      category = "login"
      username = dependency.truenas.outputs.garage_chap.username
      password = dependency.truenas.outputs.garage_chap.password
    }
  }
}
