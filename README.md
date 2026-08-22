# ☁️ Azure **Virtual Desktop Workspace–Application Group Association** Terraform Module

> Joins an application group to a workspace so the group appears in a user's feed — the step every other Azure Virtual Desktop module points at and none of them performs. Targets `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure&logoColor=white)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](#)
[![Resources](https://img.shields.io/badge/resources-1-2E7D32)](#)
[![Caveat](https://img.shields.io/badge/caveat-no%20such%20record%20exists%20in%20Azure-004578)](#-provider--versions)

---

## 🧩 Overview

- 🔗 Manages **`azurerm_virtual_desktop_workspace_application_group_association`** — the join that makes a feed non-empty.
- 👻 **No such record exists in Azure.** It is a Terraform fiction over one field of the workspace.
- ♻️ Names the consequence: a **read-modify-write** on a list several resources share.
- 🤫 Reports the quietest failure — a lost association **disappears from state with no error**.
- 🔁 **Every argument is force-new**, so `timeouts` declares three keys and not four.
- 🧭 Anchors both arguments to their own resource type, because they are trivially transposed.

> 💡 **Why it matters:** this is the smallest module in the Azure Virtual Desktop family and the one whose behaviour is least like what its name suggests. It creates no Azure object, mutates a resource it does not own, shares that field with the workspace module, and heals silently when something else overwrites it. All of that is invisible in a plan.

---

## ❤️ Support this project

If this module saved you time:

- ⭐ **Star the repository** — it is the cheapest signal that this work is worth continuing.
- 💼 **Connect on LinkedIn** — [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee** — [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart TB
    HP["terraform-azurerm-virtual-desktop-host-pool"]
    AG["terraform-azurerm-virtual-desktop-application-group"]
    APP["terraform-azurerm-virtual-desktop-application"]
    WS["terraform-azurerm-virtual-desktop-workspace"]
    ASSOC["terraform-azurerm-virtual-desktop-workspace-application-group-association"]
    RA["terraform-azurerm-role-assignments"]

    HP -->|"id to host_pool_id"| AG
    AG -->|"id to application_group_id"| APP
    WS -->|"id to workspace_id"| ASSOC
    AG -->|"id to application_group_id"| ASSOC
    ASSOC -->|"PATCHES the workspace applicationGroupReferences list"| WS
    AG -->|"id to scope -- the grant that authorises users"| RA

    classDef self fill:#0078D4,stroke:#004578,color:#ffffff
    classDef keystone fill:#004578,stroke:#002B4A,color:#ffffff
    classDef ext fill:#F3F2F1,stroke:#8A8886,color:#201F1E
    class ASSOC self
    class WS keystone
    class HP,AG,APP,RA ext
```

Note the edge that points *back* at the workspace: this resource does not merely reference it, it **patches** its `applicationGroupReferences` list. The workspace is the keystone of the relationship and the record that actually changes — which is why the permission this module needs is `workspaces/write` and not write on any association object.

---

## 🧬 What this module builds

```mermaid
flowchart TB
    V1["workspace_id -- the record this MUTATES"]
    V2["application_group_id -- appended to its list"]
    V3["timeouts -- THREE keys, no update"]

    THIS["azurerm_virtual_desktop_workspace_application_group_association.this"]

    O1["id -- SYNTHETIC, exists only in Terraform state"]
    O2["no_such_record_exists_in_azure"]
    O3["this_is_a_read_modify_write_on_the_workspace"]
    O4["a_lost_association_vanishes_from_state_without_an_error"]
    O5["association_spans_resource_groups and subscriptions"]

    V1 --> THIS
    V2 --> THIS
    V3 --> THIS
    THIS --> O1
    THIS --> O2
    THIS --> O3
    THIS --> O4
    THIS --> O5

    classDef self fill:#0078D4,stroke:#004578,color:#ffffff
    classDef keystone fill:#004578,stroke:#002B4A,color:#ffffff
    classDef ext fill:#F3F2F1,stroke:#8A8886,color:#201F1E
    class THIS keystone
    class O1 self
    class V1,V2,V3,O2,O3,O4,O5 ext
```

**Resource inventory**

| Resource | Count | Notes |
|---|---|---|
| `azurerm_virtual_desktop_workspace_application_group_association` | 1 (`this`) | Creates **no** Azure object. The provider reads the workspace, appends to its list, and patches it back; the Terraform ID is synthetic. |

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module.** The caller configures `provider "azurerm" { features {} }`, including authentication. |

**Schema notes that bite** — each verified against the live provider schema and the resource's own source:

- 🔴 **No association object exists in Azure.** Create appends the application group to the workspace's `applicationGroupReferences` and PATCHes the workspace; delete filters the entry out and patches again. The ID is composed from the two Resource IDs and appears nowhere in the portal.
- 🔴 **It is a read-modify-write on a shared list.** Every association against one workspace rewrites the same field. The provider takes internal locks on both names, which serialises operations *within* a run and cannot see anything outside it.
- 🔴 **A missing association is removed from state silently.** The read checks list membership and, not finding the group, clears the ID and returns success — no error, no warning, and a create on the next plan.
- 🔴 **The workspace module and this resource both write the workspace.** `azurerm_virtual_desktop_workspace` writes it with a create-or-update that does not carry `applicationGroupReferences`; this resource maintains that list with a patch.
- ⚠️ **There is no update function.** Both arguments are force-new, so the schema exposes only create, read and delete — and therefore **no `update` timeout**. Terraform discards an undeclared key silently.
- ⚠️ **Each deadline covers two API calls**, because create and delete each GET the workspace and then PATCH it.
- ℹ️ **The import guard is a list-membership check**, not a GET, and the comparison is case-insensitive.
- ℹ️ **The two sides need not share a resource group or subscription.**
- ℹ️ **No `tags`, no `location`, no `resource_group_name`.** It is a join, not a resource.

---

## 🔑 Required Azure RBAC Roles / Permissions

Least privilege, at the smallest scope that works.

| Scope | Permission | Why |
|---|---|---|
| The workspace | `Microsoft.DesktopVirtualization/workspaces/read` | Every operation begins by reading the workspace's current list. |
| The workspace | **`Microsoft.DesktopVirtualization/workspaces/write`** | **The permission that surprises.** Creating or destroying an association patches the WORKSPACE — there is no association object to write. |
| The application group | `Microsoft.DesktopVirtualization/applicationGroups/read` | The group's ID is validated and recorded. |
| — | Built-in fit: **Desktop Virtualization Contributor** at the resource group. | There is no narrower built-in that grants workspace write. |

> 🔒 **No credential of any kind is accepted or emitted by this module.**

> 🔴 **Granting this is granting workspace write.** A principal that can create associations can also change the workspace's other properties, including its public network access — because both are writes to the same record. The permission model cannot express "may only append to one list".

---

## Azure Prerequisites

- The **`Microsoft.DesktopVirtualization`** resource provider registered in the subscription.
- **An existing workspace.** The provider fails with `<workspace> was not found` rather than waiting; referencing the workspace module's `id` gives Terraform the ordering for free, a hard-coded string does not.
- **An existing application group**, which may live in a different resource group or subscription.
- **That group not already published elsewhere.** One application group belongs to only one workspace — an Azure Virtual Desktop rule, refused by the service rather than by the plan.

---

## 📁 Module Structure

```
terraform-azurerm-virtual-desktop-workspace-application-group-association/
├── providers.tf     # required_version >= 1.12.0; azurerm ~> 4.0; no provider block
├── variables.tf     # 3 inputs, 2 validations, deeply-typed with the schema in the descriptions
├── main.tf          # one keystone `this`; a THREE-key timeouts block
├── outputs.tf       # 26 outputs: the synthetic id first, then both sides, then the posture facts
├── README.md        # this file
├── SCOPE.md         # the cross-module contract
├── LICENSE          # MIT
└── .gitignore
```

---

## ⚙️ Quick Start

```hcl
provider "azurerm" {
  features {}
}

module "avd_publish" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"

  workspace_id         = module.avd_workspace.id
  application_group_id = var.application_group_id
}
```

> ⚠️ Reference the sibling modules' outputs rather than hard-coded IDs — that is what gives Terraform the ordering, and the provider fails outright if the workspace does not yet exist.

> ℹ️ The caller configures the provider, its authentication, and the mandatory `features {}` block.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source module |
|---|---|---|
| `workspace_id` | `string` | `terraform-azurerm-virtual-desktop-workspace` → `id` |
| `application_group_id` | `string` | `terraform-azurerm-virtual-desktop-application-group` → `id` |
| `timeouts` | `object` (**three** keys) | caller |

**Emits**

| Output | Consumed by |
|---|---|
| `id` | state inspection only — it is synthetic |
| `workspace_name`, `application_group_name` | reporting |
| `association_spans_resource_groups`, `association_spans_subscriptions` | review |
| the posture constants | human readers |

---

## 📚 Example Library

<details><summary><strong>1 · The whole module</strong></summary>

```hcl
module "avd_publish" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"

  workspace_id         = module.avd_workspace.id
  application_group_id = var.application_group_id
}
```

> ℹ️ Two arguments, and that is all there is. What it does is another matter — see the rest of this library.
</details>

<details><summary><strong>2 · The two arguments transposed — refused</strong></summary>

```hcl
module "avd_publish" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"

  workspace_id         = var.application_group_id  # rejected at plan
  application_group_id = module.avd_workspace.id  # also wrong
}
```

> 🔴 Both arguments are the same shape, adjacent in every example, and differ only in the type segment of the Resource ID. Each is anchored to its own type so the transposition fails at plan rather than at the service.
</details>

<details><summary><strong>3 · What this actually does to the workspace</strong></summary>

```hcl
module "avd_publish" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"

  workspace_id         = module.avd_workspace.id
  application_group_id = var.application_group_id
}

output "read_this_first" {
  value = {
    synthetic = module.avd_publish.id
    fiction   = module.avd_publish.no_such_record_exists_in_azure          # true
    rmw       = module.avd_publish.this_is_a_read_modify_write_on_the_workspace # true
  }
}
```

> 🔴 There is no association object in Azure. The provider GETs the workspace, appends the group to its `applicationGroupReferences` list, and PATCHes the workspace back. The ID in state is composed from the two sides and will not be found in the portal or accepted as an RBAC scope.
</details>

<details><summary><strong>4 · Several groups in one workspace</strong></summary>

```hcl
locals {
  published_groups = {
    desktop = module.avd_desktop_group.id
    apps    = var.application_group_id
  }
}

module "avd_publish" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"
  for_each = local.published_groups

  workspace_id         = module.avd_workspace.id
  application_group_id = each.value
}
```

> 💡 Safe as written: every one of these rewrites the same list, and the provider serialises them with an internal lock on the workspace name for the duration of the run. Keying on a stable identifier keeps `for_each` keys stable when a group is added or removed.
</details>

<details><summary><strong>5 · Where the read-modify-write bites</strong></summary>

```hcl
# Two separate Terraform configurations, each associating a different
# application group with the SAME workspace, applied concurrently.
#
# Provider locks are per-process, so they do not see each other. Each reads the
# workspace's list, appends its own entry, and writes back -- and the second
# write is based on a list that did not include the first.
```

> 🔴 Whichever write lands last wins, and the loser's association simply disappears. Keep every association for one workspace in **one** configuration, or serialise the runs. The same applies to a portal edit or a script touching the same field.
</details>

<details><summary><strong>6 · The failure that produces no error</strong></summary>

```hcl
output "watch_for_this" {
  value = module.avd_publish.a_lost_association_vanishes_from_state_without_an_error # true
}
```

> 🔴 If the group is no longer in the workspace's list, the read clears the resource from state and returns **success**. The association then reappears as a create on the next plan — self-healing if you apply regularly, and completely invisible if you do not. A clean `terraform plan` you never run proves nothing.
</details>

<details><summary><strong>7 · Sharing one field with the workspace module</strong></summary>

```hcl
module "avd_workspace" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace.git?ref=v1.0.0"

  name                = "ws-prod"
  resource_group_name = module.rg.name
  location            = module.rg.location
  friendly_name       = "Production Desktops"
}

