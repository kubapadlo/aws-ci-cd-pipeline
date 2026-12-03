# Hybrydowe CI/CD (GitHub Actions + Jenkins + Terraform + AWS)

## Opis

Demo pipeline'u CI/CD dla prostego API w Express. GitHub Actions sprawdza każdy PR (lint, testy, build obrazu i skan Trivy). Jenkins po zmianie na `main` buduje obraz Dockera, wypycha go do GHCR, stawia EC2 przez Terraform, wdraża na niej kontener, robi smoke test i sprząta infrastrukturę.

API:

| Endpoint      | Odpowiedź                                    |
|---------------|----------------------------------------------|
| `GET /`       | `{ name, version, hostname }`                |
| `GET /health` | `{ status: "ok" }`                           |

## Tech stack

- **Aplikacja:** Node.js, Express 
- **Konteneryzacja:** Docker, rejestr GHCR
- **CI:** GitHub Actions, Trivy
- **CD:** Jenkins, Terraformem
- **IaC:** Terraform ze stanem w S3 (z lockfile)
- **Chmura:** AWS EC2 `t3.micro`, Amazon Linux 2023

## Flow CI/CD

**CI (GitHub Actions, przy PR do `main`), dwa równoległe joby:**

- `lint-and-test`: `npm ci` → `npm run lint` → `npm test`
- `image-scan`: buduje obraz Dockera, żeby wykryć zepsuty `Dockerfile` jeszcze w PR-ze, a nie dopiero na `main`, a potem skanuje go Trivym pod kątem podatności w pakietach systemowych i zależnościach.

**CD (Jenkins, Poll SCM co 2 min - Jenkins działa tylko lokalnie wiec webhook nie zadziała):**

1. **Checkout:** pobiera kod, wylicza `SHORT_SHA`, z którego powstaje tag `ghcr.io/kubapadlo/aws-deploy:<sha>`
2. **Docker Build & Push:** buduje obraz z `APP_VERSION=<sha>` i wypycha go do GHCR
3. **Terraform Apply:** generuje `jenkins.tfvars` (publiczne IP Jenkinsa jako `/32` i klucz publiczny SSH), potem tworzy SG, key pair i EC2
4. **Wait for EC2 & Deploy:** czeka na SSH i zakończenie cloud-init (instalacja Dockera), potem uruchamia `docker run -p 80:3000` obrazu wcześniej wrzuconego na GHCR
5. **Smoke Test:** sprawdza, czy `/health` zwraca `status == "ok"`, a `/` zwraca `version == <sha>`
6. **post:** `terraform destroy`, chyba że flaga mówi inaczej

Zabezpieczenia:
- porty 22 i 80 przyjmują ruch tylko z IP Jenkinsa
- EC2 wyłącza i usuwa się sama 30 min po starcie
- timeout joba to 20 min, a buildy nie biegną równolegle

## Flagi (parametry joba)

| Parametr             | Domyślnie | Działanie |
|----------------------|-----------|-----------|
| `DESTROY_ON_FAILURE` | `true`    | `false` zostawia EC2 po **nieudanym** buildzie, do debugowania |
| `KEEP_ON_SUCCESS`    | `false`   | `true` zostawia działającą EC2 po **udanym** smoke teście, np. do pokazania |

## Uruchomienie u siebie

### Wymagania

- Docker z Docker Compose
- Konto AWS:
  - użytkownik IAM z kluczami dostępowymi i uprawnieniami do EC2 oraz S3
  - bucket S3 na stan Terraforma
- GitHub PAT z uprawnieniem `write:packages`, aby Jenkins mógł wrzucić artefakt do GHCR
- Para kluczy SSH

### Jenkins

```bash
cd ci
docker compose up -d --build
docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

Jenkins działa pod http://localhost:8090. Po pierwszym logowaniu:

1. **Credentials** (Manage Jenkins → Credentials):

   | ID               | Typ                            | Zawartość |
   |------------------|--------------------------------|-----------|
   | `aws-jenkins-ci` | Username with password         | Access Key ID / Secret Access Key |
   | `ghcr-pat`       | Username with password         | login GitHub / PAT |
   | `ec2-ssh-key`    | SSH Username with private key  | user `ec2-user` + klucz prywatny |

2. **Zmienna globalna** (Manage Jenkins → System → Global properties): `TF_STATE_BUCKET` z nazwą bucketu S3.
3. **Job:** New Item → Pipeline → *Pipeline script from SCM* → Git, adres repo, branch `main`, Script Path `Jenkinsfile`.
4. Uruchom **Build Now**

### Terraform ręcznie (opcjonalnie)

```bash
cd infra
cp terraform.tfvars.example terraform.tfvars   # uzupełnij IP i klucz publiczny
terraform init -backend-config="bucket=<TF_STATE_BUCKET>"
terraform apply
terraform destroy
```
