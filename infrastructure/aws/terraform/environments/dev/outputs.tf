output "public_ips" { value = module.ec2.public_ips }
output "private_ips" { value = module.ec2.private_ips }
output "instance_ids" { value = module.ec2.instance_ids }
output "inventory_path" { value = local_file.ansible_inventory.filename }
