###############################################################################
# azurerm_virtual_desktop_workspace_application_group_association
#
#   A single keystone record named `this`, per this module suite's
#   standalone-module convention -- although "record" overstates it. There is
#   no association object in Azure: the provider GETs the workspace, appends
#   the application group to its `applicationGroupReferences` list, and PATCHes
#   the workspace back. The Terraform ID is synthetic.
#
#   The `timeouts` block renders THREE keys, not four. Both arguments are
#   force-new and the provider declares no update function, so the schema has
#   no update timeout to set.
###############################################################################

resource "azurerm_virtual_desktop_workspace_application_group_association" "this" {
  # Mutated by this resource: its applicationGroupReferences list is read,
  # appended to, and written back.
  workspace_id = var.workspace_id

  # Appended to that list. Matched case-insensitively by the provider.
  application_group_id = var.application_group_id

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
