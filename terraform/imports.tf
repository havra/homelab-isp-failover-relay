# Adopt the live resources so the first plan does not recreate them (Terraform >= 1.6).
locals {
  rg_id = "/subscriptions/${var.subscription_id}/resourceGroups/${var.resource_group_name}"
}
import {
  to = azurerm_resource_group.rg
  id = local.rg_id
}
import {
  to = azurerm_virtual_network.vnet
  id = "${local.rg_id}/providers/Microsoft.Network/virtualNetworks/${var.name}-vnet"
}
import {
  to = azurerm_subnet.default
  id = "${local.rg_id}/providers/Microsoft.Network/virtualNetworks/${var.name}-vnet/subnets/default"
}
import {
  to = azurerm_public_ip.pip
  id = "${local.rg_id}/providers/Microsoft.Network/publicIPAddresses/${var.name}-ip"
}
import {
  to = azurerm_network_security_group.nsg
  id = "${local.rg_id}/providers/Microsoft.Network/networkSecurityGroups/${var.name}-nsg"
}
import {
  to = azurerm_network_interface.nic
  id = "${local.rg_id}/providers/Microsoft.Network/networkInterfaces/${var.name}-nic"
}
import {
  to = azurerm_network_interface_security_group_association.nic_nsg
  id = "${local.rg_id}/providers/Microsoft.Network/networkInterfaces/${var.name}-nic|${local.rg_id}/providers/Microsoft.Network/networkSecurityGroups/${var.name}-nsg"
}
import {
  to = azurerm_linux_virtual_machine.vm
  id = "${local.rg_id}/providers/Microsoft.Compute/virtualMachines/${var.name}"
}