module "avd_publish" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"

  workspace_id         = module.avd_workspace.id
  application_group_id = var.application_group_id
}
```

> ⚠️ Both modules write the same workspace record — the first with a create-or-update that does not carry `applicationGroupReferences`, the second with a patch that maintains it. Keep them in one configuration so the reference orders the work, and re-apply after any out-of-band change to the workspace rather than reading a clean plan as proof the feed is intact.
</details>

<details><summary><strong>8 · An association that spans resource groups</strong></summary>

```hcl
module "avd_publish" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"

  workspace_id         = module.avd_workspace.id       # rg-avd-eastus
  application_group_id = var.shared_application_group_id    # rg-avd-shared
}

output "note" {
  value = module.avd_publish.association_spans_resource_groups # true
}
```

> ℹ️ Entirely legitimate — the association carries both full Resource IDs. Surfaced because a reviewer looking at one resource group sees only half of this relationship.
</details>

<details><summary><strong>9 · Every change is a replacement</strong></summary>

```hcl
# Repointing either side destroys the association and creates another.
workspace_id = var.new_workspace_id
```

> ⚠️ There is no update function, so both arguments are force-new. That is cheap here — the underlying operation is a patch on a list either way — but the plan shows a replacement for what looks like an edit.
</details>

<details><summary><strong>10 · Timeouts, with three keys and not four</strong></summary>

```hcl
module "avd_publish" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"

  workspace_id         = module.avd_workspace.id
  application_group_id = var.application_group_id

  timeouts = {
    create = "30m"
    read   = "5m"
    delete = "30m"
    # update = "30m"  <-- DOES NOT EXIST, and would be discarded in silence
  }
}
```

> 🔴 With no update function the schema has no update timeout, and Terraform's object-type conversion **discards an undeclared key without any error**. Each of the three deadlines covers *two* API calls, because create and delete each GET the workspace and then PATCH it.
</details>

<details><summary><strong>11 · Publishing is not authorising</strong></summary>

```hcl
module "avd_publish" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"

  workspace_id         = module.avd_workspace.id
  application_group_id = var.application_group_id
}

