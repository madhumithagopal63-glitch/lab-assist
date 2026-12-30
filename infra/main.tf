data "azurerm_resource_group" "existing" {
  name = var.resource_group_name
}

locals {
  resource_prefix = lower(replace("${var.project_name}-${var.team_id}-${var.environment}", "/[^a-z0-9-]/", ""))
  tags = {
    project     = var.project_name
    team        = var.team_id
    environment = var.environment
    managed_by  = "terraform"
  }

  bootstrap_files = {
    "/opt/labassist/bootstrap-config/prometheus.yml"                                  = file("${path.module}/../monitoring/prometheus.yml")
    "/opt/labassist/bootstrap-config/blackbox.yml"                                    = file("${path.module}/../monitoring/blackbox.yml")
    "/opt/labassist/bootstrap-config/alert-rules.yml"                                 = file("${path.module}/../monitoring/alert-rules.yml")
    "/opt/labassist/bootstrap-config/grafana-dashboard.json"                          = file("${path.module}/../monitoring/grafana-dashboard.json")
    "/opt/labassist/bootstrap-config/grafana-provisioning/datasources/prometheus.yml" = file("${path.module}/../monitoring/grafana-provisioning/datasources/prometheus.yml")
    "/opt/labassist/bootstrap-config/grafana-provisioning/dashboards/provider.yml"    = file("${path.module}/../monitoring/grafana-provisioning/dashboards/provider.yml")
    "/opt/labassist/bootstrap-config/scripts/bootstrap.sh"                            = file("${path.module}/../scripts/bootstrap.sh")
    "/opt/labassist/bootstrap-config/scripts/verify.sh"                               = file("${path.module}/../scripts/verify.sh")
    "/opt/labassist/bootstrap-config/scripts/deploy.sh"                               = file("${path.module}/../scripts/deploy.sh")
    "/opt/labassist/bootstrap-config/scripts/rollback.sh"                             = file("${path.module}/../scripts/rollback.sh")
  }

  bootstrap_content = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    files = {
      for path, content in local.bootstrap_files : path => {
        content = base64encode(content)
        mode    = contains(["bootstrap.sh", "verify.sh", "deploy.sh", "rollback.sh"], basename(path)) ? "0755" : "0644"
      }
    }
  })
}

resource "azurerm_virtual_network" "labassist" {
  name                = "${local.resource_prefix}-vnet"
  address_space       = var.vnet_address_space
  location            = var.location
  resource_group_name = data.azurerm_resource_group.existing.name
  tags                = local.tags
}

resource "azurerm_subnet" "labassist" {
  name                 = "${local.resource_prefix}-subnet"
  resource_group_name  = data.azurerm_resource_group.existing.name
  virtual_network_name = azurerm_virtual_network.labassist.name
  address_prefixes     = [var.subnet_address_prefix]
}

resource "azurerm_network_security_group" "labassist" {
  name                = "${local.resource_prefix}-nsg"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.existing.name
  tags                = local.tags

  dynamic "security_rule" {
    for_each = toset(var.allowed_ssh_cidrs)
    content {
      name                       = "allow-ssh-${replace(replace(replace(security_rule.value, "/", "-"), ".", "-"), ":", "-")}"
      priority                   = 100 + index(var.allowed_ssh_cidrs, security_rule.value)
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "22"
      source_address_prefix      = security_rule.value
      destination_address_prefix = "*"
      description                = "SSH from trainer-approved client CIDR only."
    }
  }
}

resource "azurerm_subnet_network_security_group_association" "labassist" {
  subnet_id                 = azurerm_subnet.labassist.id
  network_security_group_id = azurerm_network_security_group.labassist.id
}

resource "azurerm_public_ip" "labassist" {
  name                = "${local.resource_prefix}-pip"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.existing.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_network_interface" "labassist" {
  name                = "${local.resource_prefix}-nic"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.existing.name
  tags                = local.tags

  ip_configuration {
    name                          = "primary"
    subnet_id                     = azurerm_subnet.labassist.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.labassist.id
  }
}

resource "azurerm_linux_virtual_machine" "labassist" {
  name                            = var.vm_name
  computer_name                   = substr(var.vm_name, 0, 64)
  location                        = var.location
  resource_group_name             = data.azurerm_resource_group.existing.name
  size                            = var.vm_size
  admin_username                  = var.admin_username
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.labassist.id]
  custom_data                     = base64encode(local.bootstrap_content)
  provision_vm_agent              = true
  allow_extension_operations      = true
  tags                            = local.tags

  admin_ssh_key {
    username   = var.admin_username
    public_key = trimspace(file(var.ssh_public_key_path))
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [var.vm_managed_identity_id]
  }

  os_disk {
    name                 = "${local.resource_prefix}-osdisk"
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  boot_diagnostics {}
}

resource "azurerm_storage_account" "labassist" {
  name                            = var.artifact_storage_account_name
  resource_group_name             = data.azurerm_resource_group.existing.name
  location                        = var.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  tags                            = local.tags
}

removed {
  from = azurerm_storage_container.labassist_artifacts

  lifecycle {
    destroy = false
  }
}
