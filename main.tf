#Resource Group
resource "azurerm_resource_group" "RG" {
  name     = "monitor-RG"
  location = "westeurope"
}

#Virtual Network
resource "azurerm_virtual_network" "vnet" {
  name                = "Monitor-Vnet"
  resource_group_name = azurerm_resource_group.RG.name
  location            = azurerm_resource_group.RG.location
  address_space       = ["10.0.0.0/16"]
}

#Subnet
resource "azurerm_subnet" "subnet" {
  name                 = "subnet-A"
  virtual_network_name = azurerm_virtual_network.vnet.name
  resource_group_name  = azurerm_resource_group.RG.name
  address_prefixes     = ["10.0.1.0/24"]
}

#Public Ip address for VM accessing from internet
resource "azurerm_public_ip" "pubip" {
  name                = "public-ip-add"
  resource_group_name = azurerm_resource_group.RG.name
  location            = azurerm_resource_group.RG.location
  allocation_method   = "Static"
}

#Network interface 
resource "azurerm_network_interface" "nic" {
  name                = "my-nic"
  resource_group_name = azurerm_resource_group.RG.name
  location            = azurerm_resource_group.RG.location
  ip_configuration {
    name                          = "ip-config"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pubip.id
  }
}

#Network security group
resource "azurerm_network_security_group" "nsg" {
  name                = "nsg"
  resource_group_name = azurerm_resource_group.RG.name
  location            = azurerm_resource_group.RG.location

  security_rule {
    name                       = "SSH"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"

  }
  security_rule {
    name                       = "Http"
    priority                   = "110"
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Https"
    priority                   = "120"
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

#Network secuity group assocation with NIC
resource "azurerm_network_interface_security_group_association" "nsg-nic" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

#Create storage account for boot diagnostics
resource "azurerm_storage_account" "stor" {
  name                     = "storeosdat"
  resource_group_name      = azurerm_resource_group.RG.name
  location                 = azurerm_resource_group.RG.location
  account_replication_type = "LRS"
  account_tier             = "Standard"
}

#linux Virtual machine 
resource "azurerm_linux_virtual_machine" "vm" {
  name                  = "VM"
  resource_group_name   = azurerm_resource_group.RG.name
  location              = azurerm_resource_group.RG.location
  network_interface_ids = [azurerm_network_interface.nic.id]
  size                  = "Standard_F2"
  admin_username        = "azureuser"

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  boot_diagnostics {
    storage_account_uri = azurerm_storage_account.stor.primary_blob_endpoint
  }

  admin_ssh_key {
    username   = "azureuser"
    public_key = file("~/Downloads/vm.pub")
  }

}

#Action Group (Notification Receiver)
resource "azurerm_monitor_action_group" "ag" {
  name                = "Actions-group-VM-State"
  short_name          = "altert"
  resource_group_name = azurerm_resource_group.RG.name

  email_receiver {
    email_address           = "rdhinesh58@gmail.com"
    name                    = "app-owner"
    use_common_alert_schema = true
  }
}

#Data block

data "azurerm_client_config" "current" {}


# Activity Log Alert Rule for VM Power State Changes
resource "azurerm_monitor_activity_log_alert" "vm_alert" {
  name                = "vm-restart-alert"
  resource_group_name = azurerm_resource_group.RG.name
  location            = azurerm_resource_group.RG.location
  scopes              = [azurerm_resource_group.RG.id]
  description         = "Alert when VM is restarted."
  enabled             = true
  criteria {
    category       = "Administrative"
    operation_name = "Microsoft.Compute/virtualMachines/restart/action"
  }
  action {
    action_group_id = azurerm_monitor_action_group.ag.id
  }

}