module "avd_users" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"

  scope = var.application_group_id # the GROUP, not the workspace

  role_assignments = {
    desktop_users = {
      principal_id         = var.avd_users_group_object_id
      role_definition_name = "Desktop Virtualization User"
      principal_type       = "Group"
    }
  }
}
```

> 🔒 The association makes the group *visible* in a feed. It authorises nobody. Access comes from a role assignment scoped to the application group, which is a separate resource again.
</details>

<details><summary><strong>12 · 🏗️ End-to-end composition</strong></summary>

```hcl
provider "azurerm" {
  features {}
}

module "rg" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-avd-eastus"
  location = "eastus"
}

module "avd_host_pool" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-host-pool.git?ref=v1.0.0"

  name                = "hp-prod"
  resource_group_name = module.rg.name
  location            = module.rg.location

  type                     = "Pooled"
  load_balancer_type       = "BreadthFirst"
  preferred_app_group_type = "Desktop"
}

module "avd_desktop_group" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-application-group.git?ref=v1.0.0"

  name                = "ag-desktop"
  resource_group_name = module.rg.name
  location            = module.rg.location

  type                         = "Desktop"
  host_pool_id                 = module.avd_host_pool.id
  friendly_name                = "Production Desktop"
  default_desktop_display_name = "Production Desktop"
}

