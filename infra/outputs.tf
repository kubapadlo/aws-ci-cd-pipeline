# INFOMRACJE WYPISYWANE PRZEZ TERRAFORM PO UTWORZENIU ZASOBU

output "public_ip" {
  description = "Public IP of the app instance"
  value       = aws_instance.app.public_ip
}

output "instance_id" {
  description = "ID of the app instance"
  value       = aws_instance.app.id
}
