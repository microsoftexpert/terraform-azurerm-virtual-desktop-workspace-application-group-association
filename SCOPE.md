# SCOPE — `terraform-azurerm-virtual-desktop-workspace-application-group-association`

## Design intent

Join an application group to a workspace, so that the group appears in a user's feed. It is the step every
other Azure Virtual Desktop module points at and none of them performs.

Three properties shape every decision below, and the first explains the other two.

**There is no such record in Azure.** The provider GETs the workspace, appends the application group to its
`applicationGroupReferences` list, and PATCHes the workspace back. The Terraform ID is synthetic — composed
from the two sides — and appears nowhere in the portal.

**So this is a read-modify-write on shared state.** Every association against one workspace rewrites the same
list. Within a single Terraform run the provider serialises them with an internal lock on the workspace name;
across runs, or against anything else that writes that field, whichever write lands last wins.

**And a lost association disappears in silence.** The read looks for the group in the workspace's list and,
not finding it, removes the resource from state and returns success. No error, no warning — the association
reappears as a create on the next plan.

## Module type

**Standalone.** One keystone record named `this` — though "record" overstates it, since the object exists
only in Terraform state.

## In scope

| Resource | Cardinality |
|---|---|
| `azurerm_virtual_desktop_workspace_application_group_association` | single (`this`) |

## Out of scope / consumed by id

| Record | Why it is not here |
|---|---|
| `azurerm_virtual_desktop_workspace` | A sibling module's keystone — and the record this resource actually mutates. A workspace publishes many groups and outlives any one association. |
| `azurerm_virtual_desktop_application_group` | A sibling module's keystone. A group can move between workspaces. |
| `azurerm_virtual_desktop_host_pool` | Two levels away. |
| `azurerm_role_assignment` | Publishing is not authorising. Access comes from a role assignment scoped to the application group. |

## Consumes

| Input | Type | Source module |
|---|---|---|
| `workspace_id` | `string` | `terraform-azurerm-virtual-desktop-workspace` → `id` |
| `application_group_id` | `string` | `terraform-azurerm-virtual-desktop-application-group` → `id` |
| `timeouts` | `object` (**three** keys) | caller |

⚠️ **Both arguments are the same shape and easy to transpose.** Each is anchored to its own resource type, so
swapping them fails at plan rather than at the service.

## 🔑 Required Azure RBAC Roles / Permissions

Least privilege, at the smallest scope that works.

| Scope | Permission | Why |
|---|---|---|
| The workspace | `Microsoft.DesktopVirtualization/workspaces/read` | Every operation begins by reading the workspace's current list. |
| The workspace | **`Microsoft.DesktopVirtualization/workspaces/write`** | **The permission that surprises.** Creating or destroying an association PATCHes the WORKSPACE, so this resource needs write on the workspace and not on any association object. |
| The application group | `Microsoft.DesktopVirtualization/applicationGroups/read` | The group's ID is validated and recorded. |
| — | Built-in fit: **Desktop Virtualization Contributor** at the resource group. | There is no narrower built-in that grants workspace write. |

**No credential of any kind is accepted or emitted by this module.**

🔴 **Granting this is granting workspace write.** A principal that can create associations can also change
the workspace's other properties, including its public network access — because both are writes to the same
record. The permission table cannot express "may only append to one list".

## Azure Prerequisites

- The **`Microsoft.DesktopVirtualization`** resource provider registered in the subscription.
- **An existing workspace.** The provider fails with `<workspace> was not found` rather than waiting for one;
  referencing the workspace module's `id` gives Terraform the ordering for free, a hard-coded string does not.
- **An existing application group**, which may live in a different resource group or subscription.
- **That group not already published elsewhere.** One application group belongs to only one workspace — an
  Azure Virtual Desktop rule, refused by the service rather than by the plan.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | The **synthetic** Terraform ID. Not usable as an RBAC scope and absent from the portal. | state inspection only |
| `workspace_id`, `application_group_id` | Both sides, as configured. | compositions |
| `workspace_name`, `workspace_resource_group_name` | Parsed. | reporting |
| `application_group_name`, `application_group_resource_group_name`, `subscription_id` | Parsed. | reporting |
| `association_spans_resource_groups` | True when the two sides live apart. | review |
| `association_spans_subscriptions` | True when they span subscriptions. | review |
| posture constants | No such record in Azure; the read-modify-write; the silent disappearance; the shared write with the workspace module; every argument force-new; no update timeout; two API calls per deadline; one group per workspace; the membership-check import guard; publishing is not authorising. | human readers |
| `force_new_fields`, `fields_that_can_change_after_creation`, `fields_azure_returns_on_read` | Lifecycle summary. | review |