module "avd_workspace" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace.git?ref=v1.0.0"

  name                = "ws-prod"
  resource_group_name = module.rg.name
  location            = module.rg.location

  friendly_name                 = "Production Desktops"
  public_network_access_enabled = true
}

# The join. Without it the workspace is an empty feed.
module "avd_publish" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-virtual-desktop-workspace-application-group-association.git?ref=v1.0.0"

  workspace_id         = module.avd_workspace.id
  application_group_id = module.avd_desktop_group.id
}

# And the grant. Without it the feed is visible and empty.
module "avd_users" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"

  scope = module.avd_desktop_group.id

  role_assignments = {
    desktop_users = {
      principal_id         = var.avd_users_group_object_id
      role_definition_name = "Desktop Virtualization User"
      principal_type       = "Group"
    }
  }
}

output "avd" {
  value = {
    workspace     = module.avd_workspace.id
    group         = module.avd_desktop_group.id
    association   = module.avd_publish.id # synthetic
    spans_groups  = module.avd_publish.association_spans_resource_groups # false
  }
}
```

> 🔒 Every reference is a real output of a real sibling. Five resources stand between a host pool and a person launching a desktop, and this module is the one that is not a resource at all.
</details>

---

## 📥 Inputs

**The join** — `workspace_id`, `application_group_id` *(both required, both force-new)*
**Tail** — `timeouts` *(**three** keys; no `tags`, no `location`, no `resource_group_name`)*

<details><summary><strong>Full input schemas</strong></summary>

```hcl
variable "workspace_id" { type = string }
# Anchored to .../Microsoft.DesktopVirtualization/workspaces/<name>. FORCE-NEW.
# THIS is the record the resource mutates.

variable "application_group_id" { type = string }
# Anchored to .../Microsoft.DesktopVirtualization/applicationGroups/<name>. FORCE-NEW.
# Appended to the workspace's applicationGroupReferences list.

