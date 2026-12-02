terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }

  # pamięć projektu, tf.state zapisze sie w s3 zamiast na dysku serwera
  backend "s3" {
    key          = "demo-hybrid-cicd/terraform.tfstate"
    region       = "eu-north-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project = var.project
    }
  }
}

# -------------------
# blok data pyta AWS o dane, które później są dostępne pod `data.<nazwa_zmiennej>`

# wybór systemu
data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# wybór sieci
data "aws_vpc" "default" {
  default = true
}
# -------------------

# Firewall
resource "aws_security_group" "app" {
  name_prefix = "${var.project}-"
  description = "HTTP and SSH from the Jenkins host only"
  vpc_id      = data.aws_vpc.default.id

  # Wpuszcza ruch tylko z konkretnego IP jenkinsa
  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }

  # Maszyna może wychodzić wszędzie
  egress {
    description = "All outbound (dnf, ghcr.io)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = var.project
  }

  lifecycle {
    create_before_destroy = true
  }
}

# konfiguracja SSH
resource "aws_key_pair" "deployer" {
  key_name_prefix = "${var.project}-"
  public_key      = var.ssh_public_key
}


# TWORZENIE SERWERA 
resource "aws_instance" "app" {
  ami                    = data.aws_ssm_parameter.al2023_ami.insecure_value
  instance_type          = var.instance_type
  key_name               = aws_key_pair.deployer.key_name
  vpc_security_group_ids = [aws_security_group.app.id]

  associate_public_ip_address          = true
  instance_initiated_shutdown_behavior = "terminate"

  # instrukcja startowa, która wykona się dokładnie raz przy pierwszym włączeniu maszyny
  user_data                   = file("${path.module}/user_data.sh")
  user_data_replace_on_change = true    # zmiana w user_data spowoduje ubicie zasobu i postawienie go na nowo

  # Wyłączenie doładowania CPU żeby nie było dodatkowych kosztów
  credit_specification {
    cpu_credits = "standard"
  }

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  # typ dysku
  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = var.project
  }

  lifecycle {
    # Bez tej linijki gdy terraform znajdzie nowszy ami(system) to zresetuje zasób
    ignore_changes = [ami]
  }
}
