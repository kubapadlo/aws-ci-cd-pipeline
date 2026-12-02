#!/bin/bash
set -euxo pipefail

# Budzik bezpieczeństwa - 30 min po starcie maszyna ZAWSZE się wyłączy
shutdown -h +30

# Pobranie dockera
dnf install -y docker
systemctl enable --now docker
usermod -aG docker ec2-user
