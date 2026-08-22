###############################################################################
# Inputs -- azurerm_virtual_desktop_workspace_application_group_association
#
#   The join that makes an application group appear in a workspace's feed. It
#   is the step every other Azure Virtual Desktop module points at and none of
#   them performs.
#
#   Four things run through the two variables below:
#
#   1. IT IS NOT A REAL ARM RESOURCE. There is no such record in Azure. The
#      provider reads the WORKSPACE, appends the application group to its
#      `applicationGroupReferences` list, and PATCHES the workspace back. The
#      Terraform ID is synthetic.
#
#   2. THAT MAKES IT A READ-MODIFY-WRITE ON A SHARED LIST. Every association
#      against one workspace mutates the same field, and anything else that
#      writes that field can drop entries this resource believes it owns.
#
#   3. BOTH ARGUMENTS ARE FORCE-NEW AND THERE IS NO UPDATE OPERATION, so
#      `timeouts` declares THREE keys rather than four.
#
#   4. A LOST ASSOCIATION DISAPPEARS SILENTLY. The read looks for the group in
#      the workspace's list and, not finding it, removes the resource from
#      state with no error -- so drift here is a create on the next plan
#      rather than a message.
###############################################################################

variable "workspace_id" {
  description = <<-EOT
    Resource ID of the workspace whose feed this application group joins. REQUIRED and FORCE-NEW.

    IT COMES FROM THE WORKSPACE MODULE, which emits it as `id`.

    THIS RESOURCE MUTATES THE WORKSPACE. There is no association record in Azure: the provider GETs this
    workspace, appends the application group to its `applicationGroupReferences` list, and PATCHes the
    workspace back. The same happens in reverse on destroy.

    SO THE WORKSPACE IS SHARED MUTABLE STATE. Several associations against one workspace all rewrite the same
    list. Within a single Terraform run the provider serialises them with an internal lock on the workspace
    name, so a `for_each` over many groups is safe. Across runs, or against anything else that writes that
    list, it is a read-modify-write race: whichever write lands last wins, and the loser's association simply
    vanishes.

    THE WORKSPACE MUST ALREADY EXIST. The provider fails with `<workspace> was not found` rather than waiting
    for it. Referencing the workspace module's `id` gives Terraform the ordering for free; a hard-coded string
    does not.
  EOT
  type        = string

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]DesktopVirtualization/workspaces/[^/]+$", var.workspace_id))
    error_message = "workspace_id must be a workspace Resource ID: /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.DesktopVirtualization/workspaces/<workspace>. The check is anchored, so an APPLICATION GROUP ID and a HOST POOL ID are both refused -- all three sit under Microsoft.DesktopVirtualization and differ only in the type segment, which makes them easy to transpose between this resource's two arguments."
  }

  validation {
    condition     = var.workspace_id == trimspace(var.workspace_id)
    error_message = "workspace_id must not have leading or trailing whitespace - the module sends it unmodified, and the provider parses it as a Resource ID rather than trimming it first."
  }
}

variable "application_group_id" {
  description = <<-EOT
    Resource ID of the application group to publish in that workspace. REQUIRED and FORCE-NEW.

    IT COMES FROM THE APPLICATION-GROUP MODULE, which emits it as `id`.

    ONE GROUP MAY BE PUBLISHED IN ONLY ONE WORKSPACE. That is an Azure Virtual Desktop rule rather than a
    Terraform one, so nothing here refuses a second association naming the same group -- the service does, at
    apply.

    THE COMPARISON AZURE MAKES IS CASE-INSENSITIVE. The provider matches list entries with a case-insensitive
    compare, so an ID differing from yours only in case is recognised as the same association and does not
    produce a duplicate.

    BOTH ARGUMENTS ARE THE SAME SHAPE AND ARE EASY TO TRANSPOSE. Each is anchored to its own resource type so
    that swapping them fails at plan rather than at the service.
  EOT
  type        = string

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]DesktopVirtualization/applicationGroups/[^/]+$", var.application_group_id))
    error_message = "application_group_id must be an application group Resource ID: /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.DesktopVirtualization/applicationGroups/<group>. The check is anchored, so a WORKSPACE ID and a HOST POOL ID are both refused -- which is what catches the two arguments being transposed."
  }

  validation {
    condition     = var.application_group_id == trimspace(var.application_group_id)
    error_message = "application_group_id must not have leading or trailing whitespace - the module sends it unmodified, and the value is appended verbatim to the workspace's applicationGroupReferences list."
  }
}

###############################################################################
# Universal tail
#   azurerm_virtual_desktop_workspace_application_group_association exposes NO
#   `tags`, no `location` and no `resource_group_name` -- confirmed field by
#   field against the pinned schema. It is a join, not a resource.
###############################################################################

variable "timeouts" {
  description = <<-EOT
    Operation deadlines. OPTIONAL; the provider's own defaults here are 60 minutes to create, 5 minutes to
    read and 60 minutes to delete.

    THERE IS NO `update` KEY, AND THAT IS NOT AN OMISSION. Both arguments are force-new and the provider
    declares no update function at all, so the schema exposes only create, read and delete. This object type
    therefore has THREE attributes rather than the usual four.

    THAT MATTERS BECAUSE THE MISTAKE IS SILENT. Terraform's object-type conversion drops attributes the type
    does not declare, without any error, so a caller who writes `timeouts = { update = "45m" }` out of habit
    gets no warning and no effect. Set `create` instead -- every change to this resource is a create.

    EACH DEADLINE COVERS TWO API CALLS. Create and delete both GET the workspace and then PATCH it, because
    the association is a read-modify-write on the workspace's own list rather than a record of its own.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
  })
  default = null

  validation {
    condition = var.timeouts == null ? true : length([
      for v in [var.timeouts.create, var.timeouts.read, var.timeouts.delete] :
      v if v != null && !can(regex("^[0-9]+(ns|us|ms|s|m|h)([0-9]+(ns|us|ms|s|m|h))*$", v))
    ]) == 0
    error_message = "each timeout must be a Go duration such as \"30s\", \"45m\" or \"1h30m\", with no surrounding whitespace - the module sends the value unmodified. Anchored at both ends: a pattern testing only the final character accepts values like \"abcm\"."
  }

  validation {
    condition = var.timeouts == null ? true : length([
      for v in [var.timeouts.create, var.timeouts.read, var.timeouts.delete] :
      v if v != null && can(regex("^0+(ns|us|ms|s|m|h)?$", v))
    ]) == 0
    error_message = "a timeout of zero aborts the operation immediately - it does not disable the limit and does not fall back to the provider default. Omit the key instead."
  }
}
