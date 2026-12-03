output "instance_id" {
  description = "EC2 được Terraform quản lý; vẫn là máy staging cũ sau khi import."
  value       = module.ec2.instance_ids["microshop-staging"]
}

output "public_ip" {
  description = "Elastic IP cố định, dùng địa chỉ này thay cho IP tự cấp trước đây."
  value       = aws_eip.staging.public_ip
}

output "ssh_command" {
  value = "ssh -i ~/.ssh/id_ed25519 ubuntu@${aws_eip.staging.public_ip}"
}

output "tunnel_command" {
  value = "ssh -N -i ~/.ssh/id_ed25519 -o ServerAliveInterval=30 -L 18080:127.0.0.1:8080 ubuntu@${aws_eip.staging.public_ip}"
}

output "staging_url" {
  description = "Mở URL này trên Mac sau khi chạy tunnel_command."
  value       = "http://localhost:18080"
}