## Provider gotchas

Verified against the pinned provider's schema and the resource's own source, not inferred.

1. 🔴 **No association object exists in Azure.** Create appends to the workspace's
   `applicationGroupReferences` and PATCHes the workspace; delete filters the entry out and PATCHes again.
   The ID is composed from the two Resource IDs by the provider's own parser.

2. 🔴 **It is a read-modify-write on a shared list.** Concurrent writers can drop entries. The provider takes
   internal locks on both the workspace name and the application group name, which serialises operations
   within a run but cannot see anything outside it.

3. 🔴 **A missing association is removed from state silently.** The read checks list membership and, if the
   group is absent, calls `d.SetId("")` and returns success.

4. 🔴 **The workspace module and this resource both write the workspace.**
   `azurerm_virtual_desktop_workspace` writes it with a create-or-update that does not carry
   `applicationGroupReferences`; this resource maintains that list with a patch. Apply them together in one
   configuration, let the reference between them order the work, and re-apply after any out-of-band change to
   the workspace rather than reading a clean plan as proof the feed is intact.

5. **There is no update function.** Both arguments are force-new, so the schema exposes only create, read and
   delete — and therefore **no `update` timeout**. Terraform's object-type conversion discards an undeclared
   key silently, so `timeouts = { update = "45m" }` produces no error and no effect.

6. **Each deadline covers two API calls**, because create and delete each GET the workspace and then PATCH
   it.

7. **The import guard is a list-membership check**, not a GET — there is no record to fetch. The comparison
   is case-insensitive, so an ID differing only in case is recognised as the same association.

8. **The two sides need not share a resource group or a subscription.** Nothing in the provider requires it.

9. **No `tags`, no `location`, no `resource_group_name`.** It is a join, not a resource.

## Design decisions

- **Both arguments are anchored to their own resource type.** They are the same shape and adjacent in every
  example, so transposition is the mistake to expect; anchoring turns it into a validate-time error naming
  the argument rather than an apply-time error naming a service.
- **The read-modify-write is emitted as constant outputs**, not only described in prose, because it is
  consequential, invisible in state, and inferable from nothing else in a plan — which is exactly what this
  suite reserves such outputs for.
- **`association_spans_resource_groups` and `association_spans_subscriptions` are emitted rather than
  refused.** Both shapes are legitimate and neither is common, so they are surfaced for a reviewer who
  otherwise sees only half the relationship.
- **`fields_that_can_change_after_creation` is emitted as an EMPTY LIST rather than omitted.** An absent
  output reads as an oversight; an empty one states that there is no in-place change on this resource.
- **The module deliberately does not wrap the workspace or the group.** Folding the join into either would
  make destroying one take the other's membership with it, and a workspace publishes many groups.
- **`timeouts` declares three keys**, matching the schema exactly, with the silent-discard trap named in the
  description because that is where a caller writing `update` out of habit will look.


### Outputs added after initial authoring

| Output | Description | Consumed by |
|---|---|---|
| `this_resource_carries_a_state_upgrader` | Constant `true`. The resource declares `SchemaVersion: 1` and a state-upgrade function, so state written by an older provider is rewritten silently on first use by a newer one - the rewrite is not shown in the plan. | provider-upgrade review |
| `disabling_the_import_guard_appends_a_duplicate_rather_than_doing_nothing` | Constant `true`, and a property of the PROVIDER. The create path checks whether the application group is already in the workspace's `applicationGroupReferences` list, but the line that appends the ID sits OUTSIDE that check rather than in its else branch. With the provider feature that allows overwriting existing resources enabled, re-creating an existing association appends the same ID a second time instead of doing nothing. | operational review |

### Two facts recorded after a cross-family comparison

- **The state upgrader was an intra-family documentation asymmetry, not a provider one.** All three
  resources in this family - the workspace, the application group and this association - carry
  `SchemaVersion: 1` and a `StateUpgraders` block. The other two each documented it in an output, a
  README line and a SCOPE line; this module documented it nowhere. The provider is consistent; the
  documentation was not.
- **The read-modify-write race was already documented here** - in an output, a schema note and a
  dedicated Example Library entry - and was re-verified against the provider source rather than
  assumed. The provider takes per-process locks on the workspace and application-group names, which
  serialise operations within one run and cannot see anything outside it.
