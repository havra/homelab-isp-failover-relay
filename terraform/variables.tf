variable "subscription_id" { type = string }
variable "location" {
  type    = string
  default = "westus2"
}
variable "resource_group_name" {
  type    = string
  default = "example-failover-rg"
}
variable "name" {
  type    = string
  default = "example-failover-vm"
}
variable "vm_size" {
  type    = string
  default = "Standard_B1s"
}
variable "admin_username" {
  type    = string
  default = "you"
}
variable "admin_ssh_public_key" {
  description = "SSH PUBLIC key for the admin user (never a private key)."
  type        = string
}
variable "os_disk_name" {
  description = "Must match the live disk name to avoid replacement."
  type        = string
  default     = "example-failover-vm_OsDisk_1_REPLACE_WITH_LIVE_DISK_ID"
}
variable "ssh_allowed_cidrs" {
  description = "Home WAN /32 and the tunnel subnet."
  type        = list(string)
  default     = ["198.51.100.10/32", "10.200.0.0/24"]
}
variable "relay_tcp_ports" {
  type    = list(string)
  default = ["80", "443", "2222"]
}
