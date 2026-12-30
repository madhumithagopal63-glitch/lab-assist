variable "subscription_id" {
  description = "Trainer-provided Azure subscription ID."
  type        = string
}

variable "project_name" {
  description = "Project tag and resource-name prefix."
  type        = string
  default     = "labassist"
  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project_name))
    error_message = "Use 3-20 lowercase letters, digits, or hyphens."
  }
}

variable "team_id" {
  description = "Trainer-assigned team identifier; must be unique for names and state."
  type        = string
  validation {
    condition     = can(regex("^[A-Za-z0-9-]{2,20}$", var.team_id))
    error_message = "Use the trainer-assigned team identifier (2-20 letters, digits, or hyphens)."
  }
}

variable "environment" {
  description = "Training environment tag."
  type        = string
  default     = "training"
}

variable "resource_group_name" {
  description = "Name of the existing trainer-created resource group."
  type        = string
}

variable "location" {
  description = "Trainer-approved Azure region."
  type        = string
}

variable "vm_name" {
  description = "Stable VM name; do not change between application releases."
  type        = string
  validation {
    condition     = can(regex("^[A-Za-z0-9-]{1,64}$", var.vm_name))
    error_message = "VM name must be 1-64 letters, digits, or hyphens."
  }
}

variable "vm_size" {
  description = "Trainer-approved VM SKU."
  type        = string
}

variable "admin_username" {
  description = "Trainer-approved Linux account name."
  type        = string
  validation {
    condition     = can(regex("^[a-z_][a-z0-9_-]{0,31}$", var.admin_username))
    error_message = "Use a valid Linux username (1-32 lowercase characters)."
  }
}

variable "ssh_public_key_path" {
  description = "Path to the approved SSH public key file; never provide the private key."
  type        = string
}

variable "vnet_address_space" {
  description = "Team VNet CIDR(s), approved by the trainer."
  type        = list(string)
  validation {
    condition     = length(var.vnet_address_space) > 0 && alltrue([for cidr in var.vnet_address_space : can(cidrhost(cidr, 0))])
    error_message = "Provide one or more valid trainer-approved VNet CIDR ranges."
  }
}

variable "subnet_address_prefix" {
  description = "Non-overlapping subnet CIDR inside the VNet."
  type        = string
  validation {
    condition     = can(cidrhost(var.subnet_address_prefix, 0))
    error_message = "Provide a valid subnet CIDR."
  }
}

variable "allowed_ssh_cidrs" {
  description = "Trainer-approved source CIDRs for inbound SSH only."
  type        = list(string)
  validation {
    condition     = length(var.allowed_ssh_cidrs) > 0 && length(var.allowed_ssh_cidrs) <= 100 && length(distinct(var.allowed_ssh_cidrs)) == length(var.allowed_ssh_cidrs) && alltrue([for cidr in var.allowed_ssh_cidrs : can(cidrhost(cidr, 0)) && !contains(["0.0.0.0/0", "::/0"], cidr)])
    error_message = "Supply at least one valid trainer-approved CIDR; do not use 0.0.0.0/0."
  }
}
variable "vm_managed_identity_id" {
  description = "Resource ID of the existing trainer-provided user-assigned managed identity."
  type        = string
  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.ManagedIdentity/userAssignedIdentities/[^/]+$", var.vm_managed_identity_id))
    error_message = "Provide the full resource ID of the existing user-assigned identity."
  }
}

variable "artifact_storage_account_name" {
  description = "Globally unique name for the private LabAssist artifact storage account."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.artifact_storage_account_name))
    error_message = "Storage account names must contain 3-24 lowercase letters or digits only."
  }
}

variable "artifact_container_name" {
  description = "Private blob container used for LabAssist release artifacts."
  type        = string
  default     = "labassist-artifacts"
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.artifact_container_name)) && !strcontains(var.artifact_container_name, "--")
    error_message = "Container names must be 3-63 lowercase letters or digits, may contain hyphens, and cannot contain consecutive hyphens."
  }
}