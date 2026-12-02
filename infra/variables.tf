variable "region" {
  description = "AWS region for the EC2 instance"
  type        = string
  default     = "eu-central-1"
}

variable "project" {
  description = "Project name, used for the Project tag and resource name prefixes"
  type        = string
  default     = "demo-hybrid-cicd"
}

variable "instance_type" {
  description = "EC2 instance type (must be x86_64)"
  type        = string
  default     = "t3.micro"
}

variable "allowed_cidr" {
  description = "Public IP of the Jenkins host as /32; the only source allowed on ports 22 and 80"
  type        = string

  validation {
    condition     = can(cidrhost(var.allowed_cidr, 0)) && endswith(var.allowed_cidr, "/32")
    error_message = "allowed_cidr must be a single IPv4 address in CIDR form, e.g. 203.0.113.10/32."
  }
}

variable "ssh_public_key" {
  description = "Public SSH key (contents of the .pub file) for ec2-user"
  type        = string
}