variable "timeouts" {          # THREE keys -- there is no update operation
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
  })
  default = null
}
```

</details>

---

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | The **synthetic** Terraform ID. | Not an RBAC scope; absent from the portal. |
| `workspace_id`, `application_group_id` | Both sides, as configured. | |
| `workspace_name`, `workspace_resource_group_name` | Parsed. | |
| `application_group_name`, `application_group_resource_group_name` | Parsed. | |
| `subscription_id` | The workspace's. | Read with `association_spans_subscriptions`. |
| `association_spans_resource_groups` | The two sides live apart. | Conditional. |
| `association_spans_subscriptions` | They span subscriptions. | Conditional. |
| `no_such_record_exists_in_azure` | Constant true. | The first thing to understand. |
| `this_is_a_read_modify_write_on_the_workspace` | Constant true. | The operational consequence. |
| `a_lost_association_vanishes_from_state_without_an_error` | Constant true. | The quietest failure. |
| `the_workspace_module_and_this_resource_both_write_the_workspace` | Constant true. | |
| `every_argument_is_force_new_and_there_is_no_update` | Constant true. | |
| `timeouts_update_does_not_exist_on_this_resource` | Constant true. | Non-existent, not ignored. |
| `each_timeout_covers_two_api_calls` | Constant true. | |
| `one_application_group_belongs_to_only_one_workspace` | Constant true. | A service rule. |
| `the_import_guard_is_a_list_membership_check` | Constant true. | Unlike its siblings'. |
| `this_resource_carries_a_state_upgrader` | Constant `true`. Both siblings record it; this module did not. |
| `disabling_the_import_guard_appends_a_duplicate_rather_than_doing_nothing` | 🔴 Constant `true`. A provider property, not a module one. |
| `the_association_is_what_makes_the_feed_non_empty` | Constant true. | |
| `access_is_still_granted_somewhere_else` | Constant true. | Publishing is not authorising. |
| `force_new_fields` | Both arguments. | |
| `fields_that_can_change_after_creation` | **An empty list, deliberately.** | |
| `fields_azure_returns_on_read` | What the read actually checks. | |
| `this_resource_supports_no_azure_resource_tags` | Constant true. | |
| `no_secret_is_accepted_or_emitted_by_this_module` | Constant true. | |

> 🔒 No output is sensitive, because a join between two records carries no credential.

---

## 🧠 Architecture Notes

**The resource is a fiction, and everything else follows from that.** Azure has no association object. The provider GETs the workspace, appends the application group to its `applicationGroupReferences` list, and PATCHes the workspace back; destroy filters the entry out and patches again. The ID in Terraform state is composed by the provider's own parser from the two Resource IDs — it is not something the portal will show you, and it is not usable as an RBAC scope.

**So the workspace is shared mutable state.** Every association against one workspace rewrites the same field. Within a single Terraform run the provider serialises them with internal locks on the workspace and application group names, which makes a `for_each` over many groups safe. Across concurrent runs, or against a portal edit or a script, it is an ordinary read-modify-write race: whichever write lands last wins, and the loser's association is simply gone.

**And it goes quietly.** The read checks whether the group is still in the workspace's list; if it is not, the provider clears the resource from state and returns success. There is no error and no warning. The association comes back as a create on the next plan — self-healing for anyone who applies regularly, and entirely invisible for anyone who does not.

**Two modules write one record.** `azurerm_virtual_desktop_workspace` writes the workspace with a create-or-update that does not carry `applicationGroupReferences`; this resource maintains that list with a patch. Keeping both in one configuration lets the reference between them order the work. After any out-of-band change to the workspace, re-apply rather than treating a clean plan as proof the feed is intact.

**The permission is the giveaway.** This module needs `workspaces/write` — not write on an association, because there is none. A principal granted it can change the workspace's other properties too, including its public network access. The Azure permission model cannot express "may only append to one list", and the RBAC table says so rather than implying a narrower grant than exists.

---

## 🧱 Design Principles

| Concern | Secure default (empty call) | Opt-out (caller must type it) |
|---|---|---|
| Transposed arguments | **Refused.** Each is anchored to its own resource type. | — |
| Authorisation | **Granted nowhere here.** Publishing makes a group visible; it authorises nobody. | Add a role assignment on the application group. |
| Shared state | **Reported, not hidden.** The read-modify-write and the silent disappearance are emitted as constant outputs. | — |
| Secrets | **None accepted, none emitted.** | — |
| `timeouts` | **Three keys, matching the schema exactly**, with the silent-discard trap named in the description. | — |

> 🔒 There is nothing to harden here — the module's contribution is telling you what it does, which is not what its name suggests.

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin the source at a tag — `?ref=v1.0.0` — never a branch. This module is authored and verified **plan-only**; a human applies from CI.

---

## 🧪 Testing

**What `validate` and `fmt` cover, with no credentials:**

- Both anchored Resource-ID checks, which refuse a host pool ID on either argument and catch the two being transposed.
- HCL syntax and formatting.

**What only `plan` or `apply` reaches:**

- Whether the workspace exists — the provider fails outright if it does not.
- Whether the application group is already published in another workspace.
- Whether a concurrent writer has changed the workspace's list.

> 🔴 **Nothing offline can tell you the association survived.** A lost one leaves no error, only an absence — so the check that matters is applying again and reading the plan.

---

## 💬 Example Output

```
Outputs:

