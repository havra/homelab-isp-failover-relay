// WireGuard inbound failover relay. Deploy at resource-group scope (example-failover-rg).
param location string = resourceGroup().location
param name string = 'example-failover-vm'
param vmSize string = 'Standard_B1s'
param adminUsername string = 'you'
@description('SSH PUBLIC key only.')
param adminSshPublicKey string
param sshAllowedCidrs array = ['198.51.100.10/32', '10.200.0.0/24']
param relayTcpPorts array = ['80', '443', '2222']
@description('Only true for a brand-new VM; customData cannot change on an existing VM.')
param includeCloudInit bool = false

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: '${name}-nsg'
  location: location
  properties: {
    securityRules: [
      { name: 'SSH', properties: { priority: 1000, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', sourcePortRange: '*', sourceAddressPrefixes: sshAllowedCidrs, destinationPortRange: '22', destinationAddressPrefix: '*' } }
      { name: 'WireGuard', properties: { priority: 1010, direction: 'Inbound', access: 'Allow', protocol: 'Udp', sourcePortRange: '*', sourceAddressPrefix: '*', destinationPortRange: '51820', destinationAddressPrefix: '*' } }
      { name: 'Relay-TCP', properties: { priority: 1020, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', sourcePortRange: '*', sourceAddressPrefix: '*', destinationPortRanges: relayTcpPorts, destinationAddressPrefix: '*' } }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: '${name}-vnet'
  location: location
  properties: {
    addressSpace: { addressPrefixes: ['10.30.0.0/16'] }
    subnets: [{ name: 'default', properties: { addressPrefix: '10.30.0.0/24' } }]
  }
}

resource pip 'Microsoft.Network/publicIPAddresses@2023-09-01' = {
  name: '${name}-ip'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource nic 'Microsoft.Network/networkInterfaces@2023-09-01' = {
  name: '${name}-nic'
  location: location
  properties: {
    networkSecurityGroup: { id: nsg.id }
    ipConfigurations: [{
      name: 'ipconfig1'
      properties: {
        subnet: { id: vnet.properties.subnets[0].id }
        publicIPAddress: { id: pip.id }
        privateIPAllocationMethod: 'Dynamic'
      }
    }]
  }
}

var baseOs = {
  computerName: name
  adminUsername: adminUsername
  linuxConfiguration: {
    disablePasswordAuthentication: true
    ssh: { publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: adminSshPublicKey }] }
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: name
  location: location
  properties: {
    hardwareProfile: { vmSize: vmSize }
    storageProfile: {
      imageReference: { publisher: 'Canonical', offer: 'ubuntu-24_04-lts', sku: 'server', version: 'latest' }
      osDisk: { createOption: 'FromImage', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    osProfile: includeCloudInit ? union(baseOs, { customData: base64(loadTextContent('../cloud-init/relay.yaml')) }) : baseOs
    networkProfile: { networkInterfaces: [{ id: nic.id }] }
  }
}

output publicIp string = pip.properties.ipAddress
