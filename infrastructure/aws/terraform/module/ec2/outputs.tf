output "public_ips" {
  value = { for name, vm in aws_instance.this : name => vm.public_ip }
}
output "private_ips" {
  value = { for name, vm in aws_instance.this : name => vm.private_ip }
}
output "instance_ids" {
  value = { for name, vm in aws_instance.this : name => vm.id }
}
