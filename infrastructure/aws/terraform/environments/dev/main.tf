module "vpc" {
  source = "../../module/vpc"
}

module "security_group" {
  source     = "../../module/security_group"
  vpc_id     = module.vpc.vpc_id
  admin_cidr = var.admin_cidr
}

module "ec2" {
  source            = "../../module/ec2"
  subnet_id         = module.vpc.subnet_id
  security_group_id = module.security_group.security_group_id
}

resource "local_file" "ansible_inventory" {
  filename = abspath("${path.root}/../../../ansible/inventory.ini")
  content  = <<-EOT
[k3s_server]
k3s-server ansible_host=${module.ec2.public_ips["k3s-server"]} private_ip=${module.ec2.private_ips["k3s-server"]}

[k3s_agents]
k3s-worker-1 ansible_host=${module.ec2.public_ips["k3s-worker-1"]} private_ip=${module.ec2.private_ips["k3s-worker-1"]}
k3s-worker-2 ansible_host=${module.ec2.public_ips["k3s-worker-2"]} private_ip=${module.ec2.private_ips["k3s-worker-2"]}

[k3s_cluster:children]
k3s_server
k3s_agents

[k3s_cluster:vars]
ansible_user=ubuntu
ansible_ssh_private_key_file=~/.ssh/test.pem
ansible_python_interpreter=/usr/bin/python3
EOT
}