avd = {
  "association"  = "/subscriptions/8f3a2b1c-4d5e-6f70-8192-a3b4c5d6e7f8/resourceGroups/rg-avd-eastus/providers/Microsoft.DesktopVirtualization/workspaces/ws-prod|/subscriptions/8f3a2b1c-4d5e-6f70-8192-a3b4c5d6e7f8/resourceGroups/rg-avd-eastus/providers/Microsoft.DesktopVirtualization/applicationGroups/ag-desktop"
  "group"        = "/subscriptions/8f3a2b1c-4d5e-6f70-8192-a3b4c5d6e7f8/resourceGroups/rg-avd-eastus/providers/Microsoft.DesktopVirtualization/applicationGroups/ag-desktop"
  "spans_groups" = false
  "workspace"    = "/subscriptions/8f3a2b1c-4d5e-6f70-8192-a3b4c5d6e7f8/resourceGroups/rg-avd-eastus/providers/Microsoft.DesktopVirtualization/workspaces/ws-prod"
}
workspace_name         = "ws-prod"
application_group_name = "ag-desktop"
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `workspace_id must be a workspace Resource ID…` | The application group's ID was passed. | The two arguments are the same shape and adjacent; each is anchored so the transposition fails here. |
| `application_group_id must be an application group Resource ID…` | A workspace or host pool ID. | All three sit under `Microsoft.DesktopVirtualization` and differ only in the type segment. |
| `<workspace> was not found` at apply | The workspace does not exist yet. | Reference the workspace module's `id` rather than a hard-coded string — that is what orders the work. |
| Apply fails with an already-exists error | The group is already in the workspace's list. | The import guard is a membership check, not a GET. Import the association or remove the duplicate. |
| The service refuses the association | One application group belongs to only one workspace. | Remove the other association first. |
| The association disappeared and Terraform reported nothing | The read removes it from state silently when the group is no longer in the list. | Something else rewrote the workspace. Re-apply, and keep every association for one workspace in one configuration. |
| Associations vanish when two pipelines run together | Concurrent read-modify-write on the same list; provider locks are per-process. | Serialise the runs, or consolidate them into one configuration. |
| A `timeouts.update` value has no effect | There is no update operation on this resource, and Terraform discards undeclared keys silently. | Set `create` — every change here is a create. |
| The feed is visible but empty for a user | Publishing is not authorising. | Add a role assignment scoped to the application group. |
| The association's `id` is rejected as an RBAC scope | It is synthetic — a composite of the two Resource IDs that exists only in Terraform state. | Use the workspace's or the application group's `id`. |

---

## 🔗 Related Docs

- [`azurerm_virtual_desktop_workspace_application_group_association`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_desktop_workspace_application_group_association)
- [`azurerm_virtual_desktop_workspace`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_desktop_workspace)
- [`azurerm_virtual_desktop_application_group`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_desktop_application_group)
- [Azure Virtual Desktop terminology](https://learn.microsoft.com/azure/virtual-desktop/terminology)
- Sibling modules: `terraform-azurerm-virtual-desktop-workspace`, `terraform-azurerm-virtual-desktop-application-group`, `terraform-azurerm-virtual-desktop-application`, `terraform-azurerm-virtual-desktop-host-pool`, `terraform-azurerm-role-assignments`, `terraform-azurerm-resource-group`
- This module's [`SCOPE.md`](./SCOPE.md)

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
