###############################################################################
# Outputs
#
#   The synthetic Terraform ID first, then both sides of the join parsed apart,
#   then the facts a reader cannot see in the plan -- chiefly that no such
#   record exists in Azure, that this is a read-modify-write on the workspace's
#   own list, and that a lost association disappears from state in silence.
#
#   No secret is accepted or emitted: a join carries no credential.
###############################################################################

locals {
  ws_parts = split("/", trimspace(var.workspace_id))
  ag_parts = split("/", trimspace(var.application_group_id))

  # Both anchored by validation to their own resource type.
  subscription_id = local.ws_parts[2]

  workspace_resource_group = local.ws_parts[4]
  workspace_name           = local.ws_parts[8]

  application_group_resource_group = local.ag_parts[4]
  application_group_name           = local.ag_parts[8]

  # The two sides may legitimately live in different resource groups, and in
  # different subscriptions -- nothing in the provider requires either to match.
  spans_resource_groups = lower(local.workspace_resource_group) != lower(local.application_group_resource_group)
  spans_subscriptions   = lower(local.ws_parts[2]) != lower(local.ag_parts[2])
}

output "id" {
  description = "The association's Terraform ID. It is SYNTHETIC -- a composite of the workspace's and the application group's Resource IDs that exists only in Terraform state, because Azure has no association object to give an ID to. Do not expect to find it in the portal or use it as an RBAC scope."
  value       = azurerm_virtual_desktop_workspace_application_group_association.this.id
}

output "workspace_id" {
  description = "Resource ID of the workspace whose feed the group joins, as configured. This is the record the provider actually mutates."
  value       = azurerm_virtual_desktop_workspace_application_group_association.this.workspace_id
}

output "application_group_id" {
  description = "Resource ID of the application group published in that workspace, as configured. This is the value appended to the workspace's `applicationGroupReferences` list."
  value       = azurerm_virtual_desktop_workspace_application_group_association.this.application_group_id
}

output "workspace_name" {
  description = "Name of the workspace, parsed from its Resource ID."
  value       = local.workspace_name
}

output "workspace_resource_group_name" {
  description = "Resource group of the workspace, parsed from its Resource ID."
  value       = local.workspace_resource_group
}

output "application_group_name" {
  description = "Name of the application group, parsed from its Resource ID."
  value       = local.application_group_name
}

output "application_group_resource_group_name" {
  description = "Resource group of the application group, parsed from its Resource ID. It need not match the workspace's."
  value       = local.application_group_resource_group
}

output "subscription_id" {
  description = "Subscription of the workspace, parsed from its Resource ID. Read `association_spans_subscriptions` beside it -- the two sides are not required to share one."
  value       = local.subscription_id
}

###############################################################################
# Derived posture -- computed from the configuration.
###############################################################################

output "association_spans_resource_groups" {
  description = "True when the workspace and the application group live in different resource groups. That is entirely legitimate -- the association carries both full Resource IDs -- but it is worth surfacing, because a reviewer looking at one resource group sees only half of this relationship."
  value       = local.spans_resource_groups
}

output "association_spans_subscriptions" {
  description = "True when the workspace and the application group live in different subscriptions. Nothing in the provider requires them to match, so this is emitted rather than refused; it is the shape most likely to surprise whoever inherits the configuration."
  value       = local.spans_subscriptions
}

###############################################################################
# Posture: facts that are consequential, invisible in state, and inferable
# from nothing else in the plan.
###############################################################################

output "no_such_record_exists_in_azure" {
  description = "Constant true, and the first thing to understand. There is no association object in Azure Virtual Desktop. This resource is a Terraform-side fiction over one field of the WORKSPACE: the provider GETs the workspace, appends the application group to its `applicationGroupReferences` list, and PATCHes the workspace back. Destroy does the reverse. The ID in state is composed from the two sides and appears nowhere in the portal."
  value       = true
}

output "this_is_a_read_modify_write_on_the_workspace" {
  description = "Constant true, and the consequence that matters operationally. Every association against one workspace rewrites the same list. Within a single Terraform run the provider serialises them with an internal lock on the workspace name, so a `for_each` over many application groups is safe. Across concurrent runs -- or against a portal edit, a script, or another configuration -- whichever write lands last wins, and the loser's association simply disappears."
  value       = true
}

output "a_lost_association_vanishes_from_state_without_an_error" {
  description = "Constant true, and it is why the previous fact is easy to miss. The read looks for the application group in the workspace's list; not finding it, the provider removes the resource from state and returns success. There is no error and no warning -- the association reappears as a CREATE on the next plan. Self-healing if you apply regularly, invisible if you do not."
  value       = true
}

output "the_workspace_module_and_this_resource_both_write_the_workspace" {
  description = "Constant true, and worth reading before combining them. `azurerm_virtual_desktop_workspace` writes the workspace with a create-or-update that does not carry `applicationGroupReferences`, while this resource maintains that list with a patch. The two therefore touch one record through different operations. Apply them together in one configuration, let the reference between them order the work, and re-apply after any out-of-band change to the workspace rather than assuming a clean plan means the feed is intact."
  value       = true
}

