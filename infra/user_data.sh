#!/bin/bash
set -euxo pipefail

# Budzik bezpieczeństwa - po godzinie maszyna ZAWSZE się wyłączy
shutdown -h +60

# Pobranie dockera
dnf install -y docker
systemctl enable --now docker
usermod -aG docker ec2-user