output "every_argument_is_force_new_and_there_is_no_update" {
  description = "Constant true. The provider declares create, read and delete and no update function, so changing either side destroys the association and creates another. That is cheap here -- the underlying operation is a patch on a list either way -- but it means the plan shows a replacement for what looks like an edit."
  value       = true
}

output "timeouts_update_does_not_exist_on_this_resource" {
  description = "Constant true, and it is a NON-EXISTENT key rather than an ignored one. With no update function the schema exposes only create, read and delete, so this module's `timeouts` type has three attributes. The trap is Terraform's own: object-type conversion DISCARDS an undeclared key silently, so writing `timeouts = { update = \"45m\" }` out of habit produces no error and no effect."
  value       = true
}

output "each_timeout_covers_two_api_calls" {
  description = "Constant true. Create and delete each GET the workspace and then PATCH it, because the association is maintained inside the workspace's own list rather than being a record of its own. The deadline you set bounds both calls together."
  value       = true
}

output "one_application_group_belongs_to_only_one_workspace" {
  description = "Constant true, and an Azure Virtual Desktop rule rather than a Terraform one. Publishing the same application group in a second workspace is refused by the service at apply; nothing in the provider or this module checks it, because neither can see the other associations."
  value       = true
}

output "the_import_guard_is_a_list_membership_check" {
  description = "Constant true, and unlike every other import guard in this family. There is no record to GET, so the create checks whether the application group is ALREADY IN the workspace's list and fails with an already-exists error if it is. The comparison is case-insensitive, so an ID differing only in case is recognised as the same association rather than duplicated."
  value       = true
}

output "the_association_is_what_makes_the_feed_non_empty" {
  description = "Constant true, and the reason this resource exists as a module at all. A workspace publishes nothing until an application group is associated with it, and an application group reaches nobody until a workspace publishes it. Neither sibling module performs this step, deliberately: a workspace publishes many groups and a group can move between workspaces, so folding the join into either would make destroying one take the other's membership with it."
  value       = true
}

output "access_is_still_granted_somewhere_else" {
  description = "Constant true, and the step after this one. Publishing an application group in a workspace does not authorise anybody. A user sees a desktop or an application only with an Entra ID role assignment -- typically Desktop Virtualization User -- scoped to the APPLICATION GROUP's Resource ID, which is a separate resource again."
  value       = true
}

output "force_new_fields" {
  description = "Arguments whose change REPLACES the association. It is every argument the resource has, which is why the list is written out in full rather than summarised."
  value       = ["workspace_id", "application_group_id"]
}

output "fields_that_can_change_after_creation" {
  description = "Empty, and deliberately emitted as an empty list rather than omitted. There is no argument on this resource that the provider updates in place, because there is no update operation at all."
  value       = []
}

output "fields_azure_returns_on_read" {
  description = "Both arguments are re-derived from the association's own synthetic ID on read, not returned by the service as properties. What the read actually checks against Azure is membership: whether the application group still appears in the workspace's list."
  value       = ["workspace_id", "application_group_id"]
}

output "this_resource_supports_no_azure_resource_tags" {
  description = "Constant true. The association exposes no `tags`, no `location` and no `resource_group_name`, because it is not an ARM resource. Tag the workspace and the application group instead."
  value       = true
}

output "no_secret_is_accepted_or_emitted_by_this_module" {
  description = "Constant true. A join between two records carries no credential of any kind."
  value       = true
}

output "this_resource_carries_a_state_upgrader" {
  description = <<-EOT
    Always true.

    The resource declares `SchemaVersion: 1` and a state-upgrade function, so a state written by an older
    provider is rewritten on first use by a newer one. That rewrite happens silently and is not shown as a
    change in the plan.

    Emitted because both sibling modules in this family - the workspace and the application group - record
    the same fact about their own resources, and this one did not. All three carry it; the asymmetry was in
    the documentation, not in the provider.
  EOT
  value       = true
}

output "disabling_the_import_guard_appends_a_duplicate_rather_than_doing_nothing" {
  description = <<-EOT
    Always true, and it is a property of the provider rather than of this module.

    The create path checks whether the application group is already in the workspace's
    `applicationGroupReferences` list and returns an already-exists error if it is. That check is wrapped in
    the provider feature that allows overwriting existing resources - but the line that APPENDS the ID sits
    OUTSIDE the existence check, not inside its else branch.

    So with that feature enabled, creating an association that already exists is not a no-op: the same
    application group ID is appended to the list a SECOND time. Leave the import guard alone, and import an
    existing association rather than re-creating it.

    Read this beside `the_import_guard_is_a_list_membership_check`, which describes the guard itself.
  EOT
  value       = true
}
